import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:mobile_application_driveos/core/network/app_exception.dart';
import 'package:mobile_application_driveos/core/offline/offline_store.dart';

/// Callback used by [OfflineSyncService] to replay a [QueuedMutation] over HTTP.
typedef MutationReplayDispatcher = Future<void> Function(QueuedMutation mutation);

/// Coordinates local offline caching, idempotent mutation queuing, and FIFO
/// synchronization when connectivity returns.
class OfflineSyncService {
  static const int _maxRetries = 5;

  final OfflineStore _store;
  final Random _random = Random();

  MutationReplayDispatcher? _dispatcher;
  Timer? _periodicTimer;
  Future<int>? _flushInFlight;
  int _keySequence = 0;

  /// Whether the latest network call failed due to connectivity loss.
  final ValueNotifier<bool> isOffline = ValueNotifier<bool>(false);

  /// Number of queued offline mutations waiting to be synchronized.
  final ValueNotifier<int> pendingCount = ValueNotifier<int>(0);

  /// Whether a queue flush is currently in progress.
  final ValueNotifier<bool> isSyncing = ValueNotifier<bool>(false);

  /// Creates an [OfflineSyncService] backed by [_store].
  OfflineSyncService(this._store);

  /// Registers the HTTP replay [dispatcher] (typically `ApiClient`).
  void attachDispatcher(MutationReplayDispatcher dispatcher) {
    _dispatcher = dispatcher;
  }

  /// Initializes [pendingCount] from disk and starts periodic sync retries.
  Future<void> init() async {
    pendingCount.value = await _store.countPendingMutations();
    _periodicTimer?.cancel();
    _periodicTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (pendingCount.value > 0) {
        flush();
      }
    });
  }

  /// Generates a unique `Idempotency-Key` for a mutating request.
  String generateIdempotencyKey() {
    _keySequence += 1;
    final ts = DateTime.now().toUtc().millisecondsSinceEpoch;
    final rand = _random.nextInt(0xFFFFFF).toRadixString(16).padLeft(6, '0');
    return 'driveos-$ts-$_keySequence-$rand';
  }

  /// Marks the client as online and triggers queue synchronization if needed.
  void markOnline() {
    if (isOffline.value) {
      isOffline.value = false;
    }
    if (pendingCount.value > 0 && _flushInFlight == null) {
      unawaited(flush());
    }
  }

  /// Marks the client as offline.
  void markOffline() {
    if (!isOffline.value) {
      isOffline.value = true;
    }
  }

  /// Enqueues an offline mutation into the persistent outbox and returns its
  /// assigned `Idempotency-Key`.
  Future<String> enqueue({
    required String method,
    required String path,
    dynamic body,
    Map<String, String>? headers,
    String? idempotencyKey,
  }) async {
    final key = (idempotencyKey != null && idempotencyKey.isNotEmpty)
        ? idempotencyKey
        : generateIdempotencyKey();
    final mutation = QueuedMutation(
      idempotencyKey: key,
      method: method.toUpperCase(),
      path: path,
      bodyJson: body != null ? jsonEncode(body) : null,
      headersJson: (headers != null && headers.isNotEmpty)
          ? jsonEncode(headers)
          : null,
      createdAt: DateTime.now().toUtc().millisecondsSinceEpoch,
    );
    await _store.enqueueMutation(mutation);
    pendingCount.value = await _store.countPendingMutations();
    markOffline();
    return key;
  }

  /// Replays queued mutations in FIFO order and returns the count of synced
  /// items.
  Future<int> flush() async {
    if (_flushInFlight != null) return _flushInFlight!;
    final dispatcher = _dispatcher;
    if (dispatcher == null) return 0;

    final future = () async {
      isSyncing.value = true;
      var synced = 0;
      try {
        final items = await _store.getPendingMutations();
        for (final item in items) {
          final rowId = item.id;
          if (rowId == null) continue;
          try {
            await dispatcher(item);
            await _store.removeMutation(rowId);
            synced += 1;
            isOffline.value = false;
          } on NetworkException {
            isOffline.value = true;
            break;
          } catch (error) {
            if (item.retryCount + 1 >= _maxRetries) {
              await _store.removeMutation(rowId);
            } else {
              await _store.markMutationFailed(rowId, error.toString());
            }
          }
        }
        pendingCount.value = await _store.countPendingMutations();
        return synced;
      } finally {
        isSyncing.value = false;
        _flushInFlight = null;
      }
    }();

    _flushInFlight = future;
    return future;
  }

  /// Clears all cached data and pending mutations (e.g. on logout).
  Future<void> clearAll() async {
    await _store.clearAll();
    pendingCount.value = 0;
    isOffline.value = false;
  }

  /// Releases timers and notifiers.
  void dispose() {
    _periodicTimer?.cancel();
    _periodicTimer = null;
    isOffline.dispose();
    pendingCount.dispose();
    isSyncing.dispose();
  }
}
