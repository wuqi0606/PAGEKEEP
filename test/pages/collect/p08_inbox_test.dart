/// P-08 收藏箱列表页测试（v0.2）：四态（默认/空/失败/离线）+ 分组合并 +
/// 来源多选 + 排序切换 + 按内容分组开关 + 多选动作 + 写操作口径。
///
/// 全部离线：内存库 + 假 B站写传输；文案从 [CollectCopy] 取，测试不写中文界面文字。
library;

import 'package:bookmark_hub/bootstrap/bootstrap.dart';
import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/pages/collect/collect.dart';
import 'package:bookmark_hub/ui/cmp_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../write/executors/test_fixtures.dart';
import 'collect_fixtures.dart';

/// 排序入口的文案（「排序：收藏时间」，由两个 key 拼出，与页面一致）。
String sortLabel(CollectCopy copy) =>
    '${copy.text('filter.sort')}：${copy.text('set.sort.collected')}';

void main() {
  testWidgets('空库：空态文案 + 接入/导入两个入口都能点', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    int connect = 0;
    int importBookmarks = 0;
    await pumpPage(
      tester,
      P08InboxPage(
        deps: CollectDeps(
          graph: graph,
          onGoConnect: () => connect++,
          onGoImportBookmarks: () => importBookmarks++,
        ),
      ),
    );
    await settle(tester);

    expect(find.text(copy.text('empty.inbox.title')), findsOneWidget);
    expect(find.text(copy.text('empty.inbox.desc')), findsOneWidget);

    await tester.tap(find.text(copy.text('btn.connect')));
    expect(connect, 1);
    await tester.tap(find.text(copy.text('btn.import_bookmarks')));
    expect(importBookmarks, 1);
  });

  testWidgets('默认态：同一内容的多来源合成一张卡片，角标列全来源与平台', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem());
    await graph.items.upsert(buildLikeRow());
    await pumpPage(tester, P08InboxPage(deps: CollectDeps(graph: graph)));
    await settle(tester);

    expect(find.text('露营装备清单'), findsOneWidget);
    expect(find.byType(CmpItemCard), findsOneWidget);
    // 来源角标（收藏 / 点赞）与操作行（收藏 / 点赞 / 分享）都在。
    expect(find.text(copy.text('status.fav')), findsWidgets);
    expect(opButton(copy.text('status.like')), findsWidgets);
    expect(opButton(copy.text('status.share')), findsOneWidget);
    // 顶部概况：上次同步时间未知 + 共 2 行。
    expect(
      find.text(
        copy.text('status.sync_info', <String, Object?>{
          'time': '',
          'count': 2,
        }),
      ),
      findsOneWidget,
    );
    // 卡片元信息行：作者 + 来源夹 + 时间（规格 MetaLine / SourceLine）。
    expect(find.textContaining('测试作者'), findsOneWidget);
    expect(find.textContaining('默认收藏夹'), findsOneWidget);
  });

  testWidgets('筛选：按来源过滤；条件无匹配时给清除筛选入口', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem(title: '收藏的内容'));
    await pumpPage(tester, P08InboxPage(deps: CollectDeps(graph: graph)));
    await settle(tester);

    // 只有收藏行：切到「点赞」应无结果。
    await tester.tap(filterChip(copy.text('nav.chip.like')));
    await settle(tester);
    expect(find.text(copy.text('empty.filter_no_match')), findsOneWidget);
    expect(find.text('收藏的内容'), findsNothing);

    await tester.tap(find.text(copy.text('btn.clear_filters')));
    await settle(tester);
    expect(find.text('收藏的内容'), findsOneWidget);
    expect(find.text(copy.text('empty.filter_no_match')), findsNothing);
  });

  testWidgets('来源多选：收藏 + 点赞可同时选中，内容仍合成一张卡；全部一键清空', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem());
    await graph.items.upsert(buildLikeRow());
    await pumpPage(tester, P08InboxPage(deps: CollectDeps(graph: graph)));
    await settle(tester);

    await tester.tap(filterChip(copy.text('nav.chip.favorite')));
    await settle(tester);
    await tester.tap(filterChip(copy.text('nav.chip.like')));
    await settle(tester);

    expect(
      tester
          .widget<CollectFilterChip>(filterChip(copy.text('nav.chip.favorite')))
          .selected,
      isTrue,
    );
    expect(
      tester
          .widget<CollectFilterChip>(filterChip(copy.text('nav.chip.like')))
          .selected,
      isTrue,
    );
    expect(find.byType(CmpItemCard), findsOneWidget);
    expect(find.text('露营装备清单'), findsOneWidget);

    // 全部：清空多选，两枚 chip 都回到未选中。
    await tester.tap(filterChip(copy.text('nav.chip.all')));
    await settle(tester);
    expect(
      tester
          .widget<CollectFilterChip>(filterChip(copy.text('nav.chip.favorite')))
          .selected,
      isFalse,
    );
    expect(
      tester
          .widget<CollectFilterChip>(filterChip(copy.text('nav.chip.like')))
          .selected,
      isFalse,
    );
  });

  testWidgets('排序：默认新→旧，切换后重排，筛选状态保持', (WidgetTester tester) async {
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
    await pumpPage(tester, P08InboxPage(deps: CollectDeps(graph: graph)));
    await settle(tester);

    List<String> titles() => tester
        .widgetList<CmpItemCard>(find.byType(CmpItemCard))
        .map((CmpItemCard card) => card.title)
        .toList();

    // 默认：收藏时间新→旧。
    expect(titles(), <String>['新内容', '旧内容']);

    // 先筛来源，再切排序：重排后筛选仍生效（状态保持）。
    await tester.tap(filterChip(copy.text('nav.chip.favorite')));
    await settle(tester);
    await tester.tap(filterChip(sortLabel(copy)));
    await settle(tester);

    expect(titles(), <String>['旧内容', '新内容']);
    expect(
      tester
          .widget<CollectFilterChip>(filterChip(copy.text('nav.chip.favorite')))
          .selected,
      isTrue,
    );
  });

  testWidgets('按内容分组开关：默认分组一张卡，切「平铺」每个来源行各一张', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem());
    await graph.items.upsert(buildLikeRow());
    await pumpPage(tester, P08InboxPage(deps: CollectDeps(graph: graph)));
    await settle(tester);

    expect(find.byType(CmpItemCard), findsOneWidget);

    await tester.tap(find.text(copy.text('group.flat')));
    await settle(tester);
    expect(find.byType(CmpItemCard), findsNWidgets(2));

    await tester.tap(find.text(copy.text('group.grouped')));
    await settle(tester);
    expect(find.byType(CmpItemCard), findsOneWidget);
  });

  testWidgets('徽标最多两个 + N：三种来源只显示两个来源角标再折叠', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem());
    await graph.items.upsert(buildLikeRow());
    await graph.items.upsert(
      buildItem(
        id: 'bilibili:BV1test:bookmark',
        sourceType: SourceType.bookmark,
        platform: Platform.browser,
      ),
    );
    await pumpPage(tester, P08InboxPage(deps: CollectDeps(graph: graph)));
    await settle(tester);

    expect(find.byType(CmpItemCard), findsOneWidget);
    expect(find.text('+1'), findsOneWidget);
  });

  testWidgets('搜索入口：点「搜索」回调宿主打开 P-11', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem());
    int searched = 0;
    await pumpPage(
      tester,
      P08InboxPage(
        deps: CollectDeps(graph: graph, onOpenSearch: () => searched++),
      ),
    );
    await settle(tester);

    await tester.tap(find.widgetWithText(CmpButton, copy.text('nav.search')));
    expect(searched, 1);
  });

  testWidgets('无写能力的平台：只留分享入口（D9 按平台能力开关）', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildZhihuItem());
    await pumpPage(tester, P08InboxPage(deps: CollectDeps(graph: graph)));
    await settle(tester);

    expect(find.text('测试回答'), findsOneWidget);
    expect(opButton(copy.text('status.share')), findsOneWidget);
    expect(opButton(copy.text('status.fav')), findsNothing);
    expect(opButton(copy.text('status.like')), findsNothing);
  });

  testWidgets('写成功：点赞后 toast 与本地状态都更新', (WidgetTester tester) async {
    final AppGraph graph = await openGraph(
      transport: FakeBiliWriteTransport(
        postResponses: <String>[biliBody(0)],
        getScript: <String>[biliBody(0, data: 1)],
      ),
    );
    addTearDown(graph.close);
    final Item like = buildLikeRow();
    await graph.items.upsert(like);
    await pumpPage(tester, P08InboxPage(deps: CollectDeps(graph: graph)));
    await settle(tester);

    await tester.tap(opButton(copy.text('status.like')));
    await expectToast(tester, copy.text('toast.like_on'));

    final Item after = (await graph.items.getById(like.id))!;
    expect(after.likeState, StateValue.on);
    final WriteJob? job = await graph.jobs.latestForItem(like.id);
    expect(job!.status, WriteJobStatus.succeeded);
  });

  testWidgets('写失败：滚回原状态、页内横幅提示，不用全屏弹窗', (WidgetTester tester) async {
    final AppGraph graph = await openGraph(
      transport: FakeBiliWriteTransport(
        postResponses: <String>[biliBody(-1, message: '平台拒绝')],
      ),
    );
    addTearDown(graph.close);
    final Item like = buildLikeRow();
    await graph.items.upsert(like);
    await pumpPage(tester, P08InboxPage(deps: CollectDeps(graph: graph)));
    await settle(tester);

    await tester.tap(opButton(copy.text('status.like')));
    await expectToast(tester, copy.text('fail.write_retry_hint'));

    expect(
      find.text(
        copy.text('fail.write_rollback', <String, Object?>{
          'action': copy.text('status.like'),
        }),
      ),
      findsOneWidget,
    );
    expect(find.byType(AlertDialog), findsNothing);
    expect((await graph.items.getById(like.id))!.likeState, StateValue.off);
  });

  testWidgets('结果未知：不当作成功，出待确认角标与重新检查，状态已回滚', (WidgetTester tester) async {
    final AppGraph graph = await openGraph(
      transport: FakeBiliWriteTransport(throwPost: true),
    );
    addTearDown(graph.close);
    final Item like = buildLikeRow();
    await graph.items.upsert(like);
    await pumpPage(tester, P08InboxPage(deps: CollectDeps(graph: graph)));
    await settle(tester);

    await tester.tap(opButton(copy.text('status.like')));
    await expectToast(tester, copy.text('toast.unknown'));

    // 顶部「结果未知」横幅 + 卡片待确认角标 + 重新检查入口。
    expect(
      find.text(copy.text('fail.unknown_list', <String, Object?>{'n': 1})),
      findsOneWidget,
    );
    expect(find.text(copy.text('status.pending')), findsWidgets);
    expect(find.text(copy.text('fail.recheck')), findsOneWidget);
    expectNoToast(copy.text('toast.like_on'));

    final WriteJob? job = await graph.jobs.latestForItem(like.id);
    expect(job!.status, WriteJobStatus.unknown);
    expect((await graph.items.getById(like.id))!.likeState, StateValue.off);
  });

  testWidgets('重新检查：无回读注入时保持待确认，不误报成功', (WidgetTester tester) async {
    final AppGraph graph = await openGraph(
      transport: FakeBiliWriteTransport(throwPost: true),
    );
    addTearDown(graph.close);
    await graph.items.upsert(buildLikeRow());
    await pumpPage(tester, P08InboxPage(deps: CollectDeps(graph: graph)));
    await settle(tester);

    await tester.tap(opButton(copy.text('status.like')));
    await expectToast(tester, copy.text('toast.unknown'));

    await tester.tap(find.text(copy.text('fail.recheck')));
    await tester.pumpAndSettle();
    expectNoToast(copy.text('toast.recheck_ok'));
    expect(find.text(copy.text('fail.recheck')), findsOneWidget);
  });

  testWidgets('读取失败：横幅用 fail.load_retry（不再借用写失败的文案），给重试入口', (
    WidgetTester tester,
  ) async {
    final AppGraph graph = await openGraph();
    // 关库让首次加载抛异常，页面进「读取失败」态。
    await graph.close();
    await pumpPage(tester, P08InboxPage(deps: CollectDeps(graph: graph)));
    await tester.pumpAndSettle();

    expect(find.text(copy.text('fail.load_retry')), findsOneWidget);
    expect(find.text(copy.text('fail.write_retry_hint')), findsNothing);
    expect(find.text(copy.text('btn.retry')), findsOneWidget);
  });

  testWidgets('离线：横幅说明，点写的按钮给轻提示，浏览与分享不受影响', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildLikeRow());
    int shared = 0;
    await pumpPage(
      tester,
      P08InboxPage(
        deps: CollectDeps(
          graph: graph,
          offline: true,
          onShare: (Item _) => shared++,
        ),
      ),
    );
    await settle(tester);

    expect(find.text(copy.text('offline.inbox')), findsOneWidget);

    await tester.tap(opButton(copy.text('status.like')));
    await expectToast(tester, copy.text('toast.offline_write'));

    await tester.tap(opButton(copy.text('status.share')));
    expect(shared, 1);
  });

  testWidgets('部分结果：截断横幅说明同步了多少、平台声明多少', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem());
    await pumpPage(
      tester,
      P08InboxPage(
        deps: CollectDeps(
          graph: graph,
          truncation: const CollectTruncation(synced: 120, total: 500),
        ),
      ),
    );
    await settle(tester);

    expect(find.text(copy.text('status.partial')), findsOneWidget);
    expect(
      find.text(
        copy.text('fail.truncated', <String, Object?>{'count': 500, 'n': 120}),
      ),
      findsOneWidget,
    );
  });

  testWidgets('长按进入多选：顶部显示已选 N 与加标签/加入集合/取消', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    final Item item = buildItem();
    await graph.items.upsert(item);
    String? opened;
    await pumpPage(
      tester,
      P08InboxPage(
        deps: CollectDeps(
          graph: graph,
          onOpenDetail: (String id) => opened = id,
        ),
      ),
    );
    await settle(tester);

    await tester.tap(find.text('露营装备清单'));
    await tester.pumpAndSettle();
    expect(opened, item.id);

    await tester.longPress(find.text('露营装备清单'));
    await tester.pumpAndSettle();
    expect(find.text(copy.text('btn.cancel')), findsOneWidget);
    expect(
      find.text(copy.text('status.selected', <String, Object?>{'n': 1})),
      findsOneWidget,
    );

    await tester.tap(find.text(copy.text('btn.cancel')));
    await tester.pumpAndSettle();
    expect(find.text(copy.text('filter.title')), findsOneWidget);
  });

  testWidgets('多选加标签：弹窗输入后挂到该内容的每个来源行，并退出多选', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem());
    await graph.items.upsert(buildLikeRow());
    await pumpPage(tester, P08InboxPage(deps: CollectDeps(graph: graph)));
    await settle(tester);

    await tester.longPress(find.text('露营装备清单'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(CmpButton, copy.text('btn.edit_tags')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.enterText(find.byType(TextField), '露营');
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(CmpButton, copy.text('btn.edit_tags')),
      ),
    );
    await tester.pumpAndSettle();

    final List<Item> rows = await graph.items.getByContentKeyAll(
      'bilibili:BV1test',
    );
    expect(rows.length, 2);
    for (final Item row in rows) {
      expect(row.tags, contains('露营'), reason: '标签挂到 ${row.id}');
    }
    // 加完标签退出多选。
    expect(find.text(copy.text('btn.cancel')), findsNothing);
  });

  testWidgets('多选加入集合：接线时把选中 contentKey 交给宿主', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem());
    Set<String>? captured;
    await pumpPage(
      tester,
      P08InboxPage(
        deps: CollectDeps(
          graph: graph,
          onAddToCollection: (Set<String> keys) async {
            captured = keys;
            return null; // 模拟用户取消：页面不提示、无写入
          },
        ),
      ),
    );
    await settle(tester);

    await tester.longPress(find.text('露营装备清单'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(CmpButton, copy.text('btn.add_to_collection')),
    );
    await tester.pumpAndSettle();

    expect(captured, <String>{'bilibili:BV1test'});
  });

  testWidgets('多选加入集合：未接线时只给「暂未接入」轻提示，不伪造加入', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem());
    await pumpPage(tester, P08InboxPage(deps: CollectDeps(graph: graph)));
    await settle(tester);

    await tester.longPress(find.text('露营装备清单'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(CmpButton, copy.text('btn.add_to_collection')),
    );
    await expectToast(tester, copy.text('toast.collection_pending'));
  });

  testWidgets('封面：有封面地址的卡片把地址交给 CmpItemCard，无封面回退占位块', (
    WidgetTester tester,
  ) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    const String cover = 'https://i0.hdslb.com/bfs/archive/cover-p08.jpg';
    await graph.items.upsert(buildItem(coverUrl: cover));
    await pumpPage(tester, P08InboxPage(deps: CollectDeps(graph: graph)));
    await settle(tester);

    final CmpItemCard card = tester.widget<CmpItemCard>(
      find.widgetWithText(CmpItemCard, '露营装备清单'),
    );
    expect(card.coverUrl, cover, reason: '封面地址应传到卡片（#85 M11）');
    final Image image = tester.widget<Image>(
      find.descendant(
        of: find.byType(CmpItemCard),
        matching: find.byType(Image),
      ),
    );
    expect((image.image as NetworkImage).url, cover);
  });

  testWidgets('封面：无封面地址的卡片渲染占位块，不建网络图', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem());
    await pumpPage(tester, P08InboxPage(deps: CollectDeps(graph: graph)));
    await settle(tester);

    expect(find.byType(Image), findsNothing, reason: '无封面不应建网络图');
    expect(find.byIcon(Icons.image_outlined), findsWidgets, reason: '应显示占位块');
  });
}
