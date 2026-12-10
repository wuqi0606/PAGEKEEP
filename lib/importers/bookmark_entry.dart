/// 解析出的一条书签，以及与统一条目 [Item] 的转换。
library;

import 'package:bookmark_hub/core/models/item.dart';

// 用前缀导入：本类有同名字段 dedupeKey，直接导入会与字段冲突。
import 'url_normalizer.dart' as url_normalizer;

/// 书签导入的中间结构。
///
/// 只承载解析结果，不做落库；`docs/item.schema.json` 的书签子集对应关系：
/// - `title` → [title]
/// - `url` / `jumpUrl` → [url]（规范化后）
/// - `collectedAt` → [addedAt]
/// - `sourceType` → 固定 `bookmark`
/// - `sourceFolderId` / `sourceFolderName` → [folderId] / [folderName]
/// - `nativeId` / `contentKey` / `id` → 由规范化 URL 派生
class BookmarkEntry {
  /// 创建条目。一般通过 [BookmarkEntry.fromParsed] 构造。
  const BookmarkEntry({
    required this.title,
    required this.rawUrl,
    required this.url,
    required this.dedupeKey,
    required this.nativeId,
    required this.addedAt,
    required this.folderPath,
    required this.folderId,
    required this.folderName,
    required this.extra,
  });

  /// 从解析出的原始字段构造，同时完成 URL 规范化与主键派生。
  ///
  /// [rawUrl] 必须是 http / https，否则抛 [FormatException]（调用方应先判
  /// [isSupportedUrl] 并记为跳过项）。
  factory BookmarkEntry.fromParsed({
    required String rawTitle,
    required String rawUrl,
    required DateTime? addedAt,
    required List<String> folderPath,
    required String? folderId,
    Map<String, Object?>? extra,
  }) {
    final String url = url_normalizer.normalizeUrl(rawUrl);
    final String key = url_normalizer.dedupeKey(rawUrl);
    final String title = rawTitle.trim().isEmpty
        ? _fallbackTitle(url)
        : rawTitle.trim();
    return BookmarkEntry(
      title: title,
      rawUrl: rawUrl,
      url: url,
      dedupeKey: key,
      nativeId: url_normalizer.nativeIdForUrl(rawUrl),
      addedAt: addedAt?.toUtc(),
      folderPath: List<String>.unmodifiable(folderPath),
      folderId: folderId,
      folderName: folderPath.isEmpty ? null : folderPath.join(' / '),
      extra: extra,
    );
  }

  /// 显示标题；原始标题为空时用主机名兜底。
  final String title;

  /// 平台原始 URL（未规范化），仅用于排查。
  final String rawUrl;

  /// 规范化后的 URL，落 `url` 与 `jumpUrl`。
  final String url;

  /// 去重键（规范化 URL 去掉 fragment），同键视为同一条书签。
  final String dedupeKey;

  /// 平台内 ID：去重键的 SHA-1 前 16 位。
  final String nativeId;

  /// 加入书签时间（UTC）；两种格式的原值都换算到这里。
  final DateTime? addedAt;

  /// 文件夹路径，例如 `['收藏夹栏', '工作', '招聘']`；根节点的显示名会出现在第一位。
  final List<String> folderPath;

  /// 文件夹路径 ID，例如 `bookmark_bar/工作/招聘`；根节点用 JSON 的根键名。
  final String? folderId;

  /// 文件夹显示名（路径用 ` / ` 连接），落 `sourceFolderName`。
  final String? folderName;

  /// 原始字段留档（格式、原始 URL、路径数组等），落 `extra`。
  final Map<String, Object?>? extra;

  /// 统一主键：`browser:<nativeId>:bookmark`。
  String get id => 'browser:$nativeId:bookmark';

  /// 内容去重键：`browser:<nativeId>`。
  String get contentKey => 'browser:$nativeId';

  /// 转为统一条目。
  ///
  /// [importBatchId] 与 [importedAt] 由调用方（导入流程）提供；本解析器不知道批次，
  /// 也不落库。
  Item toItem({required String importBatchId, required DateTime importedAt}) {
    return Item(
      id: id,
      contentKey: contentKey,
      sourceType: SourceType.bookmark,
      platform: Platform.browser,
      nativeId: nativeId,
      title: title,
      url: url,
      jumpUrl: url,
      collectedAt: addedAt,
      timeConfidence: addedAt == null
          ? TimeConfidence.unknown
          : TimeConfidence.exact,
      sourceFolderId: folderId,
      sourceFolderName: folderName,
      status: ItemStatus.available,
      favoriteState: StateValue.unknown,
      likeState: StateValue.unknown,
      importedAt: importedAt,
      lastSeenAt: importedAt,
      importBatchId: importBatchId,
      extra: extra,
    );
  }

  static String _fallbackTitle(String url) {
    final Uri? uri = Uri.tryParse(url);
    if (uri != null && uri.host.isNotEmpty) {
      return uri.host;
    }
    return url;
  }
}
