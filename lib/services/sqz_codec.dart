import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

/// Pure-Dart SQZ1 encoder & decoder matching `test.py`:
/// Header: 4-byte magic ("SQZ1") + 4-byte big-endian width + 4-byte big-endian height (12 bytes).
class SqzCodec {
  SqzCodec._();

  static const String _prefix = 'sqz1:';
  static const List<int> _magic = [0x53, 0x51, 0x5A, 0x31]; // "SQZ1"
  static const int _headerSize = 12;
  static const int _targetBytes = 150 * 1024;
  static const int _maxCacheEntries = 60;
  static final Map<int, Uint8List> _decodedCache = {};

  static Future<String> encodeFile(XFile file) async {
    final rawBytes = await File(file.path).readAsBytes();
    int origW = 1280;
    int origH = 960;
    try {
      final decoded = await decodeImageFromList(rawBytes);
      origW = decoded.width;
      origH = decoded.height;
      decoded.dispose();
    } catch (_) {}

    Uint8List? best;
    double scale = 1.0;
    const int limit = _targetBytes - _headerSize;

    for (var step = 0; step < 6; step++) {
      final maxW = (origW * scale).round().clamp(240, 1280);
      final maxH = (origH * scale).round().clamp(180, 960);

      int lo = 35;
      int hi = 90;
      Uint8List? fitBytes;

      while (lo <= hi) {
        final q = (lo + hi) ~/ 2;
        Uint8List? data;
        try {
          data = await FlutterImageCompress.compressWithFile(
            file.path,
            quality: q,
            minWidth: maxW,
            minHeight: maxH,
            format: CompressFormat.webp,
          );
        } catch (_) {
          data = rawBytes;
        }

        if (data == null) break;
        if (data.length <= limit) {
          fitBytes = data;
          lo = q + 1;
        } else {
          hi = q - 1;
        }
      }

      if (fitBytes != null) {
        best = fitBytes;
        break;
      }
      scale *= 0.85;
    }

    final payload = best ?? rawBytes;
    final packet = Uint8List(_headerSize + payload.length);
    final bd = ByteData.view(packet.buffer);
    for (var i = 0; i < 4; i++) {
      packet[i] = _magic[i];
    }
    bd.setUint32(4, origW, Endian.big);
    bd.setUint32(8, origH, Endian.big);
    packet.setRange(_headerSize, packet.length, payload);

    return '$_prefix${base64Encode(packet)}';
  }

  static bool isSqz(String source) => source.startsWith(_prefix);

  static Uint8List? decode(String source) {
    if (!isSqz(source)) return null;
    final key = source.hashCode;
    final cached = _decodedCache[key];
    if (cached != null) return cached;

    try {
      final raw = base64Decode(source.substring(_prefix.length));
      if (raw.length <= _headerSize) return null;
      for (var i = 0; i < 4; i++) {
        if (raw[i] != _magic[i]) return null;
      }
      final bytes = Uint8List.sublistView(raw, _headerSize);
      if (_decodedCache.length >= _maxCacheEntries) {
        _decodedCache.remove(_decodedCache.keys.first);
      }
      _decodedCache[key] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }
}

