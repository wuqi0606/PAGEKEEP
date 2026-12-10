/// P-09 条目详情页测试：字段、操作、失效/离线/写失败/待确认、抽屉形态。
///
/// 全部离线：内存库 + 假 B站写传输；文案从 [CollectCopy] 取。
library;

import 'package:bookmark_hub/bootstrap/bootstrap.dart';
import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/pages/collect/collect.dart';

import 'package:bookmark_hub/ui/cmp_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../write/executors/test_fixtures.dart';
import 'collect_fixtures.dart';

/// 造一条点赞行（详情页写操作走点赞，收藏需要收藏夹回读数据）。
Item _likeItem() => buildItem(
  id: 'bilibili:BV1test:like',
  contentKey: 'bilibili:BV1test',
  sourceType: SourceType.like,
  title: '露营装备清单',
  favoriteState: StateValue.unknown,
  likeState: StateValue.off,
);

void main() {
  testWidgets('默认：字段两列与三个操作齐全，打开原平台走宿主回调', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    final Item item = buildItem();
    await graph.items.upsert(item);
    await graph.tags.attach(item.id, '露营');
    await graph.tags.attach(item.id, '装备');
    Item? opened;
    await pumpPage(
      tester,
      P09ItemDetailPage(
        deps: CollectDeps(
          graph: graph,
          onOpenItemUrl: (Item it) => opened = it,
        ),
        itemId: item.id,
      ),
    );
    await settle(tester);

    expect(find.text('露营装备清单'), findsOneWidget);
    expect(find.text(copy.text('guide.field_platform')), findsOneWidget);
    expect(find.text(copy.text('guide.field_source')), findsOneWidget);
    expect(find.text(copy.text('guide.field_tags')), findsOneWidget);
    expect(find.textContaining('露营'), findsWidgets);
    expect(find.textContaining('装备'), findsWidgets);
    expect(find.text(copy.text('status.fav')), findsWidgets);
    expect(find.text(copy.text('status.share')), findsOneWidget);

    await tester.tap(find.text(copy.text('btn.open_platform')));
    expect(opened!.id, item.id);
  });

  testWidgets('失效条目：已失效角标 + 打开入口换成平台搜索', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    final Item gone = buildItem(status: ItemStatus.gone);
    await graph.items.upsert(gone);
    int searched = 0;
    await pumpPage(
      tester,
      P09ItemDetailPage(
        deps: CollectDeps(
          graph: graph,
          onOpenItemSearchUrl: (Item _) => searched++,
        ),
        itemId: gone.id,
      ),
    );
    await settle(tester);

    expect(find.text(copy.text('status.gone')), findsOneWidget);
    expect(find.text(copy.text('btn.open_search')), findsOneWidget);
    expect(find.text(copy.text('btn.open_platform')), findsNothing);

    await tester.tap(find.text(copy.text('btn.open_search')));
    expect(searched, 1);
  });

  testWidgets('复制链接：把 url 交给宿主并出 toast', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    final Item item = buildItem();
    await graph.items.upsert(item);
    String? copied;
    await pumpPage(
      tester,
      P09ItemDetailPage(
        deps: CollectDeps(
          graph: graph,
          onCopyLink: (String text) => copied = text,
        ),
        itemId: item.id,
      ),
    );
    await settle(tester);

    await tester.tap(find.text(copy.text('btn.copy_link')));
    expect(copied, item.url);
    await expectToast(
      tester,
      copy.text('toast.link_copied', <String, Object?>{'title': item.title}),
    );
  });

  testWidgets('编辑标签：确认后写进数据层并刷新字段', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    final Item item = buildItem();
    await graph.items.upsert(item);
    await pumpPage(
      tester,
      P09ItemDetailPage(
        deps: CollectDeps(graph: graph),
        itemId: item.id,
      ),
    );
    await settle(tester);

    await tester.tap(find.text(copy.text('btn.edit_tags')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.enterText(find.byType(TextField), '待看');
    // 弹窗标题、确认按钮与页面入口都叫「编辑标签」：限定到弹窗里的主按钮。
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(CmpButton, copy.text('btn.edit_tags')),
      ),
    );
    await tester.pumpAndSettle();

    expect((await graph.items.getById(item.id))!.tags, contains('待看'));
    expect(find.text(copy.text('guide.field_tags')), findsOneWidget);
    expect(find.text('待看'), findsOneWidget);
  });

  testWidgets('加备注：保存写入数据层、详情显示，重进详情仍可见', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    final Item item = buildItem();
    await graph.items.upsert(item);
    await pumpPage(
      tester,
      P09ItemDetailPage(
        deps: CollectDeps(graph: graph),
        itemId: item.id,
      ),
    );
    await settle(tester);

    expect(
      find.byKey(const ValueKey<String>('p09_note_entry')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey<String>('p09_note_entry')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('p09_note_input')),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const ValueKey<String>('p09_note_input')),
      '周六出发，带天幕',
    );
    await tester.tap(find.byKey(const ValueKey<String>('p09_note_save')));
    await tester.pumpAndSettle();

    expect((await graph.items.getById(item.id))!.note, '周六出发，带天幕');
    expect(find.text('周六出发，带天幕'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('p09_note_input')), findsNothing);

    // 重进详情（同一数据层）仍能看到备注。
    await pumpPage(
      tester,
      P09ItemDetailPage(
        deps: CollectDeps(graph: graph),
        itemId: item.id,
      ),
    );
    await settle(tester);
    expect(find.text('周六出发，带天幕'), findsOneWidget);
  });

  testWidgets('备注清空：空备注保存后落库为空、字段不再显示', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    final Item item = buildItem();
    await graph.items.upsert(item);
    await graph.items.updateNote(item.id, '旧备注');
    await pumpPage(
      tester,
      P09ItemDetailPage(
        deps: CollectDeps(graph: graph),
        itemId: item.id,
      ),
    );
    await settle(tester);
    expect(find.text('旧备注'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('p09_note_entry')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey<String>('p09_note_input')),
      '',
    );
    await tester.tap(find.byKey(const ValueKey<String>('p09_note_save')));
    await tester.pumpAndSettle();

    expect((await graph.items.getById(item.id))!.note, isNull);
    expect(find.text('旧备注'), findsNothing);
  });

  testWidgets('备注超长：超过 2000 字拒绝写入，编辑器保留且数据不变', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    final Item item = buildItem();
    await graph.items.upsert(item);
    await pumpPage(
      tester,
      P09ItemDetailPage(
        deps: CollectDeps(graph: graph),
        itemId: item.id,
      ),
    );
    await settle(tester);

    await tester.tap(find.byKey(const ValueKey<String>('p09_note_entry')));
    await tester.pumpAndSettle();
    final String tooLong = 'x' * (kMaxNoteLength + 1);
    await tester.enterText(
      find.byKey(const ValueKey<String>('p09_note_input')),
      tooLong,
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey<String>('p09_note_input')),
          )
          .controller!
          .text
          .length,
      kMaxNoteLength + 1,
      reason: '编辑框不静默截断，超出后由保存动作拒绝',
    );

    // 字数计数器在超限时变红（Material 自带 error 态），本身就是可见提示。
    expect(find.text('${kMaxNoteLength + 1}/$kMaxNoteLength'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('p09_note_save')));
    await tester.pumpAndSettle();

    expect((await graph.items.getById(item.id))!.note, isNull);
    expect(
      find.byKey(const ValueKey<String>('p09_note_input')),
      findsOneWidget,
    );
  });

  testWidgets('删除本地：弹窗用 dialog.delete 文案；取消不改数据，确认后软删并通知宿主', (
    WidgetTester tester,
  ) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    final Item item = buildItem();
    await graph.items.upsert(item);
    String? deleted;
    await pumpPage(
      tester,
      P09ItemDetailPage(
        deps: CollectDeps(graph: graph, onDeleted: (String id) => deleted = id),
        itemId: item.id,
      ),
    );
    await settle(tester);

    // 取消：只关弹窗，不改数据。
    await tester.tap(find.byKey(const ValueKey<String>('p09_delete_local')));
    await tester.pumpAndSettle();
    expect(find.text(copy.text('dialog.delete.title')), findsOneWidget);
    expect(find.text(copy.text('dialog.delete.body')), findsOneWidget);
    await tester.tap(
      find.widgetWithText(CmpButton, copy.text('dialog.delete.cancel')),
    );
    await tester.pumpAndSettle();
    expect(deleted, isNull);
    expect(await graph.items.getById(item.id), isNotNull);

    // 确认：软删 + 通知宿主 + 列表不再包含该条。
    await tester.tap(find.byKey(const ValueKey<String>('p09_delete_local')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(CmpButton, copy.text('dialog.delete.confirm')),
    );
    await tester.pumpAndSettle();
    expect(deleted, item.id);
    // 数据层是软删（local_deleted_at 打标记），getById 仍能看到该行；
    // 「从视图移除」的口径落在 query 上：列表不再包含该条。
    final ItemPage inbox = await graph.items.query(const ItemQuery());
    expect(inbox.items.where((Item row) => row.id == item.id), isEmpty);
    expect(find.text(item.title), findsNothing);
  });

  testWidgets('条目不存在：空态说明 + 返回入口', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await pumpPage(
      tester,
      P09ItemDetailPage(
        deps: CollectDeps(graph: graph),
        itemId: 'bilibili:missing:favorite',
      ),
    );
    await settle(tester);

    expect(find.text(copy.text('empty.search.title')), findsOneWidget);
    expect(find.text(copy.text('btn.back')), findsOneWidget);
  });

  testWidgets('写成功：点赞后 toast 与状态更新', (WidgetTester tester) async {
    final AppGraph graph = await openGraph(
      transport: FakeBiliWriteTransport(
        postResponses: <String>[biliBody(0)],
        getScript: <String>[biliBody(0, data: 1)],
      ),
    );
    addTearDown(graph.close);
    final Item like = _likeItem();
    await graph.items.upsert(like);
    await pumpPage(
      tester,
      P09ItemDetailPage(
        deps: CollectDeps(graph: graph),
        itemId: like.id,
      ),
    );
    await settle(tester);

    await tester.tap(find.text(copy.text('status.like')));
    await expectToast(tester, copy.text('toast.like_on'));
    expect((await graph.items.getById(like.id))!.likeState, StateValue.on);
  });

  testWidgets('写失败：页内横幅提示带动作名，状态回滚', (WidgetTester tester) async {
    final AppGraph graph = await openGraph(
      transport: FakeBiliWriteTransport(
        postResponses: <String>[biliBody(-1, message: '平台拒绝')],
      ),
    );
    addTearDown(graph.close);
    final Item like = _likeItem();
    await graph.items.upsert(like);
    await pumpPage(
      tester,
      P09ItemDetailPage(
        deps: CollectDeps(graph: graph),
        itemId: like.id,
      ),
    );
    await settle(tester);

    await tester.tap(find.text(copy.text('status.like')));
    await expectToast(tester, copy.text('fail.write_retry_hint'));
    expect(
      find.text(
        copy.text('fail.write_rollback', <String, Object?>{
          'action': copy.text('status.like'),
        }),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('{action}'), findsNothing);
    expect((await graph.items.getById(like.id))!.likeState, StateValue.off);
  });

  testWidgets('待确认：显示状态与重新检查入口，不自动当成功', (WidgetTester tester) async {
    final AppGraph graph = await openGraph(
      transport: FakeBiliWriteTransport(throwPost: true),
    );
    addTearDown(graph.close);
    final Item like = _likeItem();
    await graph.items.upsert(like);
    await pumpPage(
      tester,
      P09ItemDetailPage(
        deps: CollectDeps(graph: graph),
        itemId: like.id,
      ),
    );
    await settle(tester);

    await tester.tap(find.text(copy.text('status.like')));
    await expectToast(tester, copy.text('toast.unknown'));

    // 横幅 chip 一处 + 状态字段值一处。
    expect(find.text(copy.text('status.detail_pending')), findsNWidgets(2));
    expect(find.text(copy.text('fail.recheck')), findsWidgets);
    expectNoToast(copy.text('toast.like_on'));
  });

  testWidgets('待确认字段值：收藏与点赞都显示「待确认」，重新检查逐个回读', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    final Item favorite = buildItem();
    final Item like = buildLikeRow();
    await graph.items.upsert(favorite);
    await graph.items.upsert(like);
    final DateTime startedAt = DateTime.utc(2026, 12, 7, 5);
    await graph.jobs.create(
      WriteJob(
        id: 'job-fav-unknown',
        itemId: favorite.id,
        contentKey: favorite.contentKey,
        action: WriteAction.favoriteOn,
        platform: Platform.bilibili,
        status: WriteJobStatus.unknown,
        startedAt: startedAt,
      ),
    );
    await graph.jobs.create(
      WriteJob(
        id: 'job-like-unknown',
        itemId: like.id,
        contentKey: like.contentKey,
        action: WriteAction.likeOn,
        platform: Platform.bilibili,
        status: WriteJobStatus.unknown,
        startedAt: startedAt,
      ),
    );
    await pumpPage(
      tester,
      P09ItemDetailPage(
        deps: CollectDeps(graph: graph),
        itemId: like.id,
      ),
    );
    await settle(tester);

    // 两个动作都落到状态字段值：chip 一处 + 收藏/点赞两行。
    expect(find.text(copy.text('status.detail_pending')), findsNWidgets(3));

    // 一个「重新检查」把两个动作都回读一遍（不丢弃第二个动作）。
    await tester.tap(find.byKey(const ValueKey<String>('p09_recheck_all')));
    await tester.pumpAndSettle();

    final WriteJob? favAfter = await graph.jobs.latestForItem(favorite.id);
    final WriteJob? likeAfter = await graph.jobs.latestForItem(like.id);
    expect(favAfter!.readbackAt, isNotNull);
    expect(likeAfter!.readbackAt, isNotNull);
  });

  testWidgets('摘要：有摘要显示在字段区上方，空摘要与无摘要都不留空块', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    final Item withSummary = buildItem(summary: '露营装备清单的摘要文本');
    await graph.items.upsert(withSummary);
    await pumpPage(
      tester,
      P09ItemDetailPage(
        deps: CollectDeps(graph: graph),
        itemId: withSummary.id,
      ),
    );
    await settle(tester);
    expect(find.byKey(const ValueKey<String>('p09_summary')), findsOneWidget);
    expect(find.text('露营装备清单的摘要文本'), findsOneWidget);
    // 空字符串：不渲染摘要块。
    final Item blankSummary = buildItem(
      id: 'bilibili:BV2test:favorite',
      contentKey: 'bilibili:BV2test',
      summary: '',
    );
    await graph.items.upsert(blankSummary);
    await pumpPage(
      tester,
      P09ItemDetailPage(
        deps: CollectDeps(graph: graph),
        itemId: blankSummary.id,
      ),
    );
    await settle(tester);
    expect(find.byKey(const ValueKey<String>('p09_summary')), findsNothing);

    // 无摘要（null）：同样不留空块。
    final Item noSummary = buildItem(
      id: 'bilibili:BV3test:favorite',
      contentKey: 'bilibili:BV3test',
    );
    await graph.items.upsert(noSummary);
    await pumpPage(
      tester,
      P09ItemDetailPage(
        deps: CollectDeps(graph: graph),
        itemId: noSummary.id,
      ),
    );
    await settle(tester);
    expect(find.byKey(const ValueKey<String>('p09_summary')), findsNothing);
  });

  testWidgets('封面：有封面地址时详情顶部加载网络图，无封面渲染占位块', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    const String cover = 'https://i0.hdslb.com/bfs/archive/cover-p09.jpg';
    final Item withCover = buildItem(coverUrl: cover);
    await graph.items.upsert(withCover);
    await pumpPage(
      tester,
      P09ItemDetailPage(
        deps: CollectDeps(graph: graph),
        itemId: withCover.id,
      ),
    );
    await settle(tester);

    final Image image = tester.widget<Image>(
      find.descendant(of: find.byType(CmpDetail), matching: find.byType(Image)),
    );
    expect((image.image as NetworkImage).url, cover, reason: '详情封面（#85 M11）');
    // 加载中 frameBuilder 先给占位块（首帧到达才换图），所以这里只断言
    // 网络图已建、地址正确；「加载成功后占位消失」由 CmpCoverThumbnail 的
    // 组件级测试覆盖。

    // 无封面：换成占位块，不建网络图。
    final Item noCover = buildItem(
      id: 'bilibili:BV8test:favorite',
      contentKey: 'bilibili:BV8test',
    );
    await graph.items.upsert(noCover);
    await pumpPage(
      tester,
      P09ItemDetailPage(
        deps: CollectDeps(graph: graph),
        itemId: noCover.id,
      ),
    );
    await settle(tester);
    expect(find.byType(Image), findsNothing, reason: '无封面不应建网络图');
    expect(find.byIcon(Icons.image_outlined), findsOneWidget);
  });

  testWidgets('切换条目：同一详情面板换 id 后重载新条目，不残留上一条', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    final Item first = buildItem(title: '第一条');
    final Item second = buildItem(
      id: 'bilibili:BV2test:favorite',
      contentKey: 'bilibili:BV2test',
      title: '第二条',
    );
    await graph.items.upsert(first);
    await graph.items.upsert(second);
    await pumpPage(
      tester,
      _DetailSwapHost(
        deps: CollectDeps(graph: graph),
        firstId: first.id,
      ),
    );
    await settle(tester);
    expect(find.text('第一条'), findsOneWidget);

    tester
        .state<_DetailSwapHostState>(find.byType(_DetailSwapHost))
        .show(second.id);
    await tester.pumpAndSettle();
    expect(find.text('第二条'), findsOneWidget);
    expect(find.text('第一条'), findsNothing);
  });

  testWidgets('离线：横幅 + 写入口禁用提示，复制链接仍可用', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    final Item like = _likeItem();
    await graph.items.upsert(like);
    String? copied;
    await pumpPage(
      tester,
      P09ItemDetailPage(
        deps: CollectDeps(
          graph: graph,
          offline: true,
          onCopyLink: (String text) => copied = text,
        ),
        itemId: like.id,
      ),
    );
    await settle(tester);

    expect(find.text(copy.text('offline.detail')), findsOneWidget);
    expect(find.text(copy.text('offline.inbox_note')), findsOneWidget);

    await tester.tap(find.text(copy.text('status.like')));
    await expectToast(tester, copy.text('toast.offline_write'));

    await tester.tap(find.text(copy.text('btn.copy_link')));
    expect(copied, like.url);
  });

  testWidgets('抽屉形态：把手可点，上拉/收各给一次轻提示', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    final Item item = buildItem();
    await graph.items.upsert(item);
    await pumpPage(
      tester,
      P09ItemDetailPage(
        deps: CollectDeps(graph: graph),
        itemId: item.id,
        asDrawer: true,
      ),
    );
    await settle(tester);

    // 抽屉把手是顶部那条 4px 圆角条（最外层可点区域，先于内容构建）。
    final Finder drawerHandle = find
        .byWidgetPredicate(
          (Widget w) => w is Semantics && w.properties.button == true,
        )
        .first;
    await tester.tap(drawerHandle);
    await tester.pumpAndSettle();
    expect(find.text(copy.text('toast.drawer_open')), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await tester.tap(drawerHandle);
    await tester.pumpAndSettle();
    expect(find.text(copy.text('toast.drawer_close')), findsOneWidget);
  });
}

/// 详情面板「换条目」宿主：保持页面 State 复用，模拟外壳在宽屏右栏切换条目。
class _DetailSwapHost extends StatefulWidget {
  const _DetailSwapHost({required this.deps, required this.firstId});

  final CollectDeps deps;
  final String firstId;

  @override
  State<_DetailSwapHost> createState() => _DetailSwapHostState();
}

class _DetailSwapHostState extends State<_DetailSwapHost> {
  late String itemId = widget.firstId;

  void show(String id) => setState(() => itemId = id);

  @override
  Widget build(BuildContext context) =>
      P09ItemDetailPage(deps: widget.deps, itemId: itemId);
}
