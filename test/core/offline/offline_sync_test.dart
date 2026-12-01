import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_application_driveos/core/network/api_client.dart';
import 'package:mobile_application_driveos/core/network/app_exception.dart';
import 'package:mobile_application_driveos/core/offline/offline_store.dart';
import 'package:mobile_application_driveos/core/offline/offline_sync_service.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';

class _InMemoryOfflineStore implements OfflineStore {
  final Map<String, String> _cache = {};
  final List<QueuedMutation> _queue = [];
  int _nextId = 1;

  @override
  Future<void> clearAll() async {
    _cache.clear();
    _queue.clear();
  }

  @override
  Future<int> countPendingMutations() async => _queue.length;

  @override
  Future<void> enqueueMutation(QueuedMutation mutation) async {
    _queue.add(
      QueuedMutation(
        id: _nextId++,
        idempotencyKey: mutation.idempotencyKey,
        method: mutation.method,
        path: mutation.path,
        bodyJson: mutation.bodyJson,
        headersJson: mutation.headersJson,
        createdAt: mutation.createdAt,
        retryCount: mutation.retryCount,
        lastError: mutation.lastError,
      ),
    );
  }

  @override
  Future<String?> getCache(String cacheKey) async => _cache[cacheKey];

  @override
  Future<List<QueuedMutation>> getPendingMutations() async =>
      List<QueuedMutation>.from(_queue);

  @override
  Future<void> markMutationFailed(int id, String error) async {
    final idx = _queue.indexWhere((m) => m.id == id);
    if (idx != -1) {
      final old = _queue[idx];
      _queue[idx] = QueuedMutation(
        id: old.id,
        idempotencyKey: old.idempotencyKey,
        method: old.method,
        path: old.path,
        bodyJson: old.bodyJson,
        headersJson: old.headersJson,
        createdAt: old.createdAt,
        retryCount: old.retryCount + 1,
        lastError: error,
      );
    }
  }

  @override
  Future<void> putCache(String cacheKey, String payload) async {
    _cache[cacheKey] = payload;
  }

  @override
  Future<void> removeMutation(int id) async {
    _queue.removeWhere((m) => m.id == id);
  }
}

class _FakeSessionStorage extends SessionStorage {
  @override
  Future<String?> getAccessToken() async => 'test-token';
}

void main() {
  test('ApiClient caches GET responses and serves cached data when offline', () async {
    final store = _InMemoryOfflineStore();
    final sync = OfflineSyncService(store);
    var online = true;

    final mockHttp = MockClient((request) async {
      if (!online) {
        throw const SocketException('No internet');
      }
      return http.Response(
        jsonEncode({'items': ['WO-0001']}),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    final client = ApiClient(
      sessionStorage: _FakeSessionStorage(),
      offlineStore: store,
      offlineSyncService: sync,
      client: mockHttp,
    );

    final liveData = await client.get('/api/v1/work-orders/me');
    expect(liveData, {'items': ['WO-0001']});
    expect(sync.isOffline.value, isFalse);

    online = false;
    final cachedData = await client.get('/api/v1/work-orders/me');
    expect(cachedData, {'items': ['WO-0001']});
    expect(sync.isOffline.value, isTrue);
  });

  test('Offline mutations are queued and replayed idempotently on reconnect', () async {
    final store = _InMemoryOfflineStore();
    final sync = OfflineSyncService(store);
    var online = false;
    final replayedHeaders = <Map<String, String>>[];

    final mockHttp = MockClient((request) async {
      if (!online) {
        throw const SocketException('No internet');
      }
      replayedHeaders.add(Map<String, String>.from(request.headers));
      return http.Response(
        jsonEncode({'ok': true}),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    final client = ApiClient(
      sessionStorage: _FakeSessionStorage(),
      offlineStore: store,
      offlineSyncService: sync,
      client: mockHttp,
    );

    await expectLater(
      client.post('/api/v1/appointments', body: {'notes': 'Offline check'}),
      throwsA(isA<OfflineQueuedException>()),
    );
    expect(sync.pendingCount.value, 1);
    expect(sync.isOffline.value, isTrue);

    online = true;
    final syncedCount = await sync.flush();
    expect(syncedCount, 1);
    expect(sync.pendingCount.value, 0);
    expect(sync.isOffline.value, isFalse);
    expect(replayedHeaders.single['Idempotency-Key'], startsWith('driveos-'));
  });
}
