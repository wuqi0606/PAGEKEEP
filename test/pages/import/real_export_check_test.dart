/// 一次性实机校验（不常驻 CI）：解析真实 Edge 导出 HTML。
///
/// 用 `IMPORT_EXPORT_HTML=<path> flutter test test/pages/import/real_export_check_test.dart`
/// 触发；未设置时整体跳过，避免依赖本机数据。
library;

import 'dart:io';

import 'package:bookmark_hub/importers/bookmarks_importer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final String? path = Platform.environment['IMPORT_EXPORT_HTML'];
  test('解析真实导出 HTML', () {
    if (path == null) {
      markTestSkipped('未设置 IMPORT_EXPORT_HTML');
      return;
    }
    final String content = File(path).readAsStringSync();
    final BookmarkParseResult parsed = BookmarkImporter.parse(content);
    // ignore: avoid_print
    print(
      'real-export: entries=${parsed.entries.length} '
      'folders=${parsed.folderCount} issues=${parsed.issues.length} '
      'dups=${parsed.duplicateCount} format=${parsed.format.name}',
    );
    expect(parsed.entries, isNotEmpty);
    expect(parsed.issues, isEmpty);
    expect(parsed.entries.every((BookmarkEntry e) => e.url.isNotEmpty), isTrue);
  });
}
