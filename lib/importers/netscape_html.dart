/// Netscape Bookmark File（浏览器「导出书签」的 HTML）解析。
///
/// 格式骨架：
///
/// ```html
/// <!DOCTYPE NETSCAPE-Bookmark-file-1>
/// <DL><p>
///     <DT><H3 ADD_DATE="1710000000">文件夹</H3>
///     <DL><p>
///         <DT><A HREF="https://example.com/" ADD_DATE="1710000000">标题</A>
///     </DL><p>
/// </DL><p>
/// ```
///
/// - 文件夹由 `<DT><H3>` 的文本给出，`<DL>` 开标签把它压栈，`</DL>` 弹栈；
/// - 条目是 `<A HREF=... ADD_DATE=...>标题</A>`，`ADD_DATE` 是秒级 Unix 时间；
/// - 属性可能用双引号或单引号，标签大小写不定，标题里可能有 HTML 实体。
library;

import 'bookmark_entry.dart';
import 'bookmark_import_result.dart';
import 'url_normalizer.dart';

final RegExp _tagPattern = RegExp(
  r'''<\s*(/?)\s*([a-zA-Z][a-zA-Z0-9]*)((?:[^>"']|"[^"]*"|'[^']*')*?)/?\s*>''',
);
final RegExp _attrPattern = RegExp(
  r'''([a-zA-Z_:][-a-zA-Z0-9_:.]*)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))''',
);

/// 解析 Netscape Bookmark File HTML。
///
/// 内容不像 Netscape 书签（没有 `NETSCAPE-Bookmark-file` 也没有 `<DL>`）时抛
/// [FormatException]；单条坏链接记为 [BookmarkIssue] 跳过。
BookmarkParseResult parseNetscapeBookmarksHtml(String content) {
  final List<BookmarkIssue> issues = <BookmarkIssue>[];
  final List<BookmarkEntry> entries = <BookmarkEntry>[];
  final List<String> folderStack = <String>[];
  int folderCount = 0;

  String? pendingFolder;
  String? capturing; // 'h3' 或 'a'
  final StringBuffer capturedText = StringBuffer();

  String? anchorHref;
  String? anchorAddDate;

  int lastEnd = 0;

  void flushText(int end) {
    if (capturing == null || end <= lastEnd) {
      return;
    }
    capturedText.write(decodeHtmlEntities(content.substring(lastEnd, end)));
  }

  for (final RegExpMatch match in _tagPattern.allMatches(content)) {
    flushText(match.start);
    lastEnd = match.end;

    final bool isClose = match.group(1) == '/';
    final String tag = (match.group(2) ?? '').toLowerCase();
    final String attrs = match.group(3) ?? '';

    if (!isClose) {
      switch (tag) {
        case 'h3':
          capturing = 'h3';
          capturedText.clear();
        case 'a':
          capturing = 'a';
          capturedText.clear();
          final Map<String, String> parsed = _parseAttributes(attrs);
          anchorHref = parsed['href'];
          anchorAddDate = parsed['add_date'];
        case 'dl':
          if (pendingFolder != null) {
            folderStack.add(pendingFolder);
            folderCount++;
            pendingFolder = null;
          }
        default:
          break;
      }
      continue;
    }

    switch (tag) {
      case 'h3':
        pendingFolder = capturedText.toString().trim();
        capturedText.clear();
        capturing = null;
      case 'a':
        final String rawUrl = anchorHref ?? '';
        final String title = capturedText.toString().trim();
        if (rawUrl.isEmpty) {
          issues.add(BookmarkIssue('缺少 HREF 的条目，已跳过：$title'));
        } else if (!isSupportedUrl(rawUrl)) {
          issues.add(BookmarkIssue('不支持的链接，已跳过：$rawUrl'));
        } else {
          entries.add(
            BookmarkEntry.fromParsed(
              rawTitle: title,
              rawUrl: rawUrl,
              addedAt: addDateToDateTime(anchorAddDate),
              folderPath: List<String>.of(folderStack),
              folderId: _folderId(folderStack),
              extra: <String, Object?>{
                'format': BookmarkFormat.netscapeHtml.wire,
                'rawUrl': rawUrl,
              },
            ),
          );
        }
        capturedText.clear();
        capturing = null;
        anchorHref = null;
        anchorAddDate = null;
      case 'dl':
        if (folderStack.isNotEmpty) {
          folderStack.removeLast();
        }
      default:
        break;
    }
  }

  if (!content.contains('NETSCAPE-Bookmark-file') &&
      folderCount == 0 &&
      entries.isEmpty) {
    throw const FormatException(
      '内容不像 Netscape 书签 HTML（缺少 NETSCAPE-Bookmark-file 与条目）',
    );
  }

  return BookmarkParseResult(
    format: BookmarkFormat.netscapeHtml,
    entries: entries,
    issues: issues,
    duplicateCount: 0,
    folderCount: folderCount,
  );
}

/// 把 Netscape HTML 的 `ADD_DATE`（秒级 Unix 时间）转成 UTC `DateTime`。
///
/// 空值、"0"、非数字都返回 `null`。
DateTime? addDateToDateTime(String? raw) {
  if (raw == null) {
    return null;
  }
  final String text = raw.trim();
  if (text.isEmpty) {
    return null;
  }
  final int? seconds = int.tryParse(text);
  if (seconds == null || seconds <= 0) {
    return null;
  }
  return DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);
}

String _folderId(List<String> folderStack) {
  if (folderStack.isEmpty) {
    return 'netscape';
  }
  return 'netscape/${folderStack.join('/')}';
}

Map<String, String> _parseAttributes(String attrs) {
  final Map<String, String> result = <String, String>{};
  for (final RegExpMatch m in _attrPattern.allMatches(attrs)) {
    final String name = (m.group(1) ?? '').toLowerCase();
    final String value = m.group(2) ?? m.group(3) ?? m.group(4) ?? '';
    result[name] = decodeHtmlEntities(value);
  }
  return result;
}

/// 解码书签 HTML 里常见的实体。
String decodeHtmlEntities(String input) {
  if (!input.contains('&')) {
    return input;
  }
  return input.replaceAllMapped(
    RegExp(r'&(#[xX][0-9a-fA-F]+|#[0-9]+|[a-zA-Z][a-zA-Z0-9]*);'),
    (Match match) {
      final String body = match.group(1) ?? '';
      if (body.startsWith('#x') || body.startsWith('#X')) {
        final int? code = int.tryParse(body.substring(2), radix: 16);
        return code == null ? match.group(0)! : String.fromCharCode(code);
      }
      if (body.startsWith('#')) {
        final int? code = int.tryParse(body.substring(1));
        return code == null ? match.group(0)! : String.fromCharCode(code);
      }
      switch (body) {
        case 'amp':
          return '&';
        case 'lt':
          return '<';
        case 'gt':
          return '>';
        case 'quot':
          return '"';
        case 'apos':
          return "'";
        case 'nbsp':
          return ' ';
        default:
          return match.group(0)!;
      }
    },
  );
}
