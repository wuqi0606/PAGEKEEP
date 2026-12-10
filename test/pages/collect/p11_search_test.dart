/// P-11 搜索页测试：历史、防抖搜索、高亮、空结果、范围注记、读取失败、超长、
/// 离线、清空历史。
///
/// 全部离线：内存库 + 内存搜索历史；文案从 [CollectCopy] 取。
library;

import 'package:bookmark_hub/bootstrap/bootstrap.dart';
import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/pages/collect/collect.dart';
import 'package:bookmark_hub/ui/cmp_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'collect_fixtures.dart';

/// 搜索框输入（等防抖 300ms 后再解析结果）。
Future<void> _search(WidgetTester tester, String keyword) async {
  await tester.enterText(
    find.byKey(const ValueKey<String>('search-field')),
    keyword,
  );
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
}

/// 范围注记文案（非离线口径：guide.search_range）。
String _rangeNote(int n, {String? time}) => copy.text(
  'guide.search_range',
  <String, Object?>{'n': n, 'time': time ?? copy.text('status.time_unknown')},
);

void main() {
  testWidgets('初始态：无历史给说明，有历史列出来', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    final InMemorySearchHistory history = InMemorySearchHistory();
    await pumpPage(
      tester,
      P11SearchPage(
        deps: CollectDeps(graph: graph, searchHistory: history),
      ),
    );
    await settle(tester);

    expect(find.text(copy.text('nav.history_title')), findsOneWidget);
    expect(find.text(copy.text('empty.history')), findsOneWidget);
    // 范围注记常驻：还没输入关键词时也在搜索框下方；字段清单与范围并列。
    expect(find.text(copy.text('guide.search_fields')), findsOneWidget);
    expect(find.text(_rangeNote(0)), findsOneWidget);
  });

  testWidgets('输入关键词：防抖后出结果并记入历史', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    final InMemorySearchHistory history = InMemorySearchHistory();
    await graph.items.upsert(buildItem(title: '露营装备清单', summary: '帐篷与炉具'));
    await pumpPage(
      tester,
      P11SearchPage(
        deps: CollectDeps(graph: graph, searchHistory: history),
      ),
    );
    await settle(tester);

    await _search(tester, '露营');
    expect(history.entries, contains('露营'));
    expect(find.text('露营装备清单', findRichText: false), findsOneWidget);

    // 清空搜索回到历史区，刚搜的词在历史里。
    await tester.tap(find.text(copy.text('btn.cancel')));
    await tester.pumpAndSettle();
    expect(find.text('露营'), findsOneWidget);
  });

  testWidgets('无结果：回显关键词的空态 + 常驻范围注记 + 去同步入口', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem());
    int syncs = 0;
    await pumpPage(
      tester,
      P11SearchPage(
        deps: CollectDeps(graph: graph, onGoSync: () => syncs++),
      ),
    );
    await settle(tester);

    await _search(tester, '不存在的词');
    // 有输入关键词时用 empty.search.query（回显 {q}），不是通用标题。
    expect(
      find.text(
        copy.text('empty.search.query', <String, Object?>{'q': '不存在的词'}),
      ),
      findsOneWidget,
    );
    // 无结果态仍能看到搜索范围与上次同步时间（#58 M8），字段清单并列常驻。
    expect(find.text(copy.text('guide.search_fields')), findsOneWidget);
    expect(find.text(_rangeNote(1)), findsOneWidget);

    await tester.tap(find.text(copy.text('btn.go_sync')));
    expect(syncs, 1);
  });

  testWidgets('读取失败：横幅用 fail.load_retry，不清空输入', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(() async {
      // 测试里主动关过一次库，收尾再关一次，忽略重复关闭的异常。
      try {
        await graph.close();
      } on Object {
        // ignore: avoid_catches_without_on_clauses
      }
    });
    await pumpPage(tester, P11SearchPage(deps: CollectDeps(graph: graph)));
    await settle(tester);

    // 关闭数据库模拟数据层读取异常。
    await graph.close();
    await tester.enterText(
      find.byKey(const ValueKey<String>('search-field')),
      '露营',
    );
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expect(find.text(copy.text('fail.load_retry')), findsOneWidget);
    expect(
      find.text(copy.text('fail.write_retry_hint')),
      findsNothing,
      reason: '读取失败不再复用写操作失败文案',
    );
    final TextField field = tester.widget<TextField>(
      find.byKey(const ValueKey<String>('search-field')),
    );
    expect(field.controller!.text, '露营');
  });

  testWidgets('超长关键词：截到 64 字并提示，不把整段发出去', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await pumpPage(tester, P11SearchPage(deps: CollectDeps(graph: graph)));
    await settle(tester);

    await tester.enterText(
      find.byKey(const ValueKey<String>('search-field')),
      'a' * 70,
    );
    await tester.pump();
    expect(find.text(copy.text('fail.query_too_long')), findsOneWidget);

    final TextField field = tester.widget<TextField>(
      find.byKey(const ValueKey<String>('search-field')),
    );
    expect(field.controller!.text.length, 64);
  });

  testWidgets('离线：横幅说明搜索范围，范围注记用离线口径且常驻', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem(title: '露营装备清单'));
    await pumpPage(
      tester,
      P11SearchPage(deps: CollectDeps(graph: graph, offline: true)),
    );
    await settle(tester);

    expect(find.text(copy.text('offline.search')), findsOneWidget);
    // 字段清单注记与离线范围注记并列常驻（离线时范围口径换 offline.search_range）。
    expect(find.text(copy.text('guide.search_fields')), findsOneWidget);
    final String offlineNote = copy.text(
      'offline.search_range',
      <String, Object?>{'n': 1, 'time': copy.text('status.time_unknown')},
    );
    // 还没搜索时就在（常驻），不是只在结果页脚。
    expect(find.text(offlineNote), findsOneWidget);
    await _search(tester, '露营');
    expect(find.text('露营装备清单'), findsOneWidget);
    expect(find.text(offlineNote), findsOneWidget);
  });

  testWidgets('清空历史：危险确认后清空', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    final InMemorySearchHistory history = InMemorySearchHistory();
    await history.record('露营');
    await history.record('通知栏');
    await pumpPage(
      tester,
      P11SearchPage(
        deps: CollectDeps(graph: graph, searchHistory: history),
      ),
    );
    await settle(tester);

    await tester.tap(find.text(copy.text('btn.clear_history')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);

    // 弹窗标题与确认按钮都叫「清空」：限定到弹窗里的操作按钮。
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(
          CmpButton,
          copy.text('btn.clear_history'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(history.entries, isEmpty);
    expect(find.text(copy.text('empty.history')), findsOneWidget);
  });

  testWidgets('点结果行：回调条目 id', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    final Item item = buildItem(title: '露营装备清单');
    await graph.items.upsert(item);
    String? opened;
    await pumpPage(
      tester,
      P11SearchPage(
        deps: CollectDeps(
          graph: graph,
          onOpenDetail: (String id) => opened = id,
        ),
      ),
    );
    await settle(tester);

    await _search(tester, '露营');
    await tester.tap(find.text('露营装备清单'));
    await tester.pumpAndSettle();
    expect(opened, item.id);
  });

  testWidgets('Esc 清空搜索框并提示', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem(title: '露营装备清单'));
    await pumpPage(tester, P11SearchPage(deps: CollectDeps(graph: graph)));
    await settle(tester);

    await _search(tester, '露营');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text(copy.text('toast.cleared_search')), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    // 历史里还留着这次搜索词；Esc 只清搜索框，不清历史。
    expect(find.text('露营'), findsWidgets);
  });

  testWidgets('结果行是 CMP-15 行：PC 行高 64，标题单行省略', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem(title: '露营装备清单', summary: '帐篷与炉具'));
    await _pumpDensity(
      tester,
      P11SearchPage(deps: CollectDeps(graph: graph)),
      CmpDensityKind.pc,
    );
    await settle(tester);

    await _search(tester, '露营');
    expect(find.byType(CmpRow), findsOneWidget);
    // 行高取 CmpRow 内部 SizedBox（外层 CmpFocusable 还有焦点环留白）。
    final SizedBox box = tester.widget<SizedBox>(
      find
          .descendant(of: find.byType(CmpRow), matching: find.byType(SizedBox))
          .first,
    );
    expect(box.height, AppDensity.pcRow);
    // 标题走高亮文本的 titleWidget 槽位，仍是单行省略。
    final CollectHighlightedText title = tester.widget<CollectHighlightedText>(
      find.byType(CollectHighlightedText).first,
    );
    expect(title.maxLines, 1);
    expect(find.text('露营装备清单'), findsOneWidget);
  });

  testWidgets('结果行是 CMP-15 行：安卓行高 72', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem(title: '露营装备清单'));
    await _pumpDensity(
      tester,
      P11SearchPage(deps: CollectDeps(graph: graph)),
      CmpDensityKind.android,
    );
    await settle(tester);

    await _search(tester, '露营');
    expect(find.byType(CmpRow), findsOneWidget);
    final SizedBox box = tester.widget<SizedBox>(
      find
          .descendant(of: find.byType(CmpRow), matching: find.byType(SizedBox))
          .first,
    );
    expect(box.height, AppDensity.androidRow);
  });
}

/// 指定密度泵页面（CMP-15 行高按 DUAL-02 随密度 64/72）。
Future<void> _pumpDensity(
  WidgetTester tester,
  Widget page,
  CmpDensityKind kind,
) async {
  tester.view.physicalSize = const Size(1200, 900);
  tester.view.devicePixelRatio = 1.0;
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCmpLightTheme(),
      home: Scaffold(
        body: CmpDensityScope(kind: kind, child: page),
      ),
    ),
  );
}
