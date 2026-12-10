/// P-18 导入结果：成功摘要、全部重复/无新增、部分失败与重试、失败明细展开。
library;

import 'package:bookmark_hub/bootstrap/bootstrap.dart';
import 'package:bookmark_hub/importers/bookmarks_importer.dart';
import 'package:bookmark_hub/pages/import/import.dart';
import 'package:bookmark_hub/ui/cmp_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' show sqfliteFfiInit;

import 'import_fixtures.dart';

ImportOutcome outcomeOf({
  int added = 0,
  int skipped = 0,
  int invalid = 0,
  List<ImportFailure> failures = const <ImportFailure>[],
}) => ImportOutcome(
  batchId: 'batch-1',
  added: added,
  skipped: skipped,
  invalid: invalid,
  failed: failures.length,
  failures: failures,
  total: added + failures.length,
);

ImportFailure failureOf(String url, String message) {
  final BookmarkParseResult parsed = BookmarkImporter.parse(
    '<!DOCTYPE NETSCAPE-Bookmark-file-1>\n<DL><p>'
    '<DT><A HREF="$url" ADD_DATE="1700000000">失败的书签</A>'
    '</DL><p>',
  );
  return ImportFailure(entry: parsed.entries.single, message: message);
}

void main() {
  setUpAll(sqfliteFfiInit);

  testWidgets('成功：新增/跳过/无效数字行 + 查看与再次导入', (WidgetTester tester) async {
    final AppGraph graph = await openEmptyGraph();
    bool viewed = false;
    bool again = false;
    await pumpImportPage(
      tester,
      P18ResultPage(
        deps: ImportDeps(
          graph: graph,
          copy: copy,
          offline: true,
          onViewBookmarks: () => viewed = true,
          onImportAgain: () => again = true,
        ),
        outcome: outcomeOf(added: 2, skipped: 1, invalid: 1),
      ),
    );
    final CmpResultBlock block = tester.widget<CmpResultBlock>(
      find.byType(CmpResultBlock),
    );
    expect(block.tone, CmpResultTone.success);
    expect(block.title, copy.text('status.result_bookmark_done'));
    expect(
      block.lines,
      containsAll(<String>[
        copy.text('status.result_sync_added', <String, Object?>{'n': 2}),
        copy.text('status.result_bookmark_skipped', <String, Object?>{'n': 1}),
        copy.text('status.result_bookmark_invalid', <String, Object?>{'n': 1}),
      ]),
    );

    await tester.tap(find.text(copy.text('btn.view_bookmarks')));
    await tester.pumpAndSettle();
    expect(viewed, isTrue);
    await tester.tap(find.text(copy.text('btn.import_again')));
    await tester.pumpAndSettle();
    expect(again, isTrue);
  });

  testWidgets('全部重复：没有新增、只给查看', (WidgetTester tester) async {
    final AppGraph graph = await openEmptyGraph();
    await pumpImportPage(
      tester,
      P18ResultPage(
        deps: ImportDeps(graph: graph, copy: copy, offline: true),
        outcome: outcomeOf(skipped: 3),
      ),
    );
    final CmpResultBlock block = tester.widget<CmpResultBlock>(
      find.byType(CmpResultBlock),
    );
    expect(block.tone, CmpResultTone.info);
    expect(block.title, copy.text('status.result_bookmark_empty'));
    expect(block.lines, <String>[
      copy.text('status.result_bookmark_skipped', <String, Object?>{'n': 3}),
      copy.text('empty.bookmark_all_exists'),
    ]);
    expect(find.text(copy.text('btn.view_bookmarks_short')), findsOneWidget);
    expect(find.text(copy.text('btn.import_again')), findsNothing);
  });

  testWidgets('部分失败：失败行 + 可展开明细 + 重试回调', (WidgetTester tester) async {
    final AppGraph graph = await openEmptyGraph();
    final ImportFailure failure = failureOf('https://example.com/x', '磁盘写入失败');
    List<ImportFailure>? retried;
    await pumpImportPage(
      tester,
      P18ResultPage(
        deps: ImportDeps(
          graph: graph,
          copy: copy,
          offline: true,
          onRetryFailed: (List<ImportFailure> f) => retried = f,
        ),
        outcome: outcomeOf(added: 2, failures: <ImportFailure>[failure]),
      ),
    );
    final CmpResultBlock block = tester.widget<CmpResultBlock>(
      find.byType(CmpResultBlock),
    );
    expect(block.tone, CmpResultTone.warn);
    expect(block.title, copy.text('status.result_bookmark_partial'));
    expect(
      block.lines,
      contains(
        copy.text('status.result_bookmark_failed', <String, Object?>{
          'n': 1,
          'reason': '磁盘写入失败',
        }),
      ),
    );

    // 明细默认收起，展开后能看到失败条目与原因。
    expect(find.text('失败的书签'), findsNothing);
    await tester.tap(
      find.text(copy.text('fail.details_summary', <String, Object?>{'n': 1})),
    );
    await tester.pumpAndSettle();
    expect(find.text('失败的书签'), findsOneWidget);
    expect(find.text('磁盘写入失败'), findsOneWidget);

    await tester.tap(find.text(copy.text('btn.retry_failed')));
    await tester.pumpAndSettle();
    expect(retried?.single, same(failure));
  });

  testWidgets('全部失败：只有失败行，没有查看入口', (WidgetTester tester) async {
    final AppGraph graph = await openEmptyGraph();
    await pumpImportPage(
      tester,
      P18ResultPage(
        deps: ImportDeps(graph: graph, copy: copy, offline: true),
        outcome: outcomeOf(
          failures: <ImportFailure>[
            failureOf('https://example.com/x', '失败一'),
            failureOf('https://example.com/y', '失败二'),
          ],
        ),
      ),
    );
    final CmpResultBlock block = tester.widget<CmpResultBlock>(
      find.byType(CmpResultBlock),
    );
    expect(block.tone, CmpResultTone.warn);
    expect(block.lines.length, 1);
    expect(find.text(copy.text('btn.view_bookmarks')), findsNothing);
    expect(find.text(copy.text('btn.view_bookmarks_short')), findsNothing);
    expect(find.text(copy.text('btn.retry_failed')), findsOneWidget);
  });
}
