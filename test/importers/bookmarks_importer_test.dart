import 'dart:io' as io;

import 'package:bookmark_hub/core/models/item.dart';
import 'package:bookmark_hub/importers/bookmarks_importer.dart';
import 'package:flutter_test/flutter_test.dart';

String _fixture(String name) =>
    io.File('test/importers/fixtures/$name').readAsStringSync();

void main() {
  group('detectFormat', () {
    test('JSON 与 HTML 自动识别', () {
      expect(
        BookmarkImporter.detectFormat(_fixture('chromium_bookmarks.json')),
        BookmarkFormat.chromiumJson,
      );
      expect(
        BookmarkImporter.detectFormat(_fixture('netscape_bookmarks.html')),
        BookmarkFormat.netscapeHtml,
      );
    });

    test('无法识别时抛 FormatException', () {
      expect(
        () => BookmarkImporter.detectFormat('hello world'),
        throwsFormatException,
      );
      expect(() => BookmarkImporter.detectFormat(''), throwsFormatException);
    });
  });

  group('parse 去重', () {
    test('Chromium JSON 里仅跟踪参数不同的两条合并为一条', () {
      final BookmarkParseResult result = BookmarkImporter.parse(
        _fixture('chromium_bookmarks.json'),
      );
      expect(result.entries, hasLength(4));
      expect(result.duplicateCount, 1);
      expect(
        result.entries.map((e) => e.url),
        contains('https://docs.flutter.dev/zh'),
      );
      // 保留文件里先出现的那条。
      expect(
        result.entries
            .firstWhere((e) => e.url == 'https://docs.flutter.dev/zh')
            .title,
        'Flutter 中文文档',
      );
    });

    test('Netscape HTML 没有重复项', () {
      final BookmarkParseResult result = BookmarkImporter.parse(
        _fixture('netscape_bookmarks.html'),
      );
      expect(result.entries, hasLength(4));
      expect(result.duplicateCount, 0);
    });
  });

  group('跨格式一致性', () {
    test('同一个页面在两种格式下得到相同的 contentKey', () {
      final BookmarkParseResult json = BookmarkImporter.parse(
        _fixture('chromium_bookmarks.json'),
      );
      final BookmarkParseResult html = BookmarkImporter.parse(
        _fixture('netscape_bookmarks.html'),
      );

      String keyOf(BookmarkParseResult r, String url) =>
          r.entries.firstWhere((e) => e.url == url).contentKey;

      expect(
        keyOf(json, 'https://example.com'),
        keyOf(html, 'https://example.com'),
      );
      expect(
        keyOf(json, 'https://docs.flutter.dev/zh'),
        keyOf(html, 'https://docs.flutter.dev/zh'),
      );
      expect(
        keyOf(json, 'https://github.com'),
        keyOf(html, 'https://github.com'),
      );
    });

    test('同一个页面在两种格式下得到相同的 nativeId 与 id', () {
      final BookmarkParseResult json = BookmarkImporter.parse(
        _fixture('chromium_bookmarks.json'),
      );
      final BookmarkParseResult html = BookmarkImporter.parse(
        _fixture('netscape_bookmarks.html'),
      );
      final String jsonId = json.entries
          .firstWhere((e) => e.url == 'https://example.com')
          .id;
      final String htmlId = html.entries
          .firstWhere((e) => e.url == 'https://example.com')
          .id;
      expect(jsonId, htmlId);
      expect(
        RegExp(r'^browser:[0-9a-f]{16}:bookmark$').hasMatch(jsonId),
        isTrue,
      );
    });
  });

  group('toItem 字段对齐 docs/item.schema.json', () {
    test('书签子集字段齐全', () {
      final BookmarkParseResult result = BookmarkImporter.parse(
        _fixture('chromium_bookmarks.json'),
      );
      final BookmarkEntry entry = result.entries.first;
      final DateTime importedAt = DateTime.utc(2026, 12, 7, 5, 0, 0);
      final Item item = entry.toItem(
        importBatchId: 'batch-test-1',
        importedAt: importedAt,
      );

      expect(item.id, 'browser:${entry.nativeId}:bookmark');
      expect(item.contentKey, 'browser:${entry.nativeId}');
      expect(item.sourceType, SourceType.bookmark);
      expect(item.platform, Platform.browser);
      expect(item.nativeId, entry.nativeId);
      expect(item.title, '示例站点');
      expect(item.url, 'https://example.com');
      expect(item.jumpUrl, item.url);
      expect(item.collectedAt, DateTime.utc(2026, 7, 16, 2, 1, 22, 916, 584));
      expect(item.timeConfidence, TimeConfidence.exact);
      expect(item.sourceFolderId, 'bookmark_bar');
      expect(item.sourceFolderName, '收藏夹栏');
      expect(item.status, ItemStatus.available);
      expect(item.favoriteState, StateValue.unknown);
      expect(item.likeState, StateValue.unknown);
      expect(item.importedAt, importedAt);
      expect(item.lastSeenAt, importedAt);
      expect(item.importBatchId, 'batch-test-1');
      expect(item.summary, isNull);
      expect(item.tags, isEmpty);
    });

    test('没有添加时间的条目 timeConfidence 为 unknown', () {
      const String content =
          '{"roots":{"bookmark_bar":{"type":"folder","name":"栏","children":['
          '{"type":"url","name":"无时间","url":"https://notime.example.com/","date_added":"0"}]}}}';
      final BookmarkParseResult result = BookmarkImporter.parse(content);
      final Item item = result.entries.single.toItem(
        importBatchId: 'b2',
        importedAt: DateTime.utc(2026, 12, 7),
      );
      expect(item.collectedAt, isNull);
      expect(item.timeConfidence, TimeConfidence.unknown);
    });

    test('标题为空时用主机名兜底', () {
      const String content =
          '{"roots":{"bookmark_bar":{"type":"folder","name":"栏","children":['
          '{"type":"url","name":"   ","url":"https://fallback.example.com/x","date_added":"13428640882916584"}]}}}';
      final BookmarkParseResult result = BookmarkImporter.parse(content);
      expect(result.entries.single.title, 'fallback.example.com');
    });
  });

  group('本机真实书签文件（有则跑，没有则跳过）', () {
    final String? localAppData = io.Platform.environment['LOCALAPPDATA'];
    final String edgePath = localAppData == null
        ? ''
        : '$localAppData\\Microsoft\\Edge\\User Data\\Default\\Bookmarks';
    final bool hasEdge = edgePath.isNotEmpty && io.File(edgePath).existsSync();

    test('Edge Bookmarks 能整体解析，且去重账目自洽', () {
      final String raw = io.File(edgePath).readAsStringSync();

      // 直接解析（不去重）：这台机器的 Edge 文件里有 2553 条 URL 节点、169 个文件夹。
      final BookmarkParseResult rawResult = BookmarkImporter.parseChromiumJson(
        raw,
      );
      expect(rawResult.entries.length, greaterThanOrEqualTo(2500));
      expect(rawResult.folderCount, greaterThanOrEqualTo(160));
      expect(rawResult.issues, isEmpty);
      expect(rawResult.entries.every((e) => e.url.startsWith('http')), isTrue);
      expect(rawResult.entries.first.title, isNotEmpty);
      expect(rawResult.entries.first.addedAt, isNotNull);
      expect(rawResult.entries.first.addedAt!.year, greaterThanOrEqualTo(2000));

      // 走统一入口（去重）：同一页面只留一条，去重数 + 保留数 = 解析数。
      final BookmarkParseResult deduped = BookmarkImporter.parse(raw);
      expect(
        deduped.entries.length + deduped.duplicateCount,
        rawResult.entries.length,
        reason: '去重账目必须自洽',
      );
      expect(
        deduped.entries.every(
          (e) => RegExp(r'^browser:[0-9a-f]{16}:bookmark$').hasMatch(e.id),
        ),
        isTrue,
      );
      final Set<String> keys = deduped.entries.map((e) => e.contentKey).toSet();
      expect(
        keys.length,
        deduped.entries.length,
        reason: '去重后 contentKey 不应重复',
      );
    }, skip: hasEdge ? false : '本机没有 Edge Bookmarks 文件');
  });
}
