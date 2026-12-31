import 'dart:convert';

import 'package:drift/drift.dart';

import 'package:bookmarkhub_android/domain/link_add/link_add_models.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/domain/sync/sync_pipeline.dart';
import 'package:bookmarkhub_android/data/db/database.dart';
import 'package:bookmarkhub_android/data/db/mappers.dart';

// ── 手动添加链接的存储（#199）──────────────────────────────────────

/// 真实库版的手动添加：按内容去重键 / 规范化 URL 查重，写入一条 `sourceType=bookmark` 的条目。
class SqliteLinkAddRepository implements LinkAddRepository {
  SqliteLinkAddRepository(this.db);

  final AppDatabase db;

  @override
  Future<FavEntry?> findByContentKey(String contentKey) async {
    final ItemRow? row =
        await (db.select(db.items)
              ..where((Items t) => t.contentKey.equals(contentKey))
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : favEntryFromRow(row.toJson());
  }

  @override
  Future<FavEntry?> findByUrl(String url) async {
    final ItemRow? row =
        await (db.select(db.items)
              ..where((Items t) => t.url.equals(url))
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : favEntryFromRow(row.toJson());
  }

  @override
  Future<FavEntry> insertBookmark(LinkAddDraft draft) async {
    final DateTime now = DateTime.now();
    final String batchId = 'manual-${now.microsecondsSinceEpoch}';
    // 标题只有两档来源（#199 §4.1 的 ① 与 ③），两者都算「待补」：
    // ① 是从分享文本里猜的，③ 是占位。所以 extra.titleMissing 一律为 true。
    final bool missing = draft.title == null || draft.title!.isEmpty;
    final String title = missing ? itemPlaceholderTitle : draft.title!;
    final String extra = jsonEncode(<String, Object?>{
      'titleMissing': true,
      'manual': true,
    });
    final SyncBatch batch = SyncBatch(
      id: batchId,
      kind: 'manual',
      accountId: 'manual',
      startedAt: now,
      finishedAt: now,
      status: BatchStatus.succeeded,
      fetched: 1,
      added: 1,
      updated: 0,
      skipped: 0,
      failed: 0,
      truncated: false,
    );

    await db.transaction(() async {
      await db
          .into(db.items)
          .insert(
            itemCompanion(<String, Object?>{
              'id': draft.id,
              'contentKey': draft.contentKey,
              'sourceType': 'bookmark',
              'platform': draft.platform,
              'nativeId': draft.nativeId,
              'title': title,
              'summary': null,
              'url': draft.url,
              'jumpUrl': draft.url,
              'coverUrl': null,
              'authorName': null,
              'authorUrl': null,
              // 用户没说收藏时间，不编一个（#199 §4.4）。
              'collectedAt': null,
              'timeConfidence': 'unknown',
              'sourceFolderId': null,
              'sourceFolderName': null,
              'tags': '[]',
              'note': null,
              'status': 'available',
              // 平台侧状态未验证，不能假设「已收藏」。
              'favoriteState': 'unknown',
              'likeState': 'unknown',
              'importedAt': now.toIso8601String(),
              'lastSeenAt': now.toIso8601String(),
              'importBatchId': batchId,
              'extra': extra,
            }),
          );
      // 批次 kind=manual（#199 §7 的扩充）。
      await db
          .into(db.importBatches)
          .insert(importBatchCompanion(batch), mode: InsertMode.replace);
    });

    final ItemRow row =
        await (db.select(db.items)
              ..where((Items t) => t.id.equals(draft.id))
              ..limit(1))
            .getSingle();
    return favEntryFromRow(row.toJson());
  }
}
