/// 标签仓储的 SQLite 实现。
library;

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../db/core_database.dart';
import '../models/item.dart';
import 'repositories.dart';

/// [TagRepository] 的 SQLite 实现。
class SqliteTagRepository implements TagRepository {
  /// 创建仓储。
  SqliteTagRepository(CoreDatabase core, this._items) : _db = core.db;

  final Database _db;
  final ItemRepository _items;

  @override
  Future<List<TagCount>> listWithCounts() async {
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      'SELECT t.name AS name, COUNT(it.item_id) AS count FROM tags t '
      'LEFT JOIN item_tags it ON it.tag_id = t.id '
      'GROUP BY t.id ORDER BY t.name COLLATE NOCASE',
    );
    return rows
        .map(
          (Map<String, Object?> row) => TagCount(
            name: row['name']! as String,
            count: (row['count'] as int?) ?? 0,
          ),
        )
        .toList();
  }

  @override
  Future<void> attach(String itemId, String tagName) async {
    final String name = tagName.trim();
    if (name.isEmpty) {
      throw ArgumentError.value(tagName, 'tagName', '标签名不能为空');
    }
    await _db.transaction((Transaction txn) async {
      final List<Map<String, Object?>> existing = await txn.query(
        'tags',
        columns: <String>['id'],
        where: 'name = ? COLLATE NOCASE',
        whereArgs: <Object?>[name],
        limit: 1,
      );
      final String tagId = existing.isEmpty
          ? 'tag_${DateTime.now().microsecondsSinceEpoch}_${name.hashCode.abs()}'
          : existing.first['id']! as String;
      if (existing.isEmpty) {
        await txn.insert('tags', <String, Object?>{'id': tagId, 'name': name});
      }
      await txn.rawInsert(
        'INSERT OR IGNORE INTO item_tags (item_id, tag_id) VALUES (?, ?)',
        <Object?>[itemId, tagId],
      );
      await _refreshTagsText(txn, itemId);
    });
  }

  @override
  Future<void> detach(String itemId, String tagName) async {
    await _db.transaction((Transaction txn) async {
      await txn.rawDelete(
        'DELETE FROM item_tags WHERE item_id = ? AND tag_id IN '
        '(SELECT id FROM tags WHERE name = ? COLLATE NOCASE)',
        <Object?>[itemId, tagName.trim()],
      );
      await _refreshTagsText(txn, itemId);
    });
  }

  @override
  Future<List<Item>> findByTag(
    String tagName, {
    int limit = 50,
    int offset = 0,
  }) async {
    final ItemPage page = await _items.query(
      ItemQuery(tagNames: <String>[tagName], limit: limit, offset: offset),
    );
    return page.items;
  }

  Future<void> _refreshTagsText(Transaction txn, String itemId) async {
    final List<Map<String, Object?>> rows = await txn.rawQuery(
      'SELECT t.name AS name FROM item_tags it JOIN tags t ON t.id = it.tag_id '
      'WHERE it.item_id = ? ORDER BY t.name COLLATE NOCASE',
      <Object?>[itemId],
    );
    final String text = rows
        .map((Map<String, Object?> r) => r['name']! as String)
        .join(',');
    await txn.update(
      'items',
      <String, Object?>{'tags_text': text},
      where: 'id = ?',
      whereArgs: <Object?>[itemId],
    );
  }
}
