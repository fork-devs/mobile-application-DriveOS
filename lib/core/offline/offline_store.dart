import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Represents a persisted mutation waiting in the offline outbox queue.
class QueuedMutation {
  /// Auto-incremented local SQLite row identifier.
  final int? id;

  /// Unique idempotency key sent in the `Idempotency-Key` header on replay.
  final String idempotencyKey;

  /// HTTP method (`POST`, `PUT`, `PATCH`, `DELETE`).
  final String method;

  /// Relative API path (including query string if any).
  final String path;

  /// Optional JSON-encoded request body.
  final String? bodyJson;

  /// Optional JSON-encoded custom headers.
  final String? headersJson;

  /// Epoch milliseconds when the mutation was enqueued.
  final int createdAt;

  /// Number of failed replay attempts.
  final int retryCount;

  /// Latest replay error message, if any.
  final String? lastError;

  /// Creates a [QueuedMutation].
  const QueuedMutation({
    this.id,
    required this.idempotencyKey,
    required this.method,
    required this.path,
    this.bodyJson,
    this.headersJson,
    required this.createdAt,
    this.retryCount = 0,
    this.lastError,
  });

  /// Serializes this mutation into a SQLite row map.
  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'idempotency_key': idempotencyKey,
        'method': method,
        'path': path,
        'body_json': bodyJson,
        'headers_json': headersJson,
        'created_at': createdAt,
        'retry_count': retryCount,
        'last_error': lastError,
      };

  /// Deserializes a SQLite row [map] into a [QueuedMutation].
  factory QueuedMutation.fromMap(Map<String, dynamic> map) => QueuedMutation(
        id: map['id'] as int?,
        idempotencyKey: map['idempotency_key'] as String,
        method: map['method'] as String,
        path: map['path'] as String,
        bodyJson: map['body_json'] as String?,
        headersJson: map['headers_json'] as String?,
        createdAt: map['created_at'] as int? ?? 0,
        retryCount: map['retry_count'] as int? ?? 0,
        lastError: map['last_error'] as String?,
      );
}

/// Persistence contract for the offline response cache and idempotent outbox.
abstract interface class OfflineStore {
  /// Stores a serialized JSON [payload] under [cacheKey].
  Future<void> putCache(String cacheKey, String payload);

  /// Retrieves a cached JSON payload for [cacheKey], or `null` if absent.
  Future<String?> getCache(String cacheKey);

  /// Persists a [QueuedMutation] in FIFO order.
  Future<void> enqueueMutation(QueuedMutation mutation);

  /// Returns all pending mutations ordered oldest-first.
  Future<List<QueuedMutation>> getPendingMutations();

  /// Removes a successfully replayed mutation by [id].
  Future<void> removeMutation(int id);

  /// Increments retry count and records [error] for mutation [id].
  Future<void> markMutationFailed(int id, String error);

  /// Returns the count of pending mutations in the outbox.
  Future<int> countPendingMutations();

  /// Clears all cached responses and queued mutations (used on sign-out).
  Future<void> clearAll();
}

/// SQLite-backed [OfflineStore] using `sqflite`.
class SqfliteOfflineStore implements OfflineStore {
  static const String _dbName = 'driveos_offline.db';
  static const int _dbVersion = 1;

  Database? _db;
  Future<Database>? _opening;

  Future<Database> _getDb() async {
    if (_db != null && _db!.isOpen) return _db!;
    if (_opening != null) return _opening!;

    _opening = () async {
      final dbPath = p.join(await getDatabasesPath(), _dbName);
      final database = await openDatabase(
        dbPath,
        version: _dbVersion,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE api_cache (
              cache_key TEXT PRIMARY KEY,
              payload TEXT NOT NULL,
              updated_at INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE sync_queue (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              idempotency_key TEXT UNIQUE NOT NULL,
              method TEXT NOT NULL,
              path TEXT NOT NULL,
              body_json TEXT,
              headers_json TEXT,
              created_at INTEGER NOT NULL,
              retry_count INTEGER NOT NULL DEFAULT 0,
              last_error TEXT
            )
          ''');
        },
      );
      _db = database;
      return database;
    }();

    try {
      return await _opening!;
    } finally {
      _opening = null;
    }
  }

  @override
  Future<void> putCache(String cacheKey, String payload) async {
    try {
      final db = await _getDb();
      await db.insert(
        'api_cache',
        {
          'cache_key': cacheKey,
          'payload': payload,
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {}
  }

  @override
  Future<String?> getCache(String cacheKey) async {
    try {
      final db = await _getDb();
      final rows = await db.query(
        'api_cache',
        columns: ['payload'],
        where: 'cache_key = ?',
        whereArgs: [cacheKey],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      return rows.first['payload'] as String?;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> enqueueMutation(QueuedMutation mutation) async {
    try {
      final db = await _getDb();
      await db.insert(
        'sync_queue',
        mutation.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    } catch (_) {}
  }

  @override
  Future<List<QueuedMutation>> getPendingMutations() async {
    try {
      final db = await _getDb();
      final rows = await db.query('sync_queue', orderBy: 'id ASC');
      return rows.map(QueuedMutation.fromMap).toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> removeMutation(int id) async {
    try {
      final db = await _getDb();
      await db.delete('sync_queue', where: 'id = ?', whereArgs: [id]);
    } catch (_) {}
  }

  @override
  Future<void> markMutationFailed(int id, String error) async {
    try {
      final db = await _getDb();
      await db.rawUpdate(
        'UPDATE sync_queue SET retry_count = retry_count + 1, last_error = ? WHERE id = ?',
        [error, id],
      );
    } catch (_) {}
  }

  @override
  Future<int> countPendingMutations() async {
    try {
      final db = await _getDb();
      final result = await db.rawQuery('SELECT COUNT(*) AS cnt FROM sync_queue');
      return Sqflite.firstIntValue(result) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  @override
  Future<void> clearAll() async {
    try {
      final db = await _getDb();
      await db.delete('api_cache');
      await db.delete('sync_queue');
    } catch (_) {}
  }
}
