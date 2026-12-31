import 'package:drift/drift.dart';

import 'package:bookmarkhub_android/data/platform/adapters.dart';
import 'package:bookmarkhub_android/domain/sync/sync_pipeline.dart';
import 'package:bookmarkhub_android/data/db/database.dart';
import 'package:bookmarkhub_android/data/db/mappers.dart';

// ── 同步写入仓库（#179 写入管线）────────────────────────────────────

/// Drift 版的同步写入存储。
///
/// 三条规则在这里落地：
/// - **用户改过的内容不被覆盖**：`tags` / `note` 是用户所有，更新时根本不碰；
///   `title` / `summary` 靠 `platform_value_snapshot` 快照判定（#179 §4.3 B 方案）；
/// - **不写半成品**：一条的写入与快照更新放在同一个事务里；
/// - **一批一记录**：批次写 `import_batches`。
class SqliteSyncItemStore implements SyncItemStore {
  SqliteSyncItemStore(this.db);

  final AppDatabase db;

  @override
  Future<ExistingItem?> find(String id) async {
    final ItemRow? row =
        await (db.select(db.items)
              ..where((Items t) => t.id.equals(id))
              ..limit(1))
            .getSingleOrNull();
    if (row == null) return null;
    final List<PlatformValueSnapshotRow> snapshotRows = await (db.select(
      db.platformValueSnapshots,
    )..where((PlatformValueSnapshots t) => t.itemId.equals(id))).get();
    final Map<String, Object?> snapshot = <String, Object?>{};
    for (final PlatformValueSnapshotRow row in snapshotRows) {
      snapshot[row.field] = row.value;
    }
    return ExistingItem(values: row.toJson(), snapshot: snapshot);
  }

  @override
  Future<void> upsert(SyncWrite write) async {
    await db.transaction(() async {
      if (write.isNew) {
        await db
            .into(db.items)
            .insert(
              itemCompanion(<String, Object?>{
                'id': write.id,
                'contentKey': write.contentKey,
                'sourceType': write.sourceType,
                'platform': write.platform,
                'nativeId': write.nativeId,
                'title': write.fields['title'] ?? placeholderTitle,
                'summary': write.fields['summary'],
                'url': write.fields['url'],
                'jumpUrl': write.fields['jumpUrl'],
                'coverUrl': write.fields['coverUrl'],
                'authorName': write.fields['authorName'],
                'authorUrl': write.fields['authorUrl'],
                'collectedAt': write.fields['collectedAt'],
                'timeConfidence': write.fields['timeConfidence'] ?? 'unknown',
                'sourceFolderId': write.fields['sourceFolderId'],
                'sourceFolderName': write.fields['sourceFolderName'],
                // 用户所有：首次写入给默认空值，之后永不覆盖。
                'tags': '[]',
                'note': null,
                'status': write.fields['status'] ?? 'available',
                'favoriteState': write.fields['favoriteState'] ?? 'unknown',
                'likeState': write.fields['likeState'] ?? 'unknown',
                'importedAt': write.importedAt,
                'lastSeenAt': write.lastSeenAt,
                'importBatchId': write.importBatchId,
                'extra': write.fields['extra'],
              }),
            );
      } else {
        // 只写这次真正要改的字段；tags / note 不在 SET 里，永不被覆盖。
        Value<String> title = const Value<String>.absent();
        Value<String?> summary = const Value<String?>.absent();
        Value<String?> coverUrl = const Value<String?>.absent();
        Value<String?> authorName = const Value<String?>.absent();
        Value<String?> authorUrl = const Value<String?>.absent();
        Value<String?> collectedAt = const Value<String?>.absent();
        Value<String> timeConfidence = const Value<String>.absent();
        Value<String> status = const Value<String>.absent();
        Value<String> favoriteState = const Value<String>.absent();
        Value<String> likeState = const Value<String>.absent();
        Value<String> url = const Value<String>.absent();
        Value<String> jumpUrl = const Value<String>.absent();
        Value<String?> sourceFolderId = const Value<String?>.absent();
        Value<String?> sourceFolderName = const Value<String?>.absent();
        Value<String?> extra = const Value<String?>.absent();
        for (final MapEntry<String, Object?> entry in write.fields.entries) {
          final Object? value = entry.value;
          switch (entry.key) {
            case 'title':
              title = Value<String>(value as String);
            case 'summary':
              summary = Value<String?>(value as String?);
            case 'coverUrl':
              coverUrl = Value<String?>(value as String?);
            case 'authorName':
              authorName = Value<String?>(value as String?);
            case 'authorUrl':
              authorUrl = Value<String?>(value as String?);
            case 'collectedAt':
              collectedAt = Value<String?>(value as String?);
            case 'timeConfidence':
              timeConfidence = Value<String>(value as String);
            case 'status':
              status = Value<String>(value as String);
            case 'favoriteState':
              favoriteState = Value<String>(value as String);
            case 'likeState':
              likeState = Value<String>(value as String);
            case 'url':
              url = Value<String>(value as String);
            case 'jumpUrl':
              jumpUrl = Value<String>(value as String);
            case 'sourceFolderId':
              sourceFolderId = Value<String?>(value as String?);
            case 'sourceFolderName':
              sourceFolderName = Value<String?>(value as String?);
            case 'extra':
              extra = Value<String?>(value as String?);
          }
        }
        // 平台侧什么都没变时，importBatchId 保持原样（它记的是「写入这条内容的那一批」）。
        await (db.update(
          db.items,
        )..where((Items t) => t.id.equals(write.id))).write(
          ItemsCompanion(
            title: title,
            summary: summary,
            coverUrl: coverUrl,
            authorName: authorName,
            authorUrl: authorUrl,
            collectedAt: collectedAt,
            timeConfidence: timeConfidence,
            status: status,
            favoriteState: favoriteState,
            likeState: likeState,
            url: url,
            jumpUrl: jumpUrl,
            sourceFolderId: sourceFolderId,
            sourceFolderName: sourceFolderName,
            extra: extra,
            lastSeenAt: Value<String>(write.lastSeenAt),
            importBatchId: write.fields.isNotEmpty
                ? Value<String>(write.importBatchId)
                : const Value<String>.absent(),
          ),
        );
      }
      // 快照：记「上次从平台写进来的值」，供下一次判定用户改没改过。
      for (final MapEntry<String, Object?> entry in write.snapshot.entries) {
        await db
            .into(db.platformValueSnapshots)
            .insert(
              PlatformValueSnapshotsCompanion(
                itemId: Value<String>(write.id),
                field: Value<String>(entry.key),
                value: Value<String?>(
                  entry.value == null ? null : '${entry.value}',
                ),
                updatedAt: Value<String>(write.lastSeenAt),
              ),
              mode: InsertMode.replace,
            );
      }
    });
  }

  @override
  Future<void> saveBatch(SyncBatch batch) async {
    await db
        .into(db.importBatches)
        .insert(importBatchCompanion(batch), mode: InsertMode.replace);
  }

  @override
  Future<bool> hasSyncedFolder(String platform, String folderId) async {
    final ItemRow? row =
        await (db.select(db.items)
              ..where(
                (Items t) =>
                    t.platform.equals(platform) &
                    t.sourceFolderId.equals(folderId),
              )
              ..limit(1))
            .getSingleOrNull();
    return row != null;
  }
}
