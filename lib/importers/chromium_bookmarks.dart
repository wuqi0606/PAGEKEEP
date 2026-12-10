/// Chromium 系浏览器 `Bookmarks` JSON 的解析。
///
/// 结构（Edge / Chrome 一致，Edge 多 `synced` 与 `workspaces_v2` 两个根）：
///
/// ```text
/// { "roots": { "bookmark_bar": { "type": "folder", "name": "...", "children": [...] },
///              "other": {...}, "synced": {...} },
///   "version": 1 }
/// ```
///
/// - 节点 `type` 为 `url` 时取 `name` / `url` / `date_added`；
/// - 节点 `type` 为 `folder` 时递归 `children`；
/// - `date_added` 是「1601-01-01 起算的微秒数」字符串。
library;

import 'dart:convert';

import 'bookmark_entry.dart';
import 'bookmark_import_result.dart';
import 'url_normalizer.dart';

/// 1601-01-01 与 1970-01-01 之间的微秒差。
const int _windowsEpochOffsetMicros = 11644473600000000;

/// 解析 Chromium `Bookmarks` JSON。
///
/// 输入不是合法 JSON 或缺少 `roots` 时抛 [FormatException]；单条节点有问题只记
/// [BookmarkIssue] 并跳过。
BookmarkParseResult parseChromiumBookmarksJson(String content) {
  final List<BookmarkIssue> issues = <BookmarkIssue>[];
  final List<BookmarkEntry> entries = <BookmarkEntry>[];
  int folderCount = 0;

  Object? decoded;
  try {
    decoded = jsonDecode(content);
  } on FormatException catch (e) {
    throw FormatException('Bookmarks JSON 不是合法 JSON：${e.message}');
  }
  if (decoded is! Map<String, Object?>) {
    throw const FormatException('Bookmarks JSON 顶层必须是对象');
  }
  final Object? roots = decoded['roots'];
  if (roots is! Map<String, Object?>) {
    throw const FormatException('Bookmarks JSON 缺少 roots 对象');
  }

  void walkFolder(
    Map<String, Object?> folder,
    List<String> path,
    String pathId,
    String location,
  ) {
    folderCount++;
    final Object? children = folder['children'];
    if (children is! List<Object?>) {
      return;
    }
    for (int i = 0; i < children.length; i++) {
      final Object? child = children[i];
      final String childLocation = '$location.children[$i]';
      if (child is! Map<String, Object?>) {
        issues.add(BookmarkIssue('节点不是对象，已跳过', location: childLocation));
        continue;
      }
      final String type = child['type']?.toString() ?? '';
      final String name = child['name']?.toString() ?? '';
      if (type == 'url') {
        final String rawUrl = child['url']?.toString() ?? '';
        if (!isSupportedUrl(rawUrl)) {
          issues.add(
            BookmarkIssue('不支持的链接，已跳过：$rawUrl', location: childLocation),
          );
          continue;
        }
        entries.add(
          BookmarkEntry.fromParsed(
            rawTitle: name,
            rawUrl: rawUrl,
            addedAt: chromiumMicrosToDateTime(child['date_added']),
            folderPath: path,
            folderId: pathId,
            extra: <String, Object?>{
              'format': BookmarkFormat.chromiumJson.wire,
              'rawUrl': rawUrl,
            },
          ),
        );
      } else {
        // folder，以及 Edge 的 workspaces 等带 children 的容器节点，都按目录继续下钻。
        if (name.isNotEmpty) {
          walkFolder(
            child,
            <String>[...path, name],
            '$pathId/$name',
            childLocation,
          );
        } else {
          walkFolder(child, path, pathId, childLocation);
        }
      }
    }
  }

  for (final MapEntry<String, Object?> root in roots.entries) {
    final Object? node = root.value;
    if (node is! Map<String, Object?>) {
      issues.add(BookmarkIssue('根节点不是对象，已跳过', location: 'roots.${root.key}'));
      continue;
    }
    final String declaredName = node['name']?.toString() ?? '';
    final String rootName = declaredName.isEmpty ? root.key : declaredName;
    walkFolder(node, <String>[rootName], root.key, 'roots.${root.key}');
  }

  return BookmarkParseResult(
    format: BookmarkFormat.chromiumJson,
    entries: entries,
    issues: issues,
    duplicateCount: 0,
    folderCount: folderCount,
  );
}

/// 把 Chromium 的「1601 纪元微秒」转成 UTC `DateTime`。
///
/// 空值、0、非数字、早于 1970 的值都返回 `null`（`date_added` 缺失时的常见写法）。
DateTime? chromiumMicrosToDateTime(Object? raw) {
  final String? text = raw?.toString();
  if (text == null || text.isEmpty) {
    return null;
  }
  final int? micros = int.tryParse(text);
  if (micros == null || micros <= 0) {
    return null;
  }
  final int unixMicros = micros - _windowsEpochOffsetMicros;
  if (unixMicros <= 0) {
    return null;
  }
  // 32 位/64 位边界保护：超出 DateTime 可表示范围时按缺失处理。
  if (unixMicros > 8640000000000000000) {
    return null;
  }
  return DateTime.fromMicrosecondsSinceEpoch(unixMicros, isUtc: true);
}
