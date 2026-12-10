/// 书签导入解析器的统一入口。
///
/// 纯解析：不读写数据库、不碰 UI。典型用法：
///
/// ```dart
/// final BookmarkParseResult result = BookmarkImporter.parse(fileContent);
/// for (final BookmarkEntry entry in result.entries) {
///   final Item item = entry.toItem(importBatchId: batchId, importedAt: DateTime.now().toUtc());
///   // 交给数据层落库
/// }
/// ```
library;

import 'bookmark_entry.dart';
import 'bookmark_import_result.dart';
import 'chromium_bookmarks.dart';
import 'netscape_html.dart';

export 'bookmark_entry.dart';
export 'bookmark_import_result.dart';
export 'chromium_bookmarks.dart' show chromiumMicrosToDateTime;
export 'netscape_html.dart' show addDateToDateTime, decodeHtmlEntities;
export 'url_normalizer.dart';

/// 书签导入解析器。
abstract final class BookmarkImporter {
  /// 按内容猜格式：以 `{` 开头按 Chromium JSON，含 Netscape 标记按 HTML。
  ///
  /// 猜不出来时抛 [FormatException]。
  static BookmarkFormat detectFormat(String content) {
    final String head = content.trimLeft();
    if (head.startsWith('{')) {
      return BookmarkFormat.chromiumJson;
    }
    final String lower = head.toLowerCase();
    if (lower.contains('netscape-bookmark-file') || lower.contains('<dl')) {
      return BookmarkFormat.netscapeHtml;
    }
    throw const FormatException(
      '无法识别书签格式：既不是 Chromium Bookmarks JSON，也不是 Netscape 书签 HTML',
    );
  }

  /// 解析书签内容。[format] 为空时自动识别。
  ///
  /// 返回的条目已按去重键去重（同键保留文件里第一条），重复条数记在
  /// [BookmarkParseResult.duplicateCount]。
  static BookmarkParseResult parse(String content, {BookmarkFormat? format}) {
    final BookmarkFormat resolved = format ?? detectFormat(content);
    final BookmarkParseResult raw = switch (resolved) {
      BookmarkFormat.chromiumJson => parseChromiumJson(content),
      BookmarkFormat.netscapeHtml => parseNetscapeHtml(content),
    };
    return _dedupe(raw);
  }

  /// 只按 Chromium JSON 解析（不做去重）。
  static BookmarkParseResult parseChromiumJson(String content) =>
      parseChromiumBookmarksJson(content);

  /// 只按 Netscape HTML 解析（不做去重）。
  static BookmarkParseResult parseNetscapeHtml(String content) =>
      parseNetscapeBookmarksHtml(content);

  static BookmarkParseResult _dedupe(BookmarkParseResult raw) {
    final Map<String, BookmarkEntry> seen = <String, BookmarkEntry>{};
    final List<BookmarkEntry> unique = <BookmarkEntry>[];
    int duplicates = 0;
    for (final BookmarkEntry entry in raw.entries) {
      if (seen.containsKey(entry.dedupeKey)) {
        duplicates++;
        continue;
      }
      seen[entry.dedupeKey] = entry;
      unique.add(entry);
    }
    return BookmarkParseResult(
      format: raw.format,
      entries: unique,
      issues: raw.issues,
      duplicateCount: duplicates,
      folderCount: raw.folderCount,
    );
  }
}
