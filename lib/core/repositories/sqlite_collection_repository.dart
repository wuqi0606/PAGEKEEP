/// 集合仓储的 SQLite 实现（#70，v1 数据层，页面不接）。
library;

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../db/core_database.dart';
import '../models/collection.dart';
import '../models/item.dart';
import 'repositories.dart';

/// [CollectionRepository] 的 SQLite 实现。
///
/// 边界行为（与接口文档一致）：
/// - 集合名唯一且大小写不敏感（建表 [COLLATE NOCASE UNIQUE]）；
/// - 重复加入同一条目是幂等操作，保留首次加入的位置；
/// - 删除集合时事务内先清关联行再删集合行，条目本身不动；
/// - 列表按 position 升序，同 position 按加入时间、再按条目 id 稳定排序。
class SqliteCollectionRepository implements CollectionRepository {
  /// 创建仓储。
  SqliteCollectionRepository(CoreDatabase core, this._items) : _db = core.db;

  final Database _db;
  final ItemRepository _items;

  @override
  Future<List<Collection>> list() async {
    final List<Map<String, Object?>> rows = await _db.query(
      'collections',
      orderBy: 'sort_order ASC, name COLLATE NOCASE ASC, id ASC',
    );
    return rows.map(_fromRow).toList();
  }

  @override
  Future<Collection?> getById(String id) async {
    final Map<String, Object?>? row = await _rowOf(id);
    return row == null ? null : _fromRow(row);
  }

  @override
  Future<Collection> create({
    required String name,
    String? description,
    String? coverItemId,
    int? sortOrder,
  }) async {
    final String trimmed = _validateName(name);
    return _db.transaction<Collection>((Transaction txn) async {
      await _ensureNameAvailable(txn, trimmed);
      final DateTime now = DateTime.now().toUtc();
      final Collection collection = Collection(
        id: 'collection_${now.microsecondsSinceEpoch}_${trimmed.hashCode.abs()}',
        name: trimmed,
        description: _normalizeText(description),
        coverItemId: coverItemId,
        sortOrder: sortOrder ?? await _nextSortOrder(txn),
        createdAt: now,
        updatedAt: now,
      );
      await txn.insert('collections', _toRow(collection));
      return collection;
    });
  }

  @override
  Future<Collection> rename(String id, String name) async {
    final String trimmed = _validateName(name);
    return _db.transaction<Collection>((Transaction txn) async {
      final Map<String, Object?> current = await _rowInTxn(txn, id);
      if (current['name'] == trimmed) {
        return _fromRow(current);
      }
      await _ensureNameAvailable(txn, trimmed, exceptId: id);
      final DateTime now = DateTime.now().toUtc();
      await txn.update(
        'collections',
        <String, Object?>{'name': trimmed, 'updated_at': _iso(now)},
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      return _fromRow(<String, Object?>{
        ...current,
        'name': trimmed,
        'updated_at': _iso(now),
      });
    });
  }

  @override
  Future<Collection> updateDescription(String id, String? description) async {
    return _db.transaction<Collection>((Transaction txn) async {
      final Map<String, Object?> current = await _rowInTxn(txn, id);
      final DateTime now = DateTime.now().toUtc();
      final String? normalized = _normalizeText(description);
      await txn.update(
        'collections',
        <String, Object?>{'description': normalized, 'updated_at': _iso(now)},
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      return _fromRow(<String, Object?>{
        ...current,
        'description': normalized,
        'updated_at': _iso(now),
      });
    });
  }

  @override
  Future<Collection> setCoverItem(String id, String? itemId) async {
    return _db.transaction<Collection>((Transaction txn) async {
      final Map<String, Object?> current = await _rowInTxn(txn, id);
      final DateTime now = DateTime.now().toUtc();
      await txn.update(
        'collections',
        <String, Object?>{'cover_item_id': itemId, 'updated_at': _iso(now)},
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      return _fromRow(<String, Object?>{
        ...current,
        'cover_item_id': itemId,
        'updated_at': _iso(now),
      });
    });
  }

  @override
  Future<void> delete(String id) async {
    await _db.transaction((Transaction txn) async {
      await txn.delete(
        'item_collections',
        where: 'collection_id = ?',
        whereArgs: <Object?>[id],
      );
      await txn.delete(
        'collections',
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
    });
  }

  @override
  Future<void> addItem(String collectionId, String itemId) async {
    await _db.transaction((Transaction txn) async {
      final List<Map<String, Object?>> collections = await txn.query(
        'collections',
        columns: <String>['id'],
        where: 'id = ?',
        whereArgs: <Object?>[collectionId],
        limit: 1,
      );
      if (collections.isEmpty) {
        throw CollectionNotFoundException(collectionId);
      }
      final List<Map<String, Object?>> items = await txn.query(
        'items',
        columns: <String>['id', 'local_deleted_at'],
        where: 'id = ?',
        whereArgs: <Object?>[itemId],
        limit: 1,
      );
      if (items.isEmpty || items.first['local_deleted_at'] != null) {
        throw ArgumentError.value(itemId, 'itemId', '条目不存在或已删除本地');
      }
      final List<Map<String, Object?>> maxRows = await txn.rawQuery(
        'SELECT COALESCE(MAX(position), -1) AS max_position FROM item_collections '
        'WHERE collection_id = ?',
        <Object?>[collectionId],
      );
      final int position = ((maxRows.first['max_position'] as int?) ?? -1) + 1;
      await txn.rawInsert(
        'INSERT OR IGNORE INTO item_collections (item_id, collection_id, position, added_at) '
        'VALUES (?, ?, ?, ?)',
        <Object?>[itemId, collectionId, position, _iso(DateTime.now().toUtc())],
      );
    });
  }

  @override
  Future<void> removeItem(String collectionId, String itemId) async {
    await _db.delete(
      'item_collections',
      where: 'collection_id = ? AND item_id = ?',
      whereArgs: <Object?>[collectionId, itemId],
    );
  }

  @override
  Future<List<Item>> listItems(
    String collectionId, {
    int limit = 100,
    int offset = 0,
  }) async {
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      'SELECT ic.item_id AS item_id FROM item_collections ic '
      'JOIN items i ON i.id = ic.item_id '
      'WHERE ic.collection_id = ? AND i.local_deleted_at IS NULL '
      'ORDER BY ic.position ASC, ic.added_at ASC, ic.item_id ASC '
      'LIMIT ? OFFSET ?',
      <Object?>[collectionId, limit, offset],
    );
    final List<Item> items = <Item>[];
    for (final Map<String, Object?> row in rows) {
      final Item? item = await _items.getById(row['item_id']! as String);
      if (item != null) {
        items.add(item);
      }
    }
    return items;
  }

  @override
  Future<int> countItems(String collectionId) async {
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      'SELECT COUNT(*) AS c FROM item_collections ic '
      'JOIN items i ON i.id = ic.item_id '
      'WHERE ic.collection_id = ? AND i.local_deleted_at IS NULL',
      <Object?>[collectionId],
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  Future<Map<String, Object?>?> _rowOf(String id) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'collections',
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<Map<String, Object?>> _rowInTxn(Transaction txn, String id) async {
    final List<Map<String, Object?>> rows = await txn.query(
      'collections',
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw CollectionNotFoundException(id);
    }
    return rows.first;
  }

  Future<void> _ensureNameAvailable(
    Transaction txn,
    String name, {
    String? exceptId,
  }) async {
    final List<Map<String, Object?>> rows = await txn.query(
      'collections',
      columns: <String>['id'],
      where: 'name = ? COLLATE NOCASE AND id <> ?',
      whereArgs: <Object?>[name, exceptId ?? ''],
      limit: 1,
    );
    if (rows.isNotEmpty) {
      throw CollectionNameConflictException(name);
    }
  }

  Future<int> _nextSortOrder(Transaction txn) async {
    final List<Map<String, Object?>> rows = await txn.rawQuery(
      'SELECT COALESCE(MAX(sort_order), -1) AS next_order FROM collections',
    );
    return ((rows.first['next_order'] as int?) ?? -1) + 1;
  }

  String _validateName(String name) {
    final String trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', '集合名不能为空');
    }
    return trimmed;
  }

  String? _normalizeText(String? text) {
    if (text == null) {
      return null;
    }
    return text.trim().isEmpty ? null : text;
  }

  String _iso(DateTime time) => time.toUtc().toIso8601String();

  Map<String, Object?> _toRow(Collection collection) {
    return <String, Object?>{
      'id': collection.id,
      'name': collection.name,
      'description': collection.description,
      'cover_item_id': collection.coverItemId,
      'sort_order': collection.sortOrder,
      'created_at': _iso(collection.createdAt),
      'updated_at': _iso(collection.updatedAt),
    };
  }

  Collection _fromRow(Map<String, Object?> row) {
    return Collection(
      id: row['id']! as String,
      name: row['name']! as String,
      description: row['description'] as String?,
      coverItemId: row['cover_item_id'] as String?,
      sortOrder: (row['sort_order'] as int?) ?? 0,
      createdAt: _parseTime(row['created_at'] as String?),
      updatedAt: _parseTime(row['updated_at'] as String?),
    );
  }

  DateTime _parseTime(String? raw) {
    if (raw == null) {
      return DateTime.now().toUtc();
    }
    return DateTime.tryParse(raw)?.toUtc() ?? DateTime.now().toUtc();
  }
}
