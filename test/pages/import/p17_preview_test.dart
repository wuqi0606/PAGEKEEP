/// P-17 预览与去重：统计四分支、无效横幅、文件夹勾选、深层折叠、
/// 导入入库与批次号。
library;

import 'package:bookmark_hub/bootstrap/bootstrap.dart';
import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/importers/bookmarks_importer.dart';
import 'package:bookmark_hub/pages/import/import.dart';
import 'package:bookmark_hub/ui/cmp_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' show sqfliteFfiInit;

import 'import_fixtures.dart';

ImportDeps depsFor(
  AppGraph graph, {
  void Function(ImportOutcome outcome)? onResultReady,
  void Function()? onCancel,
}) => ImportDeps(
  graph: graph,
  copy: copy,
  offline: true,
  batchId: 'batch-test',
  onResultReady: onResultReady,
  onCancel: onCancel,
);

void main() {
  setUpAll(sqfliteFfiInit);

  testWidgets('全部新增：统计 3 条、两个文件夹、导入生效并写批次号', (WidgetTester tester) async {
    final AppGraph graph = await openEmptyGraph();
    final BookmarkParseResult parsed = parseSeeds(const <SeedBookmark>[
      SeedBookmark('https://example.com/a', 'A', folder: '技术'),
      SeedBookmark('https://example.com/b', 'B', folder: '技术'),
      SeedBookmark('https://example.com/c', 'C', folder: '灵感'),
    ]);
    ImportOutcome? outcome;
    await pumpImportPage(
      tester,
      P17PreviewPage(
        deps: depsFor(graph, onResultReady: (ImportOutcome o) => outcome = o),
        parsed: parsed,
      ),
    );
    expect(statValues(tester), <String>['3', '0', '0']);
    expect(
      find.text(
        copy.text('filter.folder_row', <String, Object?>{
          'label': '技术',
          'n': 2,
        }),
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        copy.text('filter.folder_row', <String, Object?>{
          'label': '灵感',
          'n': 1,
        }),
      ),
      findsOneWidget,
    );

    await tester.tap(
      find.text(copy.text('btn.import_n', <String, Object?>{'n': 3})),
    );
    await tester.pumpAndSettle();
    expect(outcome, isNotNull);
    expect(outcome!.added, 3);
    final ItemPage page = await graph.items.query(
      const ItemQuery(sourceTypes: <SourceType>[SourceType.bookmark]),
    );
    expect(page.items.length, 3);
    expect(
      page.items.every((Item i) => i.importBatchId == 'batch-test'),
      isTrue,
    );
  });

  testWidgets('部分重复：重复 1 条跳过，按钮条数按新增算', (WidgetTester tester) async {
    final AppGraph graph = await openEmptyGraph();
    await seedExisting(graph, const <SeedBookmark>[
      SeedBookmark('https://example.com/a', 'A', folder: '技术'),
    ]);
    final BookmarkParseResult parsed = parseSeeds(const <SeedBookmark>[
      SeedBookmark('https://example.com/a', 'A', folder: '技术'),
      SeedBookmark('https://example.com/b', 'B', folder: '技术'),
    ]);
    ImportOutcome? outcome;
    await pumpImportPage(
      tester,
      P17PreviewPage(
        deps: depsFor(graph, onResultReady: (ImportOutcome o) => outcome = o),
        parsed: parsed,
      ),
    );
    expect(statValues(tester), <String>['1', '1', '0']);
    await tester.tap(
      find.text(copy.text('btn.import_n', <String, Object?>{'n': 1})),
    );
    await tester.pumpAndSettle();
    expect(outcome!.added, 1);
    expect(outcome!.skipped, 1);
  });

  testWidgets('全部重复：空态提示 + 返回', (WidgetTester tester) async {
    final AppGraph graph = await openEmptyGraph();
    await seedExisting(graph, const <SeedBookmark>[
      SeedBookmark('https://example.com/a', 'A'),
      SeedBookmark('https://example.com/b', 'B'),
    ]);
    final BookmarkParseResult parsed = parseSeeds(const <SeedBookmark>[
      SeedBookmark('https://example.com/a', 'A'),
      SeedBookmark('https://example.com/b', 'B'),
    ]);
    bool cancelled = false;
    await pumpImportPage(
      tester,
      P17PreviewPage(
        deps: depsFor(graph, onCancel: () => cancelled = true),
        parsed: parsed,
      ),
    );
    expect(find.text(copy.text('empty.dupes.title')), findsOneWidget);
    expect(find.text(copy.text('empty.dupes.desc')), findsOneWidget);
    await tester.tap(find.text(copy.text('btn.back')));
    await tester.pumpAndSettle();
    expect(cancelled, isTrue);
  });

  testWidgets('内容有变化：走空态提示，不覆盖已有标题', (WidgetTester tester) async {
    final AppGraph graph = await openEmptyGraph();
    await seedExisting(graph, const <SeedBookmark>[
      SeedBookmark('https://example.com/a', 'A'),
    ]);
    final BookmarkParseResult parsed = parseSeeds(const <SeedBookmark>[
      SeedBookmark('https://example.com/a', 'A'),
    ]);
    final Item existing = (await graph.items.getByContentKey(
      parsed.entries.single.contentKey,
      SourceType.bookmark,
    ))!;
    await graph.items.upsert(existing.copyWith(title: '本地改过的标题'));

    await pumpImportPage(
      tester,
      P17PreviewPage(deps: depsFor(graph), parsed: parsed),
    );
    expect(find.text(copy.text('empty.dupes.title')), findsOneWidget);
    final Item? after = await graph.items.getById(existing.id);
    expect(after!.title, '本地改过的标题');
  });

  testWidgets('无效 URL：横幅提示，继续只导入有效条目', (WidgetTester tester) async {
    final AppGraph graph = await openEmptyGraph();
    final BookmarkParseResult parsed = BookmarkImporter.parse(
      '<!DOCTYPE NETSCAPE-Bookmark-file-1>\n<DL><p>'
      '<DT><A HREF="javascript:alert(1)" ADD_DATE="1700000000">坏链接</A>'
      '<DT><A HREF="https://example.com/a" ADD_DATE="1700000000">A</A>'
      '</DL><p>',
    );
    ImportOutcome? outcome;
    await pumpImportPage(
      tester,
      P17PreviewPage(
        deps: depsFor(graph, onResultReady: (ImportOutcome o) => outcome = o),
        parsed: parsed,
      ),
    );
    expect(statValues(tester), <String>['1', '0', '1']);
    expect(
      find.text(copy.text('fail.bookmark_invalid', <String, Object?>{'n': 1})),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(CmpButton, copy.text('btn.import_continue')),
      findsOneWidget,
    );

    await tester.tap(find.text(copy.text('btn.import_continue')));
    await tester.pumpAndSettle();
    expect(outcome!.added, 1);
    expect(outcome!.invalid, 1);
  });

  testWidgets('取消勾选文件夹后只导入勾选的', (WidgetTester tester) async {
    final AppGraph graph = await openEmptyGraph();
    final BookmarkParseResult parsed = parseSeeds(const <SeedBookmark>[
      SeedBookmark('https://example.com/a', 'A', folder: '技术'),
      SeedBookmark('https://example.com/b', 'B', folder: '技术'),
      SeedBookmark('https://example.com/c', 'C', folder: '灵感'),
    ]);
    ImportOutcome? outcome;
    await pumpImportPage(
      tester,
      P17PreviewPage(
        deps: depsFor(graph, onResultReady: (ImportOutcome o) => outcome = o),
        parsed: parsed,
      ),
    );
    // 取消勾选「灵感」文件夹。
    await tester.tap(
      find.text(
        copy.text('filter.folder_row', <String, Object?>{
          'label': '灵感',
          'n': 1,
        }),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text(copy.text('btn.import_n', <String, Object?>{'n': 2})),
      findsOneWidget,
    );
    await tester.tap(
      find.text(copy.text('btn.import_n', <String, Object?>{'n': 2})),
    );
    await tester.pumpAndSettle();
    expect(outcome!.added, 2);
    final ItemPage page = await graph.items.query(
      const ItemQuery(sourceTypes: <SourceType>[SourceType.bookmark]),
    );
    expect(page.items.map((Item i) => i.sourceFolderName).toSet(), <String?>{
      '技术',
    });
  });

  testWidgets('超过 10 层折叠并提示，深层条目不在勾选列表里', (WidgetTester tester) async {
    final AppGraph graph = await openEmptyGraph();
    final BookmarkParseResult parsed = BookmarkImporter.parse(nestedHtml(12));
    expect(parsed.folderCount, greaterThanOrEqualTo(11));
    ImportOutcome? outcome;
    await pumpImportPage(
      tester,
      P17PreviewPage(
        deps: depsFor(graph, onResultReady: (ImportOutcome o) => outcome = o),
        parsed: parsed,
      ),
    );
    expect(find.text(copy.text('guide.folder_deep')), findsOneWidget);
    // 只渲染前 10 层：可见勾选行恰好 10 个。
    expect(find.byType(CmpCheckRow), findsNWidgets(10));
    await tester.tap(
      find.text(copy.text('btn.import_n', <String, Object?>{'n': 1})),
    );
    await tester.pumpAndSettle();
    expect(outcome!.added, 1);
  });
}
