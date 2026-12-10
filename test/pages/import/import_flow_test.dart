/// 导入三页串联：P-16 选来源解析 → P-17 预览导入 → P-18 结果，
/// 用真实 Navigator 路由（不借宿主回调），验证内部跳转可用。
library;

import 'package:bookmark_hub/bootstrap/bootstrap.dart';
import 'package:bookmark_hub/pages/import/import.dart';
import 'package:bookmark_hub/ui/cmp_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' show sqfliteFfiInit;

import 'import_fixtures.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  testWidgets('从选来源一路到结果页', (WidgetTester tester) async {
    final AppGraph graph = await openEmptyGraph();
    final FakeImportSource source = FakeImportSource(
      detected: <BookmarkSourceCandidate>[browserCandidate()],
      files: <String, String>{
        '/fake/Bookmarks': netscapeHtml(const <SeedBookmark>[
          SeedBookmark('https://example.com/a', 'A', folder: '技术'),
          SeedBookmark('https://example.com/b', 'B', folder: '技术'),
        ]),
      },
    );
    bool viewed = false;
    await pumpImportPage(
      tester,
      P16ImportPage(
        deps: ImportDeps(
          graph: graph,
          copy: copy,
          source: source,
          offline: true,
          batchId: 'flow-1',
          onViewBookmarks: () => viewed = true,
        ),
      ),
    );

    await tester.tap(find.text(copy.text('guide.bookmark_source_chrome')));
    await tester.pumpAndSettle();
    final CmpButton parseBtn = tester.widget<CmpButton>(
      find.widgetWithText(CmpButton, copy.text('btn.parse_bookmarks')),
    );
    expect(parseBtn.onPressed, isNotNull);
    await tester.tap(find.text(copy.text('btn.parse_bookmarks')));
    await tester.pumpAndSettle();

    // P-17：统计与导入按钮。
    expect(find.byType(P17PreviewPage), findsOneWidget);
    expect(statValues(tester), <String>['2', '0', '0']);
    await tester.tap(
      find.text(copy.text('btn.import_n', <String, Object?>{'n': 2})),
    );
    await tester.pumpAndSettle();

    // P-18：结果块与「查看导入的书签」。
    expect(find.byType(P18ResultPage), findsOneWidget);
    expect(find.text(copy.text('status.result_bookmark_done')), findsOneWidget);
    await tester.tap(find.text(copy.text('btn.view_bookmarks')));
    await tester.pumpAndSettle();
    expect(viewed, isTrue);
  });
}
