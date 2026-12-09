import 'dart:async';
import 'dart:collection';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

import 'analytics_service.dart';

/// Queues Firestore write operations locally in Hive and processes them
/// sequentially with exponential backoff to prevent concurrent write spikes
/// when lakhs of users are active simultaneously.
class WriteQueueService {
  WriteQueueService._();

  static final WriteQueueService instance = WriteQueueService._();
  static const String _boxName = 'write_queue_box';

  Box<dynamic>? _box;
  final Queue<Map<String, dynamic>> _memoryQueue = Queue();
  bool _isProcessing = false;

  Future<void> init() async {
    _box = await Hive.openBox(_boxName);
    for (final item in _box!.values) {
      if (item is Map) {
        _memoryQueue.add(Map<String, dynamic>.from(item));
      }
    }
    _processNext();
  }

  /// Enqueues a Firestore write (`set`, `update`, or `increment`) and triggers
  /// sequential processing.
  Future<void> enqueue({
    required String collection,
    required String docId,
    required String operation, // 'set' | 'update' | 'incrementFavourite'
    required Map<String, dynamic> data,
  }) async {
    final task = <String, dynamic>{
      'id': '${DateTime.now().microsecondsSinceEpoch}_${collection}_$docId',
      'collection': collection,
      'docId': docId,
      'operation': operation,
      'data': data,
      'retries': 0,
    };

    _memoryQueue.add(task);
    await _box?.put(task['id'], task);
    unawaited(_processNext());
  }

  Future<void> _processNext() async {
    if (_isProcessing || _memoryQueue.isEmpty) return;
    _isProcessing = true;

    while (_memoryQueue.isNotEmpty) {
      final task = _memoryQueue.first;
      try {
        await _executeTask(task);
        _memoryQueue.removeFirst();
        await _box?.delete(task['id']);
      } catch (e, st) {
        final retries = (task['retries'] as int? ?? 0) + 1;
        await AnalyticsService.instance.recordError(
          e,
          st,
          reason: 'WriteQueueService retry $retries',
        );
        if (retries >= 5) {
          _memoryQueue.removeFirst();
          await _box?.delete(task['id']);
        } else {
          task['retries'] = retries;
          await _box?.put(task['id'], task);
          final delaySeconds = 1 << retries; // 2s, 4s, 8s, 16s
          await Future.delayed(Duration(seconds: delaySeconds));
        }
      }
    }

    _isProcessing = false;
  }

  Future<void> _executeTask(Map<String, dynamic> task) async {
    final firestore = FirebaseFirestore.instance;
    final ref = firestore
        .collection(task['collection'] as String)
        .doc(task['docId'] as String);
    final op = task['operation'] as String;
    final rawData = Map<String, dynamic>.from(task['data'] as Map);

    if (op == 'set') {
      rawData['updatedAt'] = FieldValue.serverTimestamp();
      await ref.set(rawData, SetOptions(merge: true));
    } else if (op == 'update') {
      rawData['updatedAt'] = FieldValue.serverTimestamp();
      await ref.update(rawData);
    } else if (op == 'incrementFavourite') {
      final delta = (rawData['delta'] as int?) ?? 1;
      await ref.update({
        'favouriteCount': FieldValue.increment(delta),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<void> clearPending() async {
    _memoryQueue.clear();
    await _box?.clear();
  }
}

