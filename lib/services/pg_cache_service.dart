import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

import '../models/pg_model.dart';

/// Hive-backed 15-minute TTL cache for PG listings.
/// Cuts Firestore reads by serving cached PGs on cold start and tab switches.
class PgCacheService {
  PgCacheService._();

  static final PgCacheService instance = PgCacheService._();

  static const String _boxName = 'pg_cache_box';
  static const String _pgsKey = 'cached_pgs';
  static const String _cachedAtKey = 'cached_at_ms';
  static const Duration ttl = Duration(minutes: 15);

  Box<dynamic>? _box;

  Future<void> init() async {
    try {
      _box = await Hive.openBox<dynamic>(_boxName);
    } catch (e) {
      debugPrint('PgCacheService init error: $e');
    }
  }

  bool get isFresh {
    final ts = _box?.get(_cachedAtKey) as int?;
    if (ts == null) return false;
    final age = DateTime.now().millisecondsSinceEpoch - ts;
    return age < ttl.inMilliseconds;
  }

  List<PgModel>? getCachedPgs() {
    if (!isFresh) return null;
    final raw = _box?.get(_pgsKey) as String?;
    if (raw == null || raw.isEmpty) return null;
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => PgModel.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (e) {
      debugPrint('PgCacheService decode error: $e');
      return null;
    }
  }

  Future<void> cachePgs(List<PgModel> pgs) async {
    try {
      final encoded = jsonEncode(pgs.map((p) => p.toMap()).toList());
      await _box?.put(_pgsKey, encoded);
      await _box?.put(_cachedAtKey, DateTime.now().millisecondsSinceEpoch);
    } catch (e) {
      debugPrint('PgCacheService write error: $e');
    }
  }

  Future<void> invalidate() async {
    try {
      await _box?.delete(_cachedAtKey);
    } catch (_) {}
  }
}

