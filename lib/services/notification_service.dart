import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../models/pg_model.dart';
import 'analytics_service.dart';

/// Manages FCM topic subscriptions (`all_users`), foreground/tap notifications
/// for newly added PGs, and the daily 8:00 AM motivational quote notification.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  final FirebaseMessaging _fcm = FirebaseMessaging.instance;

  void Function(PgModel pg)? _onOpenPg;
  PgModel? _pendingPg;

  void setOnOpenPg(void Function(PgModel pg) handler) {
    _onOpenPg = handler;
    final pending = _pendingPg;
    if (pending != null) {
      _pendingPg = null;
      handler(pending);
    }
  }

  Future<void> init({void Function(PgModel pg)? onOpenPg}) async {
    _onOpenPg = onOpenPg;
    tz.initializeTimeZones();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings();
    const initSettings = InitializationSettings(
      android: androidInit,
      iOS: darwinInit,
    );

    await _local.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (resp) {
        final pgId = resp.payload;
        if (pgId != null && pgId.isNotEmpty) {
          _openPgById(pgId);
        }
      },
    );

    FirebaseMessaging.onMessage.listen((message) {
      final notif = message.notification;
      if (notif != null) {
        _local.show(
          id: message.hashCode,
          title: notif.title ?? 'PaynGuest',
          body: notif.body ?? '',
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'pg_updates',
              'PG Updates',
              importance: Importance.high,
              priority: Priority.high,
            ),
          ),
          payload: message.data['pgId'] as String?,
        );
      }
    });

    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      final pgId = message.data['pgId'] as String?;
      if (pgId != null && pgId.isNotEmpty) {
        _openPgById(pgId);
      }
    });

    final initialMsg = await _fcm.getInitialMessage();
    final initialPgId = initialMsg?.data['pgId'] as String?;
    if (initialPgId != null && initialPgId.isNotEmpty) {
      _openPgById(initialPgId);
    }
  }

  Future<void> subscribeToAllUsers() async {
    try {
      await _fcm.subscribeToTopic('all_users');
    } catch (e, st) {
      await AnalyticsService.instance.recordError(
        e,
        st,
        reason: 'subscribeToAllUsers',
      );
    }
  }

  Future<void> unsubscribeFromAllUsers() async {
    try {
      await _fcm.unsubscribeFromTopic('all_users');
    } catch (_) {}
  }

  Future<void> scheduleDailyQuoteNotification(String quote) async {
    try {
      final now = tz.TZDateTime.now(tz.local);
      var scheduled = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        8,
        0,
      );
      if (scheduled.isBefore(now)) {
        scheduled = scheduled.add(const Duration(days: 1));
      }

      await _local.zonedSchedule(
        id: 800,
        title: 'Daily Quote • PaynGuest',
        body: '“$quote”',
        scheduledDate: scheduled,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'daily_quote',
            'Daily Motivational Quote',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (e, st) {
      await AnalyticsService.instance.recordError(
        e,
        st,
        reason: 'scheduleDailyQuoteNotification',
      );
    }
  }

  Future<void> _openPgById(String pgId) async {
    try {
      final doc =
          await FirebaseFirestore.instance.collection('pgs').doc(pgId).get();
      if (doc.exists && doc.data() != null) {
        final pg = PgModel.fromMap(doc.data()!, docId: doc.id);
        if (_onOpenPg != null) {
          _onOpenPg!(pg);
        } else {
          _pendingPg = pg;
        }
      }
    } catch (_) {}
  }
}
