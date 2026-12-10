/// 同步游标与写任务仓储的 SQLite 实现。
library;

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../db/core_database.dart';
import '../models/item.dart';
import '../models/write_job.dart';
import 'repositories.dart';

/// [SyncCursorRepository] 的 SQLite 实现。
class SqliteSyncCursorRepository implements SyncCursorRepository {
  /// 创建仓储。
  SqliteSyncCursorRepository(CoreDatabase core) : _db = core.db;

  final Database _db;

  @override
  Future<String?> read(String accountId, String scope, String cursorKey) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'sync_cursors',
      columns: <String>['cursor_value'],
      where: 'account_id = ? AND scope = ? AND cursor_key = ?',
      whereArgs: <Object?>[accountId, scope, cursorKey],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return rows.first['cursor_value'] as String?;
  }

  @override
  Future<void> write(
    String accountId,
    String scope,
    String cursorKey,
    String? value,
  ) async {
    await _db.rawInsert(
      'INSERT INTO sync_cursors (account_id, scope, cursor_key, cursor_value, updated_at) '
      'VALUES (?, ?, ?, ?, ?) '
      'ON CONFLICT (account_id, scope, cursor_key) DO UPDATE SET '
      'cursor_value = excluded.cursor_value, updated_at = excluded.updated_at',
      <Object?>[
        accountId,
        scope,
        cursorKey,
        value,
        DateTime.now().toUtc().toIso8601String(),
      ],
    );
  }

  @override
  Future<void> clear(String accountId, String scope) async {
    await _db.delete(
      'sync_cursors',
      where: 'account_id = ? AND scope = ?',
      whereArgs: <Object?>[accountId, scope],
    );
  }
}

/// [WriteJobRepository] 的 SQLite 实现。
class SqliteWriteJobRepository implements WriteJobRepository {
  /// 创建仓储。
  SqliteWriteJobRepository(CoreDatabase core) : _db = core.db;

  final Database _db;

  @override
  Future<WriteJob> create(WriteJob job) async {
    await _db.insert('write_jobs', <String, Object?>{
      'id': job.id,
      'item_id': job.itemId,
      'content_key': job.contentKey,
      'action': job.action.wire,
      'platform': job.platform.wire,
      'status': job.status.wire,
      'error_code': job.errorCode,
      'attempt': job.attempt,
      'started_at': job.startedAt.toUtc().toIso8601String(),
      'finished_at': job.finishedAt?.toUtc().toIso8601String(),
      'readback_at': job.readbackAt?.toUtc().toIso8601String(),
    });
    return job;
  }

  @override
  Future<WriteJob?> latestForItem(String itemId) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'write_jobs',
      where: 'item_id = ?',
      whereArgs: <Object?>[itemId],
      orderBy: 'started_at DESC',
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return _fromRow(rows.first);
  }

  @override
  Future<void> finish(
    String jobId,
    WriteJobStatus status, {
    String? errorCode,
    DateTime? readbackAt,
  }) async {
    await _db.update(
      'write_jobs',
      <String, Object?>{
        'status': status.wire,
        'error_code': errorCode,
        'finished_at': DateTime.now().toUtc().toIso8601String(),
        'readback_at': readbackAt?.toUtc().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: <Object?>[jobId],
    );
  }

  @override
  Future<List<WriteJob>> pendingOrUnknown({int limit = 100}) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'write_jobs',
      where: "status IN ('pending', 'unknown')",
      orderBy: 'started_at ASC',
      limit: limit,
    );
    return rows.map(_fromRow).toList();
  }

  WriteJob _fromRow(Map<String, Object?> row) {
    return WriteJob(
      id: row['id']! as String,
      itemId: row['item_id']! as String,
      contentKey: row['content_key']! as String,
      action: WriteAction.fromWire(row['action']! as String),
      platform: Platform.fromWire(row['platform']! as String),
      status: WriteJobStatus.fromWire(row['status']! as String),
      errorCode: row['error_code'] as String?,
      attempt: (row['attempt'] as int?) ?? 1,
      startedAt: DateTime.parse(row['started_at']! as String).toLocal(),
      finishedAt: _parse(row['finished_at'] as String?),
      readbackAt: _parse(row['readback_at'] as String?),
    );
  }

  DateTime? _parse(String? raw) =>
      raw == null ? null : DateTime.tryParse(raw)?.toLocal();
}
