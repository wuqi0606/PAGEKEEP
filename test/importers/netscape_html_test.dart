import 'dart:io';

import 'package:bookmark_hub/importers/bookmark_import_result.dart';
import 'package:bookmark_hub/importers/netscape_html.dart';
import 'package:flutter_test/flutter_test.dart';

String _fixture(String name) =>
    File('test/importers/fixtures/$name').readAsStringSync();

void main() {
  group('Netscape 书签 HTML', () {
    late BookmarkParseResult result;

    setUpAll(() {
      result = parseNetscapeBookmarksHtml(_fixture('netscape_bookmarks.html'));
    });

    test('解析出 4 条链接，跳过 2 条异常条目', () {
      expect(result.format, BookmarkFormat.netscapeHtml);
      expect(result.entries.map((e) => e.title), <String>[
        '示例站点',
        'Flutter & Dart 文档',
        '搜索结果',
        'GitHub',
      ]);
      expect(result.issues, hasLength(2));
      expect(result.issues[0].message, contains('javascript:void(0)'));
      expect(result.issues[1].message, contains('缺少 HREF'));
    });

    test('文件夹计数为 2（书签栏、技术）', () {
      expect(result.folderCount, 2);
    });

    test('ADD_DATE 按秒换算成 UTC', () {
      expect(result.entries.first.addedAt, DateTime.utc(2026, 7, 16, 2, 1, 22));
      expect(
        result.entries.first.addedAt!.toIso8601String(),
        '2026-07-16T02:01:22.000Z',
      );
    });

    test('嵌套目录路径与路径 ID', () {
      expect(result.entries[0].folderPath, <String>['书签栏']);
      expect(result.entries[0].folderId, 'netscape/书签栏');
      expect(result.entries[1].folderPath, <String>['书签栏', '技术']);
      expect(result.entries[1].folderId, 'netscape/书签栏/技术');
      expect(result.entries[1].folderName, '书签栏 / 技术');
    });

    test('根层级条目路径为空', () {
      final github = result.entries.last;
      expect(github.folderPath, isEmpty);
      expect(github.folderId, 'netscape');
      expect(github.folderName, isNull);
    });

    test('HTML 实体在标题与 HREF 里都被解码', () {
      expect(result.entries[1].title, 'Flutter & Dart 文档');
      // HREF 里的 &amp; 解码后参与参数排序。
      expect(result.entries[2].url, 'https://example.org/search?a=1&b=2');
    });

    test('单引号属性同样能解析', () {
      expect(result.entries[2].url, 'https://example.org/search?a=1&b=2');
      expect(result.entries[2].addedAt, DateTime.utc(2026, 7, 16, 2, 1, 24));
    });

    test('跟踪参数在解析时被剥离', () {
      expect(result.entries[1].url, 'https://docs.flutter.dev/zh');
    });
  });

  group('addDateToDateTime', () {
    test('秒级时间戳换算成 UTC', () {
      expect(
        addDateToDateTime('1784167282'),
        DateTime.utc(2026, 7, 16, 2, 1, 22),
      );
    });

    test('缺失或 0 返回 null', () {
      expect(addDateToDateTime(null), isNull);
      expect(addDateToDateTime(''), isNull);
      expect(addDateToDateTime('0'), isNull);
      expect(addDateToDateTime('-1'), isNull);
      expect(addDateToDateTime('abc'), isNull);
    });
  });

  group('decodeHtmlEntities', () {
    test('常见命名实体', () {
      expect(
        decodeHtmlEntities('A &amp; B &lt; C &gt; D &quot;E&quot; &#39;F&#39;'),
        'A & B < C > D "E" \'F\'',
      );
      expect(decodeHtmlEntities('a&nbsp;b'), 'a b');
    });

    test('十进制与十六进制数字实体', () {
      expect(decodeHtmlEntities('&#20013;'), '中');
      expect(decodeHtmlEntities('&#x4e2d;'), '中');
      expect(decodeHtmlEntities('&#X4E2D;'), '中');
    });

    test('未知实体原样保留，无实体时不改内容', () {
      expect(decodeHtmlEntities('&unknown;'), '&unknown;');
      expect(decodeHtmlEntities('普通文本'), '普通文本');
    });
  });

  group('异常输入', () {
    test('不是书签 HTML 时抛 FormatException', () {
      expect(
        () => parseNetscapeBookmarksHtml('<html><body>hello</body></html>'),
        throwsFormatException,
      );
      expect(() => parseNetscapeBookmarksHtml(''), throwsFormatException);
    });

    test('没有 DOCTYPE 但结构完整仍可解析', () {
      const String content =
          '<DL><p><DT><A HREF="https://a.example.com/" ADD_DATE="1700000000">A</A></DL><p>';
      final BookmarkParseResult result = parseNetscapeBookmarksHtml(content);
      expect(result.entries, hasLength(1));
      expect(result.entries.single.url, 'https://a.example.com');
    });
  });
}
