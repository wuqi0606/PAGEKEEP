/// 书签导入的公共结果类型。
library;

import 'bookmark_entry.dart';

/// 支持的书签导出格式。
enum BookmarkFormat {
  /// Chromium 系浏览器的 `Bookmarks` JSON（Edge / Chrome）。
  chromiumJson('chromium_json'),

  /// Netscape Bookmark File 格式的 HTML（浏览器「导出书签」产物）。
  netscapeHtml('netscape_html');

  const BookmarkFormat(this.wire);

  /// 落 `extra` 用的字符串值。
  final String wire;
}

/// 解析过程中跳过或降级的问题记录。
///
/// 解析器对单条坏数据不抛异常，而是跳过并留下一条 issue，保证一次导入不会因为
/// 一个坏链接整体失败。
class BookmarkIssue {
  /// 创建问题记录。
  const BookmarkIssue(this.message, {this.location});

  /// 问题说明。
  final String message;

  /// 出错位置，例如 `roots.bookmark_bar.children[3]` 或 `第 12 行附近`。
  final String? location;

  @override
  String toString() => location == null ? message : '$location: $message';
}

/// 一次解析的结果。
class BookmarkParseResult {
  /// 创建结果。
  const BookmarkParseResult({
    required this.format,
    required this.entries,
    required this.issues,
    required this.duplicateCount,
    required this.folderCount,
  });

  /// 输入格式。
  final BookmarkFormat format;

  /// 去重后的书签条目，按文件内出现顺序。
  final List<BookmarkEntry> entries;

  /// 被跳过或降级的项。
  final List<BookmarkIssue> issues;

  /// 因规范化 URL 重复被丢弃的条目数。
  final int duplicateCount;

  /// 解析到的文件夹个数（包含根节点下的分组）。
  final int folderCount;
}
