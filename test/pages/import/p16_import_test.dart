/// P-16 选择来源：空态、本机浏览器检测卡、解析成功/失败、重新选择、
/// 拖拽高亮与拖拽投递（全部离线，假来源）。
library;

import 'package:bookmark_hub/bootstrap/bootstrap.dart';
import 'package:bookmark_hub/importers/bookmarks_importer.dart';
import 'package:bookmark_hub/pages/import/import.dart';
import 'package:bookmark_hub/ui/cmp_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' show sqfliteFfiInit;

import 'import_fixtures.dart';

ImportDeps depsFor(
  AppGraph graph,
  FakeImportSource source, {
  void Function(BookmarkParseResult result)? onPreviewReady,
}) => ImportDeps(
  graph: graph,
  copy: copy,
  source: source,
  offline: true,
  onPreviewReady: onPreviewReady,
);

CmpButton parseButton(WidgetTester tester) => tester.widget<CmpButton>(
  find.widgetWithText(CmpButton, copy.text('btn.parse_bookmarks')),
);

void main() {
  setUpAll(sqfliteFfiInit);

  testWidgets('没有检测到浏览器书签：空态 + 手动选择文件', (WidgetTester tester) async {
    final AppGraph graph = await openEmptyGraph();
    final FakeImportSource source = FakeImportSource();
    await pumpImportPage(tester, P16ImportPage(deps: depsFor(graph, source)));
    expect(find.text(copy.text('empty.bookmarks.title')), findsOneWidget);
    expect(find.text(copy.text('empty.bookmarks.desc')), findsOneWidget);

    await tester.tap(
      find.widgetWithText(CmpButton, copy.text('guide.bookmark_source_file')),
    );
    await tester.pumpAndSettle();
    expect(source.pickCalls, 1);
  });

  testWidgets('检测到 Chrome/Edge：选卡后可解析，成功后交回宿主', (WidgetTester tester) async {
    final AppGraph graph = await openEmptyGraph();
    final BookmarkParseResult parsed = parseSeeds(const <SeedBookmark>[
      SeedBookmark('https://example.com/a', 'A', folder: '技术'),
    ]);
    final FakeImportSource source = FakeImportSource(
      detected: <BookmarkSourceCandidate>[
        browserCandidate(browser: BookmarkBrowser.chrome, folders: 3),
        browserCandidate(browser: BookmarkBrowser.edge, folders: 2),
      ],
      files: <String, String>{
        '/fake/Bookmarks': netscapeHtml(const <SeedBookmark>[
          SeedBookmark('https://example.com/a', 'A', folder: '技术'),
        ]),
      },
    );
    // 解析结果只用于后续断言（真实来源由 fake 文件内容给出）。
    expect(parsed.entries, isNotEmpty);
    BookmarkParseResult? handed;
    await pumpImportPage(
      tester,
      P16ImportPage(
        deps: depsFor(
          graph,
          source,
          onPreviewReady: (BookmarkParseResult r) => handed = r,
        ),
      ),
    );
    expect(
      find.text(copy.text('guide.bookmark_source_chrome')),
      findsOneWidget,
    );
    expect(find.text(copy.text('guide.bookmark_source_edge')), findsOneWidget);
    expect(
      find.text(
        copy.text('guide.bookmark_detected', <String, Object?>{
          'n': 1,
          'count': 3,
        }),
      ),
      findsOneWidget,
    );

    // 未选来源时解析按钮禁用。
    expect(parseButton(tester).onPressed, isNull);

    await tester.tap(find.text(copy.text('guide.bookmark_source_chrome')));
    await tester.pumpAndSettle();
    expect(parseButton(tester).onPressed, isNotNull);

    await tester.tap(find.text(copy.text('btn.parse_bookmarks')));
    await tester.pumpAndSettle();
    expect(handed, isNotNull);
    expect(handed!.entries.length, 1);
    expect(handed!.entries.single.url, 'https://example.com/a');
    expect(source.readPaths, <String>['/fake/Bookmarks']);
  });

  testWidgets('解析失败：统一格式横幅 + 重新选择回到选源', (WidgetTester tester) async {
    final AppGraph graph = await openEmptyGraph();
    final FakeImportSource source = FakeImportSource(
      detected: <BookmarkSourceCandidate>[browserCandidate()],
      files: <String, String>{'/fake/Bookmarks': '这不是书签文件'},
    );
    await pumpImportPage(tester, P16ImportPage(deps: depsFor(graph, source)));
    await tester.tap(find.text(copy.text('guide.bookmark_source_chrome')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(copy.text('btn.parse_bookmarks')));
    await tester.pumpAndSettle();

    expect(find.text(copy.text('fail.bookmark_format')), findsOneWidget);
    expect(
      find.widgetWithText(CmpButton, copy.text('btn.repick_file')),
      findsOneWidget,
    );

    await tester.tap(find.text(copy.text('btn.repick_file')));
    await tester.pumpAndSettle();
    expect(find.text(copy.text('fail.bookmark_format')), findsNothing);
    expect(
      find.text(copy.text('guide.bookmark_source_chrome')),
      findsOneWidget,
    );
  });

  testWidgets('解析出 0 条：按格式不符处理，不交回宿主', (WidgetTester tester) async {
    final AppGraph graph = await openEmptyGraph();
    final FakeImportSource source = FakeImportSource(
      detected: <BookmarkSourceCandidate>[browserCandidate()],
      files: <String, String>{
        '/fake/Bookmarks':
            '<!DOCTYPE NETSCAPE-Bookmark-file-1>\n<DL><p>'
            '<DT><A HREF="javascript:void(0)" ADD_DATE="1700000000">坏</A>'
            '</DL><p>',
      },
    );
    BookmarkParseResult? handed;
    await pumpImportPage(
      tester,
      P16ImportPage(
        deps: depsFor(
          graph,
          source,
          onPreviewReady: (BookmarkParseResult r) => handed = r,
        ),
      ),
    );
    await tester.tap(find.text(copy.text('guide.bookmark_source_chrome')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(copy.text('btn.parse_bookmarks')));
    await tester.pumpAndSettle();

    expect(handed, isNull);
    expect(find.text(copy.text('fail.bookmark_format')), findsOneWidget);
  });

  testWidgets('系统拖拽悬停时落点高亮', (WidgetTester tester) async {
    final AppGraph graph = await openEmptyGraph();
    final FakeImportSource source = FakeImportSource();
    final ValueNotifier<bool> hover = ValueNotifier<bool>(false);
    await pumpImportPage(
      tester,
      P16ImportPage(deps: depsFor(graph, source), dropHover: hover),
    );
    expect(
      find.byKey(const ValueKey<String>('import-drop-highlight')),
      findsNothing,
    );
    hover.value = true;
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('import-drop-highlight')),
      findsOneWidget,
    );
    hover.value = false;
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('import-drop-highlight')),
      findsNothing,
    );
    hover.dispose();
  });

  testWidgets('拖拽投递路径：读文件并交回宿主', (WidgetTester tester) async {
    final AppGraph graph = await openEmptyGraph();
    final FakeImportSource source = FakeImportSource(
      files: <String, String>{
        '/fake/export.html': netscapeHtml(const <SeedBookmark>[
          SeedBookmark('https://example.com/drop', '拖进来的', folder: '技术'),
        ]),
      },
    );
    BookmarkParseResult? handed;
    await pumpImportPage(
      tester,
      P16ImportPage(
        deps: depsFor(
          graph,
          source,
          onPreviewReady: (BookmarkParseResult r) => handed = r,
        ),
      ),
    );
    final DragTarget<String> target = tester.widget<DragTarget<String>>(
      find.descendant(
        of: find.byType(BookmarkDropZone),
        matching: find.byType(DragTarget<String>),
      ),
    );
    target.onAcceptWithDetails!(
      DragTargetDetails<String>(data: '/fake/export.html', offset: Offset.zero),
    );
    await tester.pumpAndSettle();

    expect(source.readPaths, <String>['/fake/export.html']);
    expect(handed, isNotNull);
    expect(handed!.entries.single.url, 'https://example.com/drop');
  });
}
