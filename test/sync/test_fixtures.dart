/// 同步引擎测试夹具：#9 真实 SQLite 内存库装配 + 样例条目构造。
///
/// 数据层用 #9 的 SQLite 内存库（CoreDatabase.openInMemory）与真实仓储，
/// 判重 / 游标 / 状态一致性都打在真实行为上——不复制 schema、不自造假仓储。
library;

import 'package:bookmark_hub/core/core.dart';

/// 内存库 + 真实仓储装配。
class SyncTestStore {
  /// 打开干净的内存库并装配（每个用例独立一个库）。
  static Future<SyncTestStore> open() async {
    final CoreDatabase db = await CoreDatabase.openInMemory();
    return SyncTestStore._(
      db,
      SqliteItemRepository(db),
      SqliteSyncCursorRepository(db),
    );
  }

  SyncTestStore._(this.database, this.items, this.cursors);

  /// 内存库句柄。
  final CoreDatabase database;

  /// 条目仓储（#9 SQLite 实现）。
  final ItemRepository items;

  /// 游标仓储（#9 SQLite 实现）。
  final SyncCursorRepository cursors;

  /// 关闭库。
  Future<void> close() => database.close();
}

/// 构造同步页里的样例条目（默认值中性：标题固定文案、链接用保留域名）。
Item buildItem({
  required String nativeId,
  Platform platform = Platform.bilibili,
  SourceType sourceType = SourceType.favorite,
  StateValue favoriteState = StateValue.on,
  StateValue likeState = StateValue.unknown,
  String title = '同步样例条目',
  String importBatchId = 'batch-sync',
  DateTime? collectedAt,
}) {
  final DateTime now = DateTime.utc(2026, 12, 7, 12);
  final String key = '${platform.wire}:$nativeId';
  return Item(
    id: '$key:${sourceType.wire}',
    contentKey: key,
    sourceType: sourceType,
    platform: platform,
    nativeId: nativeId,
    title: title,
    url: 'https://www.example.invalid/$key',
    jumpUrl: 'https://www.example.invalid/$key',
    collectedAt: collectedAt ?? now,
    timeConfidence: TimeConfidence.exact,
    status: ItemStatus.available,
    favoriteState: favoriteState,
    likeState: likeState,
    importedAt: now,
    lastSeenAt: now,
    importBatchId: importBatchId,
  );
}
