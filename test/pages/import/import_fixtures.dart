/// 导入域测试夹具：内存库、假书签来源、样例 HTML、页面宿主。
///
/// 全部离线：数据库用内存库，书签来源是内存里的假实现（不读真实浏览器
/// 目录、不弹系统文件框），页面文案一律从 [ImportCopy] 取。
library;

import 'package:bookmark_hub/bootstrap/bootstrap.dart';
import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/importers/bookmarks_importer.dart';
import 'package:bookmark_hub/pages/import/import.dart';
import 'package:bookmark_hub/ui/cmp_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../collect/collect_fixtures.dart' show openGraph, pumpPage;

/// 本域文案表（与页面同一份快照）。
const ImportCopy copy = ImportCopy.standard();

/// 打开内存库（复用收藏箱夹具的装配，不需要 B站写能力）。
///
/// 每次调用都登记关闭：sqflite 的 `:memory:` 在同一测试进程里复用同一个
/// 连接，不关库会让下一条测试看到上一条的数据。返回前关闭由 addTearDown
/// 在测试结束时执行。
Future<AppGraph> openEmptyGraph() async {
  final AppGraph graph = await openGraph();
  addTearDown(graph.close);
  return graph;
}

/// 一条样例书签（URL + 标题 + 文件夹，单层）。
class SeedBookmark {
  /// 创建样例书签。
  const SeedBookmark(this.url, this.title, {this.folder});

  /// 原始 URL。
  final String url;

  /// 标题。
  final String title;

  /// 文件夹名（null = 根）。
  final String? folder;
}

/// 按样例生成 Netscape 书签 HTML。
String netscapeHtml(List<SeedBookmark> seeds) {
  final Map<String, List<SeedBookmark>> byFolder =
      <String, List<SeedBookmark>>{};
  final List<String> order = <String>[];
  for (final SeedBookmark seed in seeds) {
    final String folder = seed.folder ?? '';
    if (!byFolder.containsKey(folder)) {
      byFolder[folder] = <SeedBookmark>[];
      order.add(folder);
    }
    byFolder[folder]!.add(seed);
  }
  final StringBuffer buffer = StringBuffer(
    '<!DOCTYPE NETSCAPE-Bookmark-file-1>\n',
  );
  buffer.writeln(
    '<META HTTP-EQUIV="Content-Type" CONTENT="text/html; charset=UTF-8">',
  );
  buffer.writeln('<TITLE>Bookmarks</TITLE>');
  buffer.writeln('<DL><p>');
  for (final String folder in order) {
    if (folder.isNotEmpty) {
      buffer.writeln('<DT><H3 ADD_DATE="1700000000">$folder</H3>');
      buffer.writeln('<DL><p>');
    }
    for (final SeedBookmark seed in byFolder[folder]!) {
      buffer.writeln(
        '<DT><A HREF="${seed.url}" ADD_DATE="1700000000">${seed.title}</A>',
      );
    }
    if (folder.isNotEmpty) {
      buffer.writeln('</DL><p>');
    }
  }
  buffer.writeln('</DL><p>');
  return buffer.toString();
}

/// 生成嵌套 [depth] 层的文件夹 HTML（最深层放一条书签）。
String nestedHtml(int depth) {
  final StringBuffer buffer = StringBuffer(
    '<!DOCTYPE NETSCAPE-Bookmark-file-1>\n',
  );
  buffer.writeln('<TITLE>Bookmarks</TITLE>');
  buffer.writeln('<DL><p>');
  for (int i = 0; i < depth; i++) {
    buffer.writeln('<DT><H3 ADD_DATE="1700000000">层级 ${i + 1}</H3>');
    buffer.writeln('<DL><p>');
  }
  buffer.writeln(
    '<DT><A HREF="https://example.com/deep" ADD_DATE="1700000000">深层书签</A>',
  );
  for (int i = 0; i < depth; i++) {
    buffer.writeln('</DL><p>');
  }
  buffer.writeln('</DL><p>');
  return buffer.toString();
}

/// 解析样例 HTML。
BookmarkParseResult parseSeeds(List<SeedBookmark> seeds) =>
    BookmarkImporter.parse(netscapeHtml(seeds));

/// 把样例书签先写进数据库（模拟「已导入过」）。
Future<void> seedExisting(AppGraph graph, List<SeedBookmark> seeds) async {
  final BookmarkParseResult parsed = parseSeeds(seeds);
  final DateTime now = DateTime.utc(2026, 12, 1);
  for (final BookmarkEntry entry in parsed.entries) {
    await graph.items.upsert(
      entry.toItem(importBatchId: 'seed-1', importedAt: now),
    );
  }
}

/// 读一条条目的入库批次号（测试断言批次写入用）。
Future<String?> batchOf(AppGraph graph, String id) async {
  final Item? item = await graph.items.getById(id);
  return item?.importBatchId;
}

/// 假书签来源：检测结果、选文件结果、按路径读内容都由测试指定。
class FakeImportSource implements ImportSource {
  /// 创建假来源。[files] 为路径 → 内容。
  FakeImportSource({
    this.detected = const <BookmarkSourceCandidate>[],
    this.pickPayload,
    Map<String, String>? files,
    this.detectThrows = false,
  }) : files = files ?? <String, String>{};

  /// detect() 的返回。
  List<BookmarkSourceCandidate> detected;

  /// pickFile() 的返回。
  BookmarkFilePayload? pickPayload;

  /// readPath 的路径 → 内容。
  final Map<String, String> files;

  /// detect() 是否抛异常。
  bool detectThrows;

  /// detect 调用次数。
  int detectCalls = 0;

  /// pickFile 调用次数。
  int pickCalls = 0;

  /// readPath 收到的路径。
  final List<String> readPaths = <String>[];

  @override
  Future<List<BookmarkSourceCandidate>> detect() async {
    detectCalls++;
    if (detectThrows) {
      throw StateError('检测失败（测试注入）');
    }
    return detected;
  }

  @override
  Future<BookmarkFilePayload?> pickFile() async {
    pickCalls++;
    return pickPayload;
  }

  @override
  Future<BookmarkFilePayload> readPath(String path) async {
    readPaths.add(path);
    final String content = files[path] ?? '';
    return BookmarkFilePayload(
      path: path,
      content: content,
      format: BookmarkImporter.detectFormat(content),
    );
  }
}

/// 造一个检测候选（默认一个 Chrome，2 个文件、6 个文件夹）。
BookmarkSourceCandidate browserCandidate({
  BookmarkBrowser browser = BookmarkBrowser.chrome,
  int files = 1,
  int folders = 3,
}) => BookmarkSourceCandidate(
  browser: browser,
  files: <String>['/fake/Bookmarks'],
  entryCount: 3,
  folderCount: folders,
);

/// 把页面放进宿主（复用收藏箱的 pumpPage：同一文件里只放大一次视口），
/// 并等首次加载完成。
Future<void> pumpImportPage(WidgetTester tester, Widget page) async {
  await pumpPage(tester, page);
  await tester.pumpAndSettle();
}

/// 读页面上统计块的值（顺序：新增、重复、无效）。
List<String> statValues(WidgetTester tester) {
  return <String>[
    for (final CmpStatBlock block in tester.widgetList<CmpStatBlock>(
      find.byType(CmpStatBlock),
    ))
      block.valueText,
  ];
}
