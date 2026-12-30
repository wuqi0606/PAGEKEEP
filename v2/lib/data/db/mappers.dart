import 'package:drift/drift.dart';

import 'package:bookmarkhub_android/domain/sync/sync_pipeline.dart';
import 'package:bookmarkhub_android/data/db/database.dart';

/// 完整 items 行（25 列）→ drift companion，供新增/替换写入使用。
ItemsCompanion itemCompanion(Map<String, Object?> row) => ItemsCompanion(
      id: Value<String>(row['id'] as String),
      contentKey: Value<String>(row['contentKey'] as String),
      sourceType: Value<String>(row['sourceType'] as String),
      platform: Value<String>(row['platform'] as String),
      nativeId: Value<String>(row['nativeId'] as String),
      title: Value<String>(row['title'] as String),
      summary: Value<String?>(row['summary'] as String?),
      url: Value<String>(row['url'] as String),
      jumpUrl: Value<String>(row['jumpUrl'] as String),
      coverUrl: Value<String?>(row['coverUrl'] as String?),
      authorName: Value<String?>(row['authorName'] as String?),
      authorUrl: Value<String?>(row['authorUrl'] as String?),
      collectedAt: Value<String?>(row['collectedAt'] as String?),
      timeConfidence: Value<String>(row['timeConfidence'] as String),
      sourceFolderId: Value<String?>(row['sourceFolderId'] as String?),
      sourceFolderName: Value<String?>(row['sourceFolderName'] as String?),
      tags: Value<String>((row['tags'] as String?) ?? '[]'),
      note: Value<String?>(row['note'] as String?),
      status: Value<String>((row['status'] as String?) ?? 'available'),
      favoriteState:
          Value<String>((row['favoriteState'] as String?) ?? 'unknown'),
      likeState: Value<String>((row['likeState'] as String?) ?? 'unknown'),
      importedAt: Value<String>(row['importedAt'] as String),
      lastSeenAt: Value<String>(row['lastSeenAt'] as String),
      importBatchId: Value<String>((row['importBatchId'] as String?) ?? 'local'),
      extra: Value<String?>(row['extra'] as String?),
    );

ImportBatchesCompanion importBatchCompanion(SyncBatch batch) =>
    ImportBatchesCompanion(
      id: Value<String>(batch.id),
      kind: Value<String>(batch.kind),
      accountId: Value<String>(batch.accountId),
      startedAt: Value<String>(batch.startedAt.toIso8601String()),
      finishedAt: Value<String>(batch.finishedAt.toIso8601String()),
      status: Value<String>(batch.status.name),
      fetched: Value<int>(batch.fetched),
      added: Value<int>(batch.added),
      updated: Value<int>(batch.updated),
      skipped: Value<int>(batch.skipped),
      failed: Value<int>(batch.failed),
      truncated: Value<int>(batch.truncated ? 1 : 0),
      errorCode: Value<String?>(batch.errorCode),
      errorMessage: Value<String?>(batch.errorMessage),
      skippedIncomplete: Value<int>(batch.skippedIncomplete),
      skippedDuplicate: Value<int>(batch.skippedDuplicate),
    );
