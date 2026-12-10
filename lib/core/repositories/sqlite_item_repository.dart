/// 条目仓储的 SQLite 实现。
library;

import 'dart:convert';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../db/core_database.dart';
import '../models/item.dart';
import 'repositories.dart';

/// 条目表列名（与 arch/schema-field-map.json 对齐）。
const String _table = 'items';

/// 可变字段：upsert 时更新，标签 / 备注 / 批次保留。
const List<String> _mutableColumns = <String>[
  'title',
  'summary',
  'url',
  'jump_url',
  'cover_url',
  'author_name',
  'author_url',
  'collected_at',
  'time_confidence',
  'source_folder_id',
  'source_folder_name',
  'status',
  'favorite_state',
  'like_state',
  'last_seen_at',
  'extra_json',
  'tags_text',
];

/// [ItemRepository] 的 SQLite 实现。
class SqliteItemRepository implements ItemRepository {
  /// 创建仓储。
  SqliteItemRepository(CoreDatabase core) : _db = core.db;

  final Database _db;

  @override
  Future<Item?> getById(String id) async {
    final List<Map<String, Object?>> rows = await _db.query(
      _table,
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return _withTags(rows.first);
  }

  @override
  Future<Item?> getByContentKey(
    String contentKey,
    SourceType sourceType,
  ) async {
    final List<Map<String, Object?>> rows = await _db.query(
      _table,
      where: 'content_key = ? AND source_type = ?',
      whereArgs: <Object?>[contentKey, sourceType.wire],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return _withTags(rows.first);
  }

  @override
  Future<List<Item>> getByContentKeyAll(String contentKey) async {
    final List<Map<String, Object?>> rows = await _db.query(
      _table,
      where: 'content_key = ?',
      whereArgs: <Object?>[contentKey],
    );
    return _withTagsAll(rows);
  }

  @override
  Future<ItemPage> query(ItemQuery query) async {
    final (String where, List<Object?> args) = _buildWhere(query);
    final String orderBy = _buildOrder(query.orderBy);
    final List<Map<String, Object?>> countRows = await _db.rawQuery(
      'SELECT COUNT(*) AS c FROM items$where',
      args,
    );
    final int total = (countRows.first['c'] as int?) ?? 0;
    final List<Map<String, Object?>> rows = await _db.query(
      _table,
      where: where.isEmpty ? null : where.replaceFirst(' WHERE ', ''),
      whereArgs: args,
      orderBy: orderBy,
      limit: query.limit,
      offset: query.offset,
    );
    return ItemPage(items: await _withTagsAll(rows), total: total);
  }

  @override
  Future<UpsertResult> upsert(Item item) async {
    final Map<String, Object?> row = _toRow(item);
    final List<Map<String, Object?>> existing = await _db.query(
      _table,
      columns: <String>['id'],
      where: 'content_key = ? AND source_type = ?',
      whereArgs: <Object?>[item.contentKey, item.sourceType.wire],
      limit: 1,
    );
    if (existing.isEmpty) {
      await _db.insert(_table, row);
      return const UpsertResult(inserted: true, updated: false);
    }
    final String id = existing.first['id']! as String;
    await _db.update(
      _table,
      <String, Object?>{
        for (final String column in _mutableColumns) column: row[column],
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    return const UpsertResult(inserted: false, updated: true);
  }

  @override
  Future<int> updateStates(
    String contentKey, {
    StateValue? favoriteState,
    StateValue? likeState,
  }) async {
    final Map<String, Object?> values = <String, Object?>{};
    if (favoriteState != null) {
      values['favorite_state'] = favoriteState.wire;
    }
    if (likeState != null) {
      values['like_state'] = likeState.wire;
    }
    if (values.isEmpty) {
      return 0;
    }
    return _db.update(
      _table,
      values,
      where: 'content_key = ?',
      whereArgs: <Object?>[contentKey],
    );
  }

  @override
  Future<void> markLocalDeleted(String id) async {
    await _db.update(
      _table,
      <String, Object?>{
        'local_deleted_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  @override
  Future<NoteUpdateResult> updateNote(String itemId, String? note) async {
    final String? normalized = _normalizeNote(note);
    if (normalized != null && normalized.length > kMaxNoteLength) {
      return const NoteUpdateResult(NoteUpdateStatus.tooLong);
    }
    final List<Map<String, Object?>> existing = await _db.query(
      _table,
      columns: <String>['id', 'local_deleted_at'],
      where: 'id = ?',
      whereArgs: <Object?>[itemId],
      limit: 1,
    );
    if (existing.isEmpty) {
      return const NoteUpdateResult(NoteUpdateStatus.itemNotFound);
    }
    if (existing.first['local_deleted_at'] != null) {
      return const NoteUpdateResult(NoteUpdateStatus.itemNotFound);
    }
    await _db.update(
      _table,
      <String, Object?>{'note': normalized},
      where: 'id = ?',
      whereArgs: <Object?>[itemId],
    );
    return NoteUpdateResult(NoteUpdateStatus.updated, storedNote: normalized);
  }

  @override
  Future<LocalDeleteResult> deleteLocal(String itemId) async {
    return _db.transaction<LocalDeleteResult>((Transaction txn) async {
      final List<Map<String, Object?>> rows = await txn.query(
        _table,
        columns: <String>['id', 'local_deleted_at'],
        where: 'id = ?',
        whereArgs: <Object?>[itemId],
        limit: 1,
      );
      if (rows.isEmpty) {
        return const LocalDeleteResult(LocalDeleteStatus.itemNotFound);
      }
      if (rows.first['local_deleted_at'] != null) {
        return const LocalDeleteResult(LocalDeleteStatus.alreadyDeleted);
      }
      final String now = DateTime.now().toUtc().toIso8601String();
      await txn.update(
        _table,
        <String, Object?>{'local_deleted_at': now, 'tags_text': ''},
        where: 'id = ?',
        whereArgs: <Object?>[itemId],
      );
      await txn.delete(
        'item_tags',
        where: 'item_id = ?',
        whereArgs: <Object?>[itemId],
      );
      await txn.delete(
        'write_jobs',
        where: 'item_id = ?',
        whereArgs: <Object?>[itemId],
      );
      // #70/#74：集合关系随本地删除一起清理（库打开时已升到 v2，item_collections 一定存在，直接删）。
      await txn.delete(
        'item_collections',
        where: 'item_id = ?',
        whereArgs: <Object?>[itemId],
      );
      return const LocalDeleteResult(LocalDeleteStatus.deleted);
    });
  }

  /// null / 全空白视为清空（返回 null）；否则原样保留输入内容。
  String? _normalizeNote(String? note) {
    if (note == null) {
      return null;
    }
    return note.trim().isEmpty ? null : note;
  }

  (String, List<Object?>) _buildWhere(ItemQuery query) {
    final List<String> clauses = <String>[];
    final List<Object?> args = <Object?>[];
    if (query.platforms != null && query.platforms!.isNotEmpty) {
      clauses.add(
        'platform IN (${List<String>.filled(query.platforms!.length, '?').join(', ')})',
      );
      args.addAll(query.platforms!.map((Platform p) => p.wire));
    }
    if (query.sourceTypes != null && query.sourceTypes!.isNotEmpty) {
      clauses.add(
        'source_type IN (${List<String>.filled(query.sourceTypes!.length, '?').join(', ')})',
      );
      args.addAll(query.sourceTypes!.map((SourceType t) => t.wire));
    }
    final String? keyword = query.keyword?.trim();
    if (keyword != null && keyword.isNotEmpty) {
      clauses.add(
        '(title LIKE ? OR summary LIKE ? OR note LIKE ? OR tags_text LIKE ?)',
      );
      final String like = '%$keyword%';
      args.addAll(<Object?>[like, like, like, like]);
    }
    if (query.favoriteState != null) {
      clauses.add('favorite_state = ?');
      args.add(query.favoriteState!.wire);
    }
    if (query.likeState != null) {
      clauses.add('like_state = ?');
      args.add(query.likeState!.wire);
    }
    if (query.status != null) {
      clauses.add('status = ?');
      args.add(query.status!.wire);
    }
    if (query.folderId != null) {
      clauses.add('source_folder_id = ?');
      args.add(query.folderId);
    }
    if (query.tagNames != null && query.tagNames!.isNotEmpty) {
      for (final String tag in query.tagNames!) {
        clauses.add(
          'EXISTS (SELECT 1 FROM item_tags it JOIN tags t ON t.id = it.tag_id '
          'WHERE it.item_id = items.id AND t.name = ? COLLATE NOCASE)',
        );
        args.add(tag);
      }
    }
    clauses.add('local_deleted_at IS NULL');
    return (' WHERE ${clauses.join(' AND ')}', args);
  }

  String _buildOrder(ItemOrder order) {
    switch (order) {
      case ItemOrder.collectedAtDesc:
        return 'collected_at IS NULL, collected_at DESC, imported_at DESC';
      case ItemOrder.importedAtDesc:
        return 'imported_at DESC, id ASC';
      case ItemOrder.titleAsc:
        return 'title COLLATE NOCASE ASC, id ASC';
    }
  }

  Future<Item> _withTags(Map<String, Object?> row) async {
    final String id = row['id']! as String;
    final Map<String, List<String>> tags = await _tagsOf(<String>[id]);
    return _fromRow(row, tags[id] ?? <String>[]);
  }

  Future<List<Item>> _withTagsAll(List<Map<String, Object?>> rows) async {
    if (rows.isEmpty) {
      return <Item>[];
    }
    final List<String> ids = rows
        .map((Map<String, Object?> r) => r['id']! as String)
        .toList();
    final Map<String, List<String>> tags = await _tagsOf(ids);
    return rows
        .map(
          (Map<String, Object?> r) =>
              _fromRow(r, tags[r['id']! as String] ?? <String>[]),
        )
        .toList();
  }

  Future<Map<String, List<String>>> _tagsOf(List<String> itemIds) async {
    if (itemIds.isEmpty) {
      return <String, List<String>>{};
    }
    final String placeholders = List<String>.filled(
      itemIds.length,
      '?',
    ).join(', ');
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      'SELECT it.item_id AS item_id, t.name AS name FROM item_tags it '
      'JOIN tags t ON t.id = it.tag_id WHERE it.item_id IN ($placeholders) '
      'ORDER BY t.name COLLATE NOCASE',
      itemIds,
    );
    final Map<String, List<String>> grouped = <String, List<String>>{};
    for (final Map<String, Object?> row in rows) {
      grouped
          .putIfAbsent(row['item_id']! as String, () => <String>[])
          .add(row['name']! as String);
    }
    return grouped;
  }

  Map<String, Object?> _toRow(Item item) {
    return <String, Object?>{
      'id': item.id,
      'content_key': item.contentKey,
      'source_type': item.sourceType.wire,
      'platform': item.platform.wire,
      'native_id': item.nativeId,
      'title': item.title,
      'summary': item.summary,
      'url': item.url,
      'jump_url': item.jumpUrl,
      'cover_url': item.coverUrl,
      'author_name': item.authorName,
      'author_url': item.authorUrl,
      'collected_at': item.collectedAt?.toUtc().toIso8601String(),
      'time_confidence': item.timeConfidence.wire,
      'source_folder_id': item.sourceFolderId,
      'source_folder_name': item.sourceFolderName,
      'note': item.note,
      'status': item.status.wire,
      'favorite_state': item.favoriteState.wire,
      'like_state': item.likeState.wire,
      'imported_at': item.importedAt.toUtc().toIso8601String(),
      'last_seen_at': item.lastSeenAt.toUtc().toIso8601String(),
      'import_batch_id': item.importBatchId,
      'extra_json': item.extra == null ? null : jsonEncode(item.extra),
      'tags_text': item.tags.join(','),
    };
  }

  Item _fromRow(Map<String, Object?> row, List<String> tags) {
    return Item(
      id: row['id']! as String,
      contentKey: row['content_key']! as String,
      sourceType: SourceType.fromWire(row['source_type']! as String),
      platform: Platform.fromWire(row['platform']! as String),
      nativeId: row['native_id']! as String,
      title: row['title']! as String,
      summary: row['summary'] as String?,
      url: row['url']! as String,
      jumpUrl: row['jump_url']! as String,
      coverUrl: row['cover_url'] as String?,
      authorName: row['author_name'] as String?,
      authorUrl: row['author_url'] as String?,
      collectedAt: _parseTime(row['collected_at'] as String?),
      timeConfidence: TimeConfidence.fromWire(
        row['time_confidence']! as String,
      ),
      sourceFolderId: row['source_folder_id'] as String?,
      sourceFolderName: row['source_folder_name'] as String?,
      tags: tags,
      note: row['note'] as String?,
      status: ItemStatus.fromWire(row['status']! as String),
      favoriteState: StateValue.fromWire(row['favorite_state']! as String),
      likeState: StateValue.fromWire(row['like_state']! as String),
      importedAt:
          _parseTime(row['imported_at'] as String?) ?? DateTime.now().toUtc(),
      lastSeenAt:
          _parseTime(row['last_seen_at'] as String?) ?? DateTime.now().toUtc(),
      importBatchId: row['import_batch_id']! as String,
      extra: _decodeExtra(row['extra_json'] as String?),
    );
  }

  DateTime? _parseTime(String? raw) =>
      raw == null ? null : DateTime.tryParse(raw)?.toLocal();

  Map<String, Object?>? _decodeExtra(String? raw) {
    if (raw == null || raw.isEmpty) {
      return null;
    }
    return jsonDecode(raw) as Map<String, Object?>;
  }
}
