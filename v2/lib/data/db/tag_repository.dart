import 'dart:convert';

import 'package:drift/drift.dart';

import 'package:bookmarkhub_android/data/db/database.dart';
import 'package:bookmarkhub_android/domain/tags/tag.dart';

/// 标签 SQLite 仓储：tags 表存标签与颜色，条目 tags 列（JSON 名称数组）存关联。
class SqliteTagRepository implements TagRepository {
  SqliteTagRepository(this.db);

  final AppDatabase db;

  @override
  Future<List<Tag>> loadTags() async {
    final List<TagRow> rows =
        await (db.select(db.tags)..orderBy([
              (Tags t) => OrderingTerm(expression: t.name.lower()),
              (Tags t) => OrderingTerm(expression: t.name),
            ]))
            .get();
    final List<ItemRow> items = await db.select(db.items).get();
    final Map<String, int> counts = <String, int>{};
    for (final ItemRow item in items) {
      for (final String name in _decodeNames(item.tags).toSet()) {
        counts[name] = (counts[name] ?? 0) + 1;
      }
    }
    return rows
        .map(
          (TagRow row) => Tag(
            id: '${row.id}',
            name: row.name,
            colorValue: row.color,
            itemCount: counts[row.name] ?? 0,
          ),
        )
        .toList();
  }

  @override
  Future<Tag> createTag(String name, int colorValue) async {
    final String trimmed = name.trim();
    return db.transaction(() async {
      final TagRow? duplicate = await _findByName(trimmed);
      if (duplicate != null) throw TagDuplicateException(duplicate.name);
      final int id = await db
          .into(db.tags)
          .insert(
            TagsCompanion(
              name: Value<String>(trimmed),
              color: Value<int>(colorValue),
            ),
          );
      return Tag(id: '$id', name: trimmed, colorValue: colorValue);
    });
  }

  @override
  Future<Tag> renameTag(String tagId, String name) async {
    final String trimmed = name.trim();
    return db.transaction(() async {
      final TagRow row = await _requireTag(tagId);
      final TagRow? duplicate = await _findByName(trimmed, exceptId: row.id);
      if (duplicate != null) throw TagDuplicateException(duplicate.name);
      await (db.update(db.tags)..where((Tags t) => t.id.equals(row.id))).write(
        TagsCompanion(name: Value<String>(trimmed)),
      );
      final int count = await _rewriteItems(
        (List<String> names) =>
            names.map((String n) => n == row.name ? trimmed : n).toList(),
      );
      return Tag(
        id: '${row.id}',
        name: trimmed,
        colorValue: row.color,
        itemCount: count,
      );
    });
  }

  @override
  Future<TagMergeResult> mergeTag(String fromId, String toId) async {
    return db.transaction(() async {
      final TagRow from = await _requireTag(fromId);
      final TagRow to = await _requireTag(toId);
      if (from.id == to.id) {
        throw StateError('Cannot merge a tag into itself');
      }
      final List<ItemRow> items = await db.select(db.items).get();
      for (final ItemRow item in items) {
        final List<String> before = _decodeNames(item.tags);
        if (!before.contains(from.name)) continue;
        final List<String> after = <String>[];
        for (final String name in before) {
          final String mapped = name == from.name ? to.name : name;
          if (!after.contains(mapped)) after.add(mapped);
        }
        if (!_sameList(before, after)) {
          await _updateItemTags(item.id, after);
        }
      }
      await (db.delete(db.tags)..where((Tags t) => t.id.equals(from.id))).go();
      final int count = await _countItemsForTag(to.name);
      return TagMergeResult(
        target: Tag(
          id: '${to.id}',
          name: to.name,
          colorValue: to.color,
          itemCount: count,
        ),
        movedItems: count,
      );
    });
  }

  @override
  Future<void> deleteTag(String tagId) async {
    await db.transaction(() async {
      final TagRow row = await _requireTag(tagId);
      await _rewriteItems(
        (List<String> names) =>
            names.where((String name) => name != row.name).toList(),
      );
      await (db.delete(db.tags)..where((Tags t) => t.id.equals(row.id))).go();
    });
  }

  Future<TagRow> _requireTag(String tagId) async {
    final int? id = int.tryParse(tagId);
    if (id == null) throw StateError('Tag not found: $tagId');
    final TagRow? row =
        await (db.select(db.tags)
              ..where((Tags t) => t.id.equals(id))
              ..limit(1))
            .getSingleOrNull();
    if (row == null) throw StateError('Tag not found: $tagId');
    return row;
  }

  Future<TagRow?> _findByName(String name, {int? exceptId}) async {
    final String key = name.toLowerCase();
    final List<TagRow> rows = await db.select(db.tags).get();
    for (final TagRow row in rows) {
      if (row.id != exceptId && row.name.toLowerCase() == key) return row;
    }
    return null;
  }

  /// 重写所有条目 tags 列，返回受影响条目数。
  Future<int> _rewriteItems(
    List<String> Function(List<String>) transform,
  ) async {
    final List<ItemRow> items = await db.select(db.items).get();
    int changed = 0;
    for (final ItemRow item in items) {
      final List<String> before = _decodeNames(item.tags);
      final List<String> after = transform(before);
      if (_sameList(before, after)) continue;
      await _updateItemTags(item.id, after);
      changed++;
    }
    return changed;
  }

  Future<void> _updateItemTags(String itemId, List<String> names) async {
    await (db.update(db.items)..where((Items t) => t.id.equals(itemId))).write(
      ItemsCompanion(tags: Value<String>(jsonEncode(names))),
    );
  }

  Future<int> _countItemsForTag(String name) async {
    final List<ItemRow> items = await db.select(db.items).get();
    return items
        .where((ItemRow item) => _decodeNames(item.tags).contains(name))
        .length;
  }

  static List<String> _decodeNames(String raw) {
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is List<dynamic>) {
        return decoded.map((Object? e) => '$e').toList();
      }
    } catch (_) {
      // 坏数据当成无标签。
    }
    return <String>[];
  }

  static bool _sameList(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
