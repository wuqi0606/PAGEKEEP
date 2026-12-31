import 'dart:convert';

import 'package:drift/drift.dart';

import 'package:bookmarkhub_android/domain/trash/trash_models.dart';
import 'package:bookmarkhub_android/data/db/database.dart';

// ── 回收站仓库 ─────────────────────────────────────────────────────

class SqliteTrashRepository implements TrashRepository {
  SqliteTrashRepository(this.db, {this.clock});

  final AppDatabase db;
  final DateTime Function()? clock;

  @override
  DateTime now() => clock?.call() ?? DateTime.now();

  @override
  Future<List<TrashItem>> loadItems() async {
    final List<TrashItemRow> rows =
        await (db.select(db.trashItems)
              ..orderBy(<OrderClauseGenerator<TrashItems>>[
                (TrashItems t) => OrderingTerm.desc(t.deletedAt),
              ]))
            .get();
    return rows.map(_fromRow).toList();
  }

  TrashItem _fromRow(TrashItemRow row) {
    final List<Object?> rawTags = (jsonDecode(row.tags) as List<dynamic>);
    return TrashItem(
      id: row.id,
      title: row.title,
      platform: row.platform,
      deletedAt: DateTime.parse(row.deletedAt),
      expiresAt: DateTime.parse(row.expiresAt),
      tags: rawTags.map((Object? tag) => '$tag').toList(),
      note: row.note ?? '',
      collectionName: row.collectionName ?? '',
      collectionAvailable: row.collectionAvailable == 1,
    );
  }

  /// 删除条目时写入回收站（快照，含标签与备注）。
  Future<void> add(TrashItem item) async {
    await db
        .into(db.trashItems)
        .insert(
          TrashItemsCompanion(
            id: Value<String>(item.id),
            title: Value<String>(item.title),
            platform: Value<String>(item.platform),
            tags: Value<String>(jsonEncode(item.tags)),
            note: Value<String?>(item.note),
            collectionName: Value<String?>(item.collectionName),
            collectionAvailable: Value<int>(item.collectionAvailable ? 1 : 0),
            deletedAt: Value<String>(item.deletedAt.toIso8601String()),
            expiresAt: Value<String>(item.expiresAt.toIso8601String()),
          ),
          mode: InsertMode.replace,
        );
  }

  @override
  Future<int> cleanupExpired() async {
    return (db.delete(db.trashItems)..where(
          (TrashItems t) =>
              t.expiresAt.isSmallerOrEqualValue(now().toIso8601String()),
        ))
        .go();
  }

  @override
  Future<TrashItem?> restore(String id) async {
    final TrashItemRow? row =
        await (db.select(db.trashItems)
              ..where((TrashItems t) => t.id.equals(id))
              ..limit(1))
            .getSingleOrNull();
    if (row == null) return null;
    final TrashItem item = _fromRow(row);
    await (db.delete(
      db.trashItems,
    )..where((TrashItems t) => t.id.equals(id))).go();
    return item;
  }

  @override
  Future<void> purge(String id) async {
    await (db.delete(
      db.trashItems,
    )..where((TrashItems t) => t.id.equals(id))).go();
  }

  @override
  Future<void> empty() async {
    await db.delete(db.trashItems).go();
  }
}
