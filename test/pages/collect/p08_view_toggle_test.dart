/// P-08 视图切换与同步横幅测试（S11 + S13）。
///
/// 覆盖：顶部同步状态行改成 CMP-02 info 横幅（与截断横幅成组、不加重试入口）、
/// 工具条卡片/表格切换、表格行高按 DUAL-02（PC 64 / 安卓 72）、行序与排序值
/// 联动、点行开详情、长按进多选，以及新 key 缺字时 copy.has() 兜底不抛错。
/// 全部离线：内存库 + 假写传输；文案一律从 [CollectCopy] 取，不写中文界面字。
library;

import 'dart:convert';
import 'dart:io';

import 'package:bookmark_hub/bootstrap/bootstrap.dart';
import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/pages/collect/collect.dart';
import 'package:bookmark_hub/ui/cmp_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'collect_fixtures.dart';

/// CollectCopy 缺 key 时返回的占位符；页面兜底后不应出现。
const String _missingMark = '⟪';

/// 从仓库文案源 copy/ui-strings.json 读全量文案，模拟三条新 key 落地后的快照。
CollectCopy _liveCopy() {
  final File direct = File('../copy/ui-strings.json');
  final File file = direct.existsSync() ? direct : File('copy/ui-strings.json');
  final Map<String, Object?> root =
      jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
  final List<Object?> strings = root['strings']! as List<Object?>;
  final Map<String, String> texts = <String, String>{};
  for (final Object? entry in strings) {
    if (entry is Map<String, Object?>) {
      final Object? key = entry['key'];
      final Object? text = entry['text'];
      if (key is String && text is String) {
        texts[key] = text;
      }
    }
  }
  return CollectCopy(texts);
}

/// 排序入口文案（与页面一致：两个 key 拼出）。
String _sortLabel(CollectCopy table) =>
    '${table.text('filter.sort')}：${table.text('set.sort.collected')}';

/// 表格第一列的标题（单元格是 Align(Text)，标题由页面传）。
List<String> _tableTitles(WidgetTester tester) {
  final CmpTable table = tester.widget<CmpTable>(find.byType(CmpTable));
  return table.rowWidgets!
      .map((List<Widget> row) => ((row.first as Align).child! as Text).data!)
      .toList(growable: false);
}

/// 点工具条上的「表格」切换并等待重建。
Future<void> _openTable(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.table_rows));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('同步状态：改成 CMP-02 info 横幅，截断横幅与它相邻成组', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem());
    await pumpPage(
      tester,
      P08InboxPage(
        deps: CollectDeps(
          graph: graph,
          truncation: const CollectTruncation(synced: 1, total: 3),
        ),
      ),
    );
    await settle(tester);

    // 同步横幅是 info 调，文案走 status.sync_info（页面不写死文案）。
    final CmpBanner syncBanner = tester.widget<CmpBanner>(
      find.byType(CmpBanner),
    );
    expect(syncBanner.tone, CmpBannerTone.info);
    expect(
      find.descendant(
        of: find.byType(CmpBanner),
        matching: find.text(
          copy.text('status.sync_info', <String, Object?>{
            'time': '',
            'count': 1,
          }),
        ),
      ),
      findsOneWidget,
    );
    // 同步横幅没有重试按钮：同步入口只留下拉刷新一处，不重复触发。
    expect(syncBanner.actionLabel, isNull);
    expect(find.text(copy.text('btn.retry')), findsNothing);

    // 截断横幅紧随其后出现（与同步横幅成组），两条都在。
    expect(
      find.text(
        copy.text('fail.truncated', <String, Object?>{'count': 3, 'n': 1}),
      ),
      findsOneWidget,
    );
    expect(find.byType(CollectPartialBanner), findsOneWidget);
  });

  testWidgets('视图切换：卡片 → 表格 → 卡片，行高与行序随 DUAL-02 与排序值变化', (
    WidgetTester tester,
  ) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(
      buildItem(
        id: 'bilibili:BV1old:favorite',
        contentKey: 'bilibili:BV1old',
        title: '旧内容',
        collectedAt: DateTime.utc(2026, 1, 1),
      ),
    );
    await graph.items.upsert(
      buildItem(
        id: 'bilibili:BV1new:favorite',
        contentKey: 'bilibili:BV1new',
        title: '新内容',
        collectedAt: DateTime.utc(2026, 6, 1),
      ),
    );
    final List<String> opened = <String>[];
    final ItemPage probe = await graph.items.query(const ItemQuery());
    expect(probe.total, 2, reason: 'DB 里应有两行');
    await pumpPage(
      tester,
      P08InboxPage(
        deps: CollectDeps(graph: graph, onOpenDetail: opened.add),
      ),
    );
    await settle(tester);
    expect(find.text('新内容'), findsOneWidget);

    // 切到表格：卡片消失、表格出现，行高按 DUAL-02 安卓 72。
    await _openTable(tester);
    expect(find.byType(CmpItemCard), findsNothing);
    final CmpTable table = tester.widget<CmpTable>(find.byType(CmpTable));
    expect(table.rowHeight, AppDensity.androidRow);
    // 表头：标题 key 缺字时兜底空串；来源/收藏时间复用已有 key。
    expect(
      table.headers[0],
      copy.has('guide.column_title') ? copy.text('guide.column_title') : '',
    );
    expect(table.headers[1], copy.text('guide.field_source'));
    expect(table.headers[2], copy.text('guide.field_time'));
    // 行序与卡片视图同一套排序：默认新→旧。
    expect(_tableTitles(tester), <String>['新内容', '旧内容']);
    // 缺字兜底后页面不出现 ⟪key⟫ 占位。
    expect(find.textContaining(_missingMark), findsNothing);

    // 排序值与表格联动：点排序 chip，表格重排、仍停在表格视图。
    await tester.tap(find.text(_sortLabel(copy)));
    await settle(tester);
    expect(find.byType(CmpTable), findsOneWidget);
    expect(_tableTitles(tester), <String>['旧内容', '新内容']);

    // 点行开详情（与卡片视图一致）。
    await tester.tap(find.text('旧内容'));
    expect(opened, <String>['bilibili:BV1old:favorite']);

    // 切回卡片：行序保持排序值，视图回卡片。
    await tester.tap(find.byIcon(Icons.view_module));
    await tester.pumpAndSettle();
    expect(find.byType(CmpItemCard), findsWidgets);
    expect(find.byType(CmpTable), findsNothing);
  });

  testWidgets('PC 密度：表格行高 64', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem());
    await pumpPage(
      tester,
      CmpDensityScope(
        kind: CmpDensityKind.pc,
        child: P08InboxPage(deps: CollectDeps(graph: graph)),
      ),
    );
    await settle(tester);
    await _openTable(tester);
    expect(
      tester.widget<CmpTable>(find.byType(CmpTable)).rowHeight,
      AppDensity.pcRow,
    );
  });

  testWidgets('表格视图长按进多选：选中行高亮、顶部出现选中数', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem());
    await pumpPage(tester, P08InboxPage(deps: CollectDeps(graph: graph)));
    await settle(tester);
    await _openTable(tester);

    await tester.longPress(find.text('露营装备清单'));
    await tester.pumpAndSettle();
    expect(
      find.text(copy.text('status.selected', <String, Object?>{'n': 1})),
      findsOneWidget,
    );
    expect(
      tester.widget<CmpTable>(find.byType(CmpTable)).selectedRows,
      contains(0),
    );
  });

  testWidgets('新 key 缺字时走 copy.has() 兜底：不抛错、不显示占位符、结构照做', (
    WidgetTester tester,
  ) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem());
    const Set<String> missing = <String>{
      'btn.view_card',
      'btn.view_table',
      'guide.column_title',
    };
    final Map<String, String> sparse = <String, String>{
      for (final String key in copy.keys)
        if (!missing.contains(key)) key: copy.text(key),
    };
    await pumpPage(
      tester,
      P08InboxPage(
        deps: CollectDeps(graph: graph, copy: CollectCopy(sparse)),
      ),
    );
    await settle(tester);
    expect(find.textContaining(_missingMark), findsNothing);

    // 视图切换结构与表格列头照做，只是缺的三条不出文字。
    await _openTable(tester);
    final CmpTable table = tester.widget<CmpTable>(find.byType(CmpTable));
    expect(table.headers[0], '');
    expect(table.headers[1], copy.text('guide.field_source'));
    expect(find.textContaining(_missingMark), findsNothing);
  });

  testWidgets('失败态：横幅给「重试」，点一次触发同步流程（onGoSync 调一次）', (
    WidgetTester tester,
  ) async {
    final AppGraph graph = await openGraph();
    // 关库让首次加载抛异常，页面进「同步/读取失败」态。
    await graph.close();
    int goSyncCalls = 0;
    await pumpPage(
      tester,
      P08InboxPage(
        deps: CollectDeps(graph: graph, onGoSync: () => goSyncCalls++),
      ),
    );
    await tester.pumpAndSettle();

    // 失败态：一条错误横幅，文案 fail.load_retry，带「重试」。
    final CmpBanner banner = tester.widget<CmpBanner>(find.byType(CmpBanner));
    expect(banner.tone, CmpBannerTone.error);
    expect(find.text(copy.text('fail.load_retry')), findsOneWidget);
    expect(find.text(copy.text('btn.retry')), findsOneWidget);
    expect(goSyncCalls, 0);

    await tester.tap(find.text(copy.text('btn.retry')));
    await tester.pumpAndSettle();
    expect(goSyncCalls, 1);
  });

  testWidgets('三条新 key 落地后：切换按钮与表头都出字（页面不写死中文）', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem());
    // 用文案源文件的真实条目（#82 的三条 key 已登记在 copy/ui-strings.json）。
    final CollectCopy live = _liveCopy();
    expect(
      live.has('btn.view_card') && live.has('btn.view_table'),
      isTrue,
      reason: 'btn.view_card / btn.view_table 应已在文案源里',
    );
    await pumpPage(
      tester,
      P08InboxPage(
        deps: CollectDeps(graph: graph, copy: live),
      ),
    );
    await settle(tester);
    expect(find.text(live.text('btn.view_card')), findsOneWidget);
    expect(find.text(live.text('btn.view_table')), findsOneWidget);

    await _openTable(tester);
    expect(tester.widget<CmpTable>(find.byType(CmpTable)).headers, <String>[
      live.text('guide.column_title'),
      live.text('guide.field_source'),
      live.text('guide.field_time'),
    ]);
  });
}
