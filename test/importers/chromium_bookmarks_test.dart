import 'dart:io';

import 'package:bookmark_hub/importers/bookmark_import_result.dart';
import 'package:bookmark_hub/importers/chromium_bookmarks.dart';
import 'package:flutter_test/flutter_test.dart';

String _fixture(String name) =>
    File('test/importers/fixtures/$name').readAsStringSync();

void main() {
  group('Chromium Bookmarks JSON', () {
    late BookmarkParseResult result;

    setUpAll(() {
      result = parseChromiumBookmarksJson(_fixture('chromium_bookmarks.json'));
    });

    test('解析出 5 条链接，跳过 1 条不支持的链接', () {
      expect(result.format, BookmarkFormat.chromiumJson);
      expect(result.entries.map((e) => e.title), <String>[
        '示例站点',
        'Flutter 中文文档',
        'Flutter 文档（重复项，仅跟踪参数不同）',
        'GitHub',
        '示例新闻',
      ]);
      expect(result.issues, hasLength(1));
      expect(result.issues.single.message, contains('chrome://settings'));
      expect(
        result.issues.single.location,
        'roots.bookmark_bar.children[1].children[2]',
      );
    });

    test('文件夹计数包含 4 个根与 3 个子目录', () {
      expect(result.folderCount, 7);
    });

    test('时间按 1601 纪元微秒换算成 UTC', () {
      final entry = result.entries.first;
      expect(entry.addedAt, DateTime.utc(2026, 7, 16, 2, 1, 22, 916, 584));
      expect(entry.addedAt!.isUtc, isTrue);
      expect(entry.addedAt!.toIso8601String(), '2026-07-16T02:01:22.916584Z');
    });

    test('嵌套目录的路径与路径 ID', () {
      final flutter = result.entries[1];
      expect(flutter.folderPath, <String>['收藏夹栏', '技术']);
      expect(flutter.folderId, 'bookmark_bar/技术');
      expect(flutter.folderName, '收藏夹栏 / 技术');
      expect(result.entries.first.folderPath, <String>['收藏夹栏']);
      expect(result.entries.first.folderId, 'bookmark_bar');
    });

    test('跟踪参数在解析时被剥离，查询参数被排序', () {
      expect(result.entries[1].url, 'https://docs.flutter.dev/zh');
      expect(result.entries[3].url, 'https://github.com');
      expect(result.entries[4].url, 'https://news.example.org/a?a=1&b=2');
    });

    test('Edge 的 workspaces_v2 容器能被继续下钻', () {
      final news = result.entries.last;
      expect(news.title, '示例新闻');
      expect(news.folderPath, <String>['workspaces_v2', '工作区']);
      expect(news.folderId, 'workspaces_v2/工作区');
    });

    test('同一条目的 nativeId / contentKey / id 互相一致', () {
      final entry = result.entries.first;
      expect(entry.id, 'browser:${entry.nativeId}:bookmark');
      expect(entry.contentKey, 'browser:${entry.nativeId}');
      expect(
        RegExp(r'^browser:[0-9a-f]{16}:bookmark$').hasMatch(entry.id),
        isTrue,
      );
    });
  });

  group('chromiumMicrosToDateTime', () {
    test('真实 Edge 取值换算', () {
      expect(
        chromiumMicrosToDateTime('13428640882916584'),
        DateTime.utc(2026, 7, 16, 2, 1, 22, 916, 584),
      );
      expect(
        chromiumMicrosToDateTime(13428640882916584),
        DateTime.utc(2026, 7, 16, 2, 1, 22, 916, 584),
      );
    });

    test('缺失或 0 返回 null', () {
      expect(chromiumMicrosToDateTime(null), isNull);
      expect(chromiumMicrosToDateTime(''), isNull);
      expect(chromiumMicrosToDateTime('0'), isNull);
      expect(chromiumMicrosToDateTime(0), isNull);
      expect(chromiumMicrosToDateTime('not-a-number'), isNull);
    });

    test('早于 1970 的值按缺失处理', () {
      expect(chromiumMicrosToDateTime('11644473600000000'), isNull);
      expect(chromiumMicrosToDateTime('1'), isNull);
    });
  });

  group('异常输入', () {
    test('非法 JSON 抛 FormatException', () {
      expect(
        () => parseChromiumBookmarksJson('not json'),
        throwsFormatException,
      );
    });

    test('顶层不是对象抛 FormatException', () {
      expect(() => parseChromiumBookmarksJson('[]'), throwsFormatException);
      expect(() => parseChromiumBookmarksJson('"text"'), throwsFormatException);
    });

    test('缺少 roots 抛 FormatException', () {
      expect(() => parseChromiumBookmarksJson('{}'), throwsFormatException);
      expect(
        () => parseChromiumBookmarksJson('{"roots": []}'),
        throwsFormatException,
      );
    });

    test('坏节点只记 issue 不中断', () {
      const String content =
          '{"roots":{"bookmark_bar":{"type":"folder","name":"栏","children":['
          '{"type":"url","name":"坏链接","url":"not a url"},'
          '{"type":"url","name":"好链接","url":"https://ok.example.com/","date_added":"13428640882916584"}]}}}';
      final BookmarkParseResult result = parseChromiumBookmarksJson(content);
      expect(result.entries, hasLength(1));
      expect(result.entries.single.title, '好链接');
      expect(result.issues, hasLength(1));
    });
  });
}
