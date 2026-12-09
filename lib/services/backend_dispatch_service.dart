import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/pg_model.dart';

/// Dispatches push notifications and templated emails via the PaynGuest
/// backend configured via `--dart-define=BACKEND_API_URL=...`.
class BackendDispatchService {
  BackendDispatchService._();

  static final BackendDispatchService instance = BackendDispatchService._();

  static const String _baseUrl = String.fromEnvironment(
    'BACKEND_API_URL',
    defaultValue: 'https://paynguest-backend.vercel.app/api',
  );

  Future<bool> _postJson(String path, Map<String, dynamic> body) async {
    if (_baseUrl.isEmpty) {
      debugPrint('BackendDispatchService: BACKEND_API_URL is not set');
      return false;
    }
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final uri = Uri.parse('$_baseUrl$path');
      final req = await client.postUrl(uri);
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(body));
      final res = await req.close();
      await res.drain<void>();
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (e) {
      debugPrint('BackendDispatchService($path) error: $e');
      return false;
    } finally {
      client.close();
    }
  }

  /// Sends a topic push notification (`all_users`) when an owner adds a new PG.
  Future<bool> sendPgNotification(PgModel pg) {
    final area = (pg.city != null && pg.city!.trim().isNotEmpty)
        ? pg.city!.trim()
        : pg.address.trim();
    return _postJson('/send-pg-notification', {
      'pgId': pg.id,
      'pgName': pg.name,
      if (area.isNotEmpty) 'area': area,
      if (pg.rentMin != null) 'minRent': pg.rentMin,
      if (pg.rentMax != null) 'maxRent': pg.rentMax,
    });
  }

  /// Sends an email using the backend SMTP endpoint.
  Future<bool> sendEmail({
    required String to,
    required String subject,
    required String html,
    String? text,
  }) {
    return _postJson('/send-email', {
      'to': to,
      'subject': subject,
      'html': html,
      if (text != null) 'text': text,
    });
  }

  /// Sends a templated confirmation & listing-summary email when a PG is added.
  Future<bool> sendNewPgEmail({
    required PgModel pg,
    required String to,
    String? ownerName,
  }) {
    final area = (pg.city != null && pg.city!.trim().isNotEmpty)
        ? pg.city!.trim()
        : pg.address.trim();
    final rentRange = (pg.rentMin != null && pg.rentMax != null)
        ? '₹${pg.rentMin} – ₹${pg.rentMax}/mo'
        : (pg.rentMin != null ? 'From ₹${pg.rentMin}/mo' : 'Contact for rent');
    final featuresText =
        pg.features.isEmpty ? 'Standard amenities' : pg.features.join(', ');
    final sharingText =
        pg.sharingTypes.isEmpty ? 'Flexible' : pg.sharingTypes.join(', ');
    final greeting =
        (ownerName != null && ownerName.trim().isNotEmpty) ? ownerName.trim() : 'PG Owner';

    final subject = 'New PG Listed on PaynGuest: ${pg.name}';
    final text = '''
Hi $greeting,

Your PG "${pg.name}" is now live on PaynGuest!

Listing Details:
- PG Name: ${pg.name}
- Area / City: $area
- Address: ${pg.address}
- Gender: ${pg.gender}
- Rent: $rentRange
- Sharing Types: $sharingText
- Amenities: $featuresText

Users in your area have been notified.

– Team PaynGuest
''';

    final html = _buildNewPgEmailHtml(
      greeting: greeting,
      pg: pg,
      area: area,
      rentRange: rentRange,
      sharingText: sharingText,
      featuresText: featuresText,
    );

    return sendEmail(to: to, subject: subject, html: html, text: text);
  }

  /// Sends an HTML-based PG availability update email.
  Future<bool> sendPgAvailabilityEmail({
    required PgModel pg,
    required String to,
    required bool isAvailable,
    int? availableBeds,
    String? recipientName,
    String? note,
  }) {
    final area = (pg.city != null && pg.city!.trim().isNotEmpty)
        ? pg.city!.trim()
        : pg.address.trim();
    final rentRange = (pg.rentMin != null && pg.rentMax != null)
        ? '₹${pg.rentMin} – ₹${pg.rentMax}/mo'
        : (pg.rentMin != null ? 'From ₹${pg.rentMin}/mo' : 'Contact for rent');
    final statusLabel = isAvailable
        ? (availableBeds != null && availableBeds > 0
            ? '$availableBeds Bed${availableBeds == 1 ? '' : 's'} Available'
            : 'Rooms Available')
        : 'Currently Full';
    final greeting = (recipientName != null && recipientName.trim().isNotEmpty)
        ? recipientName.trim()
        : 'there';

    final subject = 'PG Availability Update: ${pg.name} ($statusLabel)';
    final text = '''
Hi $greeting,

Availability update for ${pg.name} ($area):
- Status: $statusLabel
- Rent: $rentRange
- Gender: ${pg.gender}
- Address: ${pg.address}
${(note != null && note.trim().isNotEmpty) ? '- Note: ${note.trim()}\n' : ''}
– Team PaynGuest
''';

    final html = _buildAvailabilityEmailHtml(
      greeting: greeting,
      pg: pg,
      area: area,
      rentRange: rentRange,
      isAvailable: isAvailable,
      statusLabel: statusLabel,
      note: note,
    );

    return sendEmail(to: to, subject: subject, html: html, text: text);
  }

  /// Automatically dispatches both push notification and owner email for a new PG.
  Future<void> notifyNewPgAdded({
    required PgModel pg,
    String? ownerEmail,
    String? ownerName,
  }) async {
    final tasks = <Future<bool>>[sendPgNotification(pg)];
    if (ownerEmail != null && ownerEmail.trim().isNotEmpty) {
      tasks.add(
        sendNewPgEmail(
          pg: pg,
          to: ownerEmail.trim(),
          ownerName: ownerName,
        ),
      );
    }
    await Future.wait(tasks);
  }

  String _esc(String v) => const HtmlEscape().convert(v);

  String _buildNewPgEmailHtml({
    required String greeting,
    required PgModel pg,
    required String area,
    required String rentRange,
    required String sharingText,
    required String featuresText,
  }) {
    return '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
</head>
<body style="margin:0;padding:0;background:#f4f6f9;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,sans-serif;color:#111827;">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="padding:24px 12px;">
    <tr>
      <td align="center">
        <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="max-width:560px;background:#ffffff;border-radius:16px;overflow:hidden;box-shadow:0 4px 20px rgba(0,0,0,0.06);">
          <tr>
            <td style="background:#FDE68A;padding:24px 28px;color:#111827;">
              <div style="font-size:20px;font-weight:700;letter-spacing:-0.3px;">PaynGuest</div>
              <div style="font-size:13px;color:#374151;margin-top:4px;">New PG Listing Published</div>
            </td>
          </tr>
          <tr>
            <td style="padding:24px 28px;">
              <p style="margin:0 0 12px;font-size:15px;">Hi <strong>${_esc(greeting)}</strong>,</p>
              <p style="margin:0 0 20px;font-size:14px;line-height:1.6;color:#374151;">
                Your PG <strong>${_esc(pg.name)}</strong> is now live on PaynGuest and a push notification has been sent to users.
              </p>
              <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="background:#f8fafc;border:1px solid #e2e8f0;border-radius:12px;padding:16px;">
                <tr><td style="padding:6px 0;font-size:13px;color:#64748b;width:130px;">PG Name</td><td style="padding:6px 0;font-size:13px;font-weight:600;">${_esc(pg.name)}</td></tr>
                <tr><td style="padding:6px 0;font-size:13px;color:#64748b;">Area / City</td><td style="padding:6px 0;font-size:13px;font-weight:600;">${_esc(area)}</td></tr>
                <tr><td style="padding:6px 0;font-size:13px;color:#64748b;">Address</td><td style="padding:6px 0;font-size:13px;">${_esc(pg.address)}</td></tr>
                <tr><td style="padding:6px 0;font-size:13px;color:#64748b;">Gender</td><td style="padding:6px 0;font-size:13px;">${_esc(pg.gender)}</td></tr>
                <tr><td style="padding:6px 0;font-size:13px;color:#64748b;">Rent</td><td style="padding:6px 0;font-size:13px;font-weight:600;color:#059669;">${_esc(rentRange)}</td></tr>
                <tr><td style="padding:6px 0;font-size:13px;color:#64748b;">Sharing</td><td style="padding:6px 0;font-size:13px;">${_esc(sharingText)}</td></tr>
                <tr><td style="padding:6px 0;font-size:13px;color:#64748b;">Amenities</td><td style="padding:6px 0;font-size:13px;">${_esc(featuresText)}</td></tr>
              </table>
              <p style="margin:20px 0 0;font-size:12px;color:#6b7280;">
                Thank you for listing with PaynGuest.
              </p>
            </td>
          </tr>
        </table>
      </td>
    </tr>
  </table>
</body>
</html>
''';
  }

  String _buildAvailabilityEmailHtml({
    required String greeting,
    required PgModel pg,
    required String area,
    required String rentRange,
    required bool isAvailable,
    required String statusLabel,
    String? note,
  }) {
    final badgeBg = isAvailable ? '#dcfce7' : '#fee2e2';
    final badgeColor = isAvailable ? '#166534' : '#991b1b';
    final noteRow = (note != null && note.trim().isNotEmpty)
        ? '<tr><td style="padding:6px 0;font-size:13px;color:#64748b;">Note</td><td style="padding:6px 0;font-size:13px;">${_esc(note.trim())}</td></tr>'
        : '';

    return '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
</head>
<body style="margin:0;padding:0;background:#f4f6f9;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,sans-serif;color:#111827;">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="padding:24px 12px;">
    <tr>
      <td align="center">
        <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="max-width:560px;background:#ffffff;border-radius:16px;overflow:hidden;box-shadow:0 4px 20px rgba(0,0,0,0.06);">
          <tr>
            <td style="background:#FDE68A;padding:24px 28px;color:#111827;">
              <div style="font-size:20px;font-weight:700;letter-spacing:-0.3px;">PaynGuest</div>
              <div style="font-size:13px;color:#374151;margin-top:4px;">PG Availability Update</div>
            </td>
          </tr>
          <tr>
            <td style="padding:24px 28px;">
              <p style="margin:0 0 12px;font-size:15px;">Hi <strong>${_esc(greeting)}</strong>,</p>
              <p style="margin:0 0 16px;font-size:14px;line-height:1.6;color:#374151;">
                Here is the latest room availability for <strong>${_esc(pg.name)}</strong>:
              </p>
              <div style="margin:0 0 20px;">
                <span style="display:inline-block;padding:6px 14px;border-radius:999px;background:$badgeBg;color:$badgeColor;font-size:13px;font-weight:700;">
                  ${_esc(statusLabel)}
                </span>
              </div>
              <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="background:#f8fafc;border:1px solid #e2e8f0;border-radius:12px;padding:16px;">
                <tr><td style="padding:6px 0;font-size:13px;color:#64748b;width:130px;">PG Name</td><td style="padding:6px 0;font-size:13px;font-weight:600;">${_esc(pg.name)}</td></tr>
                <tr><td style="padding:6px 0;font-size:13px;color:#64748b;">Area / City</td><td style="padding:6px 0;font-size:13px;font-weight:600;">${_esc(area)}</td></tr>
                <tr><td style="padding:6px 0;font-size:13px;color:#64748b;">Address</td><td style="padding:6px 0;font-size:13px;">${_esc(pg.address)}</td></tr>
                <tr><td style="padding:6px 0;font-size:13px;color:#64748b;">Gender</td><td style="padding:6px 0;font-size:13px;">${_esc(pg.gender)}</td></tr>
                <tr><td style="padding:6px 0;font-size:13px;color:#64748b;">Rent</td><td style="padding:6px 0;font-size:13px;font-weight:600;color:#059669;">${_esc(rentRange)}</td></tr>
                $noteRow
              </table>
              <p style="margin:20px 0 0;font-size:12px;color:#6b7280;">
                Contact the PG owner directly for bookings or visits.
              </p>
            </td>
          </tr>
        </table>
      </td>
    </tr>
  </table>
</body>
</html>
''';
  }
}

