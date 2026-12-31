import 'dart:convert';

import 'package:drift/drift.dart';

import 'package:bookmarkhub_android/domain/link_add/link_add_models.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/data/db/database.dart';

// ── 条目仓库 ───────────────────────────────────────────────────────

abstract class ItemRepository {
  Future<List<FavEntry>> loadAll();

  Future<void> saveAll(List<FavEntry> entries);

  Future<void> delete(String id);

  /// 更新一条条目的标题（#232：详情页「改标题」入口的落点）。
  ///
  /// 返回**受影响行数**。调用方必须判 `affected != 1` 为失败——命中 0 行
  /// （`rowId` 为空串、或库行已被删）**不算改成功**，不能静默当作成功。
  ///
  /// 同时清掉该行 `extra.titleMissing`：改标题是「标题待补」这个标记的出口
  /// （#231 §2.1 第 3 条）。
  Future<int> updateItemTitle(String rowId, String newTitle);
}

const Map<String, String> _platformKeys = <String, String>{
  'B站': 'bilibili',
  '知乎': 'zhihu',
  '小红书': 'xiaohongshu',
  '小黑盒': 'xiaoheihe',
  '贴吧': 'tieba',
  '浏览器': 'browser',
};

class SqliteItemRepository implements ItemRepository {
  SqliteItemRepository(this.db);

  final AppDatabase db;

  @override
  Future<List<FavEntry>> loadAll() async {
    final List<ItemRow> rows = await db.select(db.items).get();
    return rows.map((ItemRow row) => favEntryFromRow(row.toJson())).toList();
  }

  @override
  Future<void> saveAll(List<FavEntry> entries) async {
    final String now = DateTime.now().toIso8601String();
    await db.transaction(() async {
      for (final FavEntry entry in entries) {
        final String platformKey =
            _platformKeys[entry.platform] ?? entry.platform;
        final String nativeId = entry.id;
        final String contentKey = '$platformKey:$nativeId';
        final String id = '$platformKey:$nativeId:favorite';
        final String url = platformKey == 'bilibili'
            ? 'https://www.bilibili.com/video/$nativeId'
            : '';
        await db
            .into(db.items)
            .insert(
              ItemsCompanion(
                id: Value<String>(id),
                contentKey: Value<String>(contentKey),
                sourceType: const Value<String>('favorite'),
                platform: Value<String>(platformKey),
                nativeId: Value<String>(nativeId),
                title: Value<String>(
                  entry.title.isEmpty ? itemPlaceholderTitle : entry.title,
                ),
                summary: Value<String?>(entry.summary),
                url: Value<String>(url),
                jumpUrl: Value<String>(url),
                coverUrl: Value<String?>(entry.coverUrl),
                authorName: Value<String?>(entry.authorName),
                authorUrl: const Value<String?>(null),
                collectedAt: Value<String?>(
                  entry.collectedAt?.toIso8601String(),
                ),
                timeConfidence: Value<String>(
                  entry.collectedAt == null ? 'unknown' : 'exact',
                ),
                sourceFolderId: const Value<String?>(null),
                sourceFolderName: Value<String?>(entry.sourceFolderName),
                tags: const Value<String>('[]'),
                note: const Value<String?>(null),
                status: Value<String>(entry.available ? 'available' : 'gone'),
                favoriteState: const Value<String>('on'),
                likeState: const Value<String>('unknown'),
                importedAt: Value<String>(now),
                lastSeenAt: Value<String>(now),
                importBatchId: const Value<String>('local'),
                // 补过默认标题的条目在 extra 里留标记，界面据此区分「平台真名」与「我们补的」。
                extra: Value<String?>(
                  entry.title.isEmpty
                      ? jsonEncode(<String, Object?>{'titleMissing': true})
                      : null,
                ),
              ),
              mode: InsertMode.replace,
            );
      }
    });
  }

  @override
  Future<void> delete(String id) async {
    await (db.delete(db.items)..where((Items t) => t.nativeId.equals(id))).go();
  }

  @override
  Future<int> updateItemTitle(String rowId, String newTitle) async {
    final String now = DateTime.now().toIso8601String();
    return db.transaction(() async {
      final ItemRow? row =
          await (db.select(db.items)
                ..where((Items t) => t.id.equals(rowId))
                ..limit(1))
              .getSingleOrNull();
      if (row == null) return 0;
      // 改标题是「标题待补」这个标记的出口（#231 §2.1 第 3 条）：把该行的
      // extra.titleMissing 清掉，**extra 里其余字段原样保留**（如手动添加的
      // `manual: true`）。清完为空就写 null。
      final Map<String, Object?> extra = decodeExtraMap(row.extra)
        ..remove('titleMissing');
      return (db.update(
        db.items,
      )..where((Items t) => t.id.equals(rowId))).write(
        ItemsCompanion(
          title: Value<String>(newTitle),
          extra: Value<String?>(extra.isEmpty ? null : jsonEncode(extra)),
          lastSeenAt: Value<String>(now),
        ),
      );
    });
  }
}
