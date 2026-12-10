/// 测试夹具：内存库 + 样例条目。
library;

import 'package:bookmark_hub/core/core.dart';

/// 打开一个干净的内存库。
Future<CoreDatabase> openTestDatabase() => CoreDatabase.openInMemory();

/// 造一条可用的条目。
Item buildItem({
  String id = 'bilibili:BV1test:favorite',
  String contentKey = 'bilibili:BV1test',
  SourceType sourceType = SourceType.favorite,
  String title = '露营装备清单',
  String? summary,
  String? note,
  List<String> tags = const <String>[],
  StateValue favoriteState = StateValue.on,
  StateValue likeState = StateValue.unknown,
  ItemStatus status = ItemStatus.available,
  String importBatchId = 'batch-1',
  DateTime? collectedAt,
  String? folderId,
  Platform platform = Platform.bilibili,
}) {
  final DateTime now = DateTime.utc(2026, 12, 7, 4);
  return Item(
    id: id,
    contentKey: contentKey,
    sourceType: sourceType,
    platform: platform,
    nativeId: 'BV1test',
    title: title,
    summary: summary,
    url: 'https://www.bilibili.com/video/BV1test',
    jumpUrl: 'bilibili://video/BV1test',
    coverUrl: 'https://example.invalid/cover.jpg',
    authorName: '测试UP',
    collectedAt: collectedAt ?? now,
    timeConfidence: TimeConfidence.exact,
    sourceFolderId: folderId,
    sourceFolderName: folderId == null ? null : '默认收藏夹',
    tags: tags,
    note: note,
    status: status,
    favoriteState: favoriteState,
    likeState: likeState,
    importedAt: now,
    lastSeenAt: now,
    importBatchId: importBatchId,
  );
}
