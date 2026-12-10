/// P-08「加入集合」集合选择器（#96）测试。
///
/// 覆盖卡面第 4 条要求的用例：打开与取消、集合为空新建后加入、重复加入幂等、
/// 部分失败（选择器层 + 页面横幅重试）、采集到页面上的成功 toast；另按
/// #93 文档 §2 补「确认前集合被删 → 整批失败、不崩、可重试」。
///
/// 全部离线：内存库 + 假 B站写传输；假仓储只包一层，故障注入只改 addItem。
library;

import 'package:bookmark_hub/bootstrap/bootstrap.dart';
import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/pages/collect/collect.dart';
import 'package:bookmark_hub/ui/cmp_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'collect_fixtures.dart';

/// 故障注入：包真实仓储，按需让 `addItem` 抛异常；其余方法原样委托。
class _FaultyCollections implements CollectionRepository {
  _FaultyCollections(this._inner);

  final CollectionRepository _inner;

  /// 这些条目 id 的 addItem 抛普通异常（模拟磁盘/网络瞬时失败）。
  final Set<String> failItemIds = <String>{};

  /// 为 true 时 addItem 抛 [CollectionNotFoundException]（模拟集合被删）。
  bool collectionDeleted = false;

  @override
  Future<void> addItem(String collectionId, String itemId) async {
    if (collectionDeleted) {
      throw CollectionNotFoundException(collectionId);
    }
    if (failItemIds.contains(itemId)) {
      throw StateError('模拟瞬时写入失败：$itemId');
    }
    await _inner.addItem(collectionId, itemId);
  }

  @override
  Future<List<Collection>> list() => _inner.list();

  @override
  Future<Collection?> getById(String id) => _inner.getById(id);

  @override
  Future<Collection> create({
    required String name,
    String? description,
    String? coverItemId,
    int? sortOrder,
  }) => _inner.create(
    name: name,
    description: description,
    coverItemId: coverItemId,
    sortOrder: sortOrder,
  );

  @override
  Future<Collection> rename(String id, String name) => _inner.rename(id, name);

  @override
  Future<Collection> updateDescription(String id, String? description) =>
      _inner.updateDescription(id, description);

  @override
  Future<Collection> setCoverItem(String id, String? itemId) =>
      _inner.setCoverItem(id, itemId);

  @override
  Future<void> delete(String id) => _inner.delete(id);

  @override
  Future<void> removeItem(String collectionId, String itemId) =>
      _inner.removeItem(collectionId, itemId);

  @override
  Future<List<Item>> listItems(
    String collectionId, {
    int limit = 100,
    int offset = 0,
  }) => _inner.listItems(collectionId, limit: limit, offset: offset);

  @override
  Future<int> countItems(String collectionId) =>
      _inner.countItems(collectionId);
}

/// 宿主：一个按钮打开选择器，把结果写回 [last]。
class _SheetHost extends StatefulWidget {
  const _SheetHost({required this.open});

  final Future<AddToCollectionResult?> Function(BuildContext context) open;

  @override
  State<_SheetHost> createState() => _SheetHostState();
}

class _SheetHostState extends State<_SheetHost> {
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: CmpButton(label: '打开选择器', onPressed: () => widget.open(context)),
    ),
  );
}

/// 把选择器宿主挂到 PC 密度下（视口只放大一次，同 collect_fixtures 的口径）。
bool _viewSized = false;

Future<void> pumpSheetHost(
  WidgetTester tester,
  Future<AddToCollectionResult?> Function(BuildContext context) open,
) async {
  if (!_viewSized) {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    _viewSized = true;
  }
  await tester.pumpWidget(
    CmpDensityScope(
      kind: CmpDensityKind.pc,
      child: hostPage(_SheetHost(open: open)),
    ),
  );
}

void main() {
  testWidgets('打开：列出集合名与条目数；取消不写入', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem());
    await graph.items.upsert(buildLikeRow());
    final Collection weekend = await graph.collections.create(name: '周末计划');
    await graph.collections.addItem(weekend.id, 'bilibili:BV1test:favorite');
    await graph.collections.create(name: '旅行');

    AddToCollectionResult? result;
    await pumpSheetHost(tester, (BuildContext context) async {
      result = await AddToCollectionSheet(
        copy: copy,
        collections: graph.collections,
        items: graph.items,
        contentKeys: const <String>{'bilibili:BV1test'},
      ).show(context);
      return result;
    });
    await tester.tap(find.text('打开选择器'));
    await tester.pumpAndSettle();

    // 标题与动作栏的「加入集合」同字，这里只断言标题出现（按钮另有断言）。
    expect(
      find.text(copy.text('dialog.add_to_collection.title')),
      findsWidgets,
    );
    expect(find.text('周末计划'), findsOneWidget);
    expect(find.text('旅行'), findsOneWidget);
    // 条目数：周末计划 1 条、旅行 0 条（同一文案按 {n} 生效）。
    expect(
      find.text(copy.text('status.item_count', <String, Object?>{'n': 1})),
      findsOneWidget,
    );
    expect(
      find.text(copy.text('status.item_count', <String, Object?>{'n': 0})),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithText(CmpButton, copy.text('btn.cancel')));
    await tester.pumpAndSettle();

    expect(result, isNull, reason: '取消返回 null，页面不提示');
    expect(await graph.collections.countItems(weekend.id), 1, reason: '取消不写入');
  });

  testWidgets('集合为空：空态 + 新建后自动选中，确认写入', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem());
    await graph.items.upsert(buildLikeRow());

    AddToCollectionResult? result;
    await pumpSheetHost(tester, (BuildContext context) async {
      result = await AddToCollectionSheet(
        copy: copy,
        collections: graph.collections,
        items: graph.items,
        contentKeys: const <String>{'bilibili:BV1test'},
      ).show(context);
      return result;
    });
    await tester.tap(find.text('打开选择器'));
    await tester.pumpAndSettle();

    expect(find.text(copy.text('empty.collections.title')), findsOneWidget);
    expect(find.text(copy.text('empty.collections.desc')), findsOneWidget);

    await tester.enterText(find.byType(TextField), '新集合');
    await tester.pump();
    await tester.tap(
      find.widgetWithText(CmpButton, copy.text('btn.create_collection')),
    );
    await tester.pumpAndSettle();

    // 新建成功：入列并自动选中（弹层不关）。
    expect(find.text('新集合'), findsWidgets);
    expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);
    expect(find.text(copy.text('empty.collections.title')), findsNothing);

    await tester.tap(
      find.widgetWithText(CmpButton, copy.text('btn.add_to_collection')),
    );
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.added, 2, reason: '同内容的收藏行、点赞行都算数');
    expect(result!.failedItemIds, isEmpty);
    final List<Collection> collections = await graph.collections.list();
    expect(collections.single.name, '新集合');
    expect(await graph.collections.countItems(collections.single.id), 2);
  });

  testWidgets('重复加入幂等：已在集合中的条目跳过，计数不漂', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem());
    await graph.items.upsert(buildLikeRow());
    final Collection weekend = await graph.collections.create(name: '周末计划');
    // 收藏行已在集合里，点赞行没有：这一行应可点，确认时 1 条写入 + 1 条跳过。
    await graph.collections.addItem(weekend.id, 'bilibili:BV1test:favorite');

    AddToCollectionResult? result;
    await pumpSheetHost(tester, (BuildContext context) async {
      result = await AddToCollectionSheet(
        copy: copy,
        collections: graph.collections,
        items: graph.items,
        contentKeys: const <String>{'bilibili:BV1test'},
      ).show(context);
      return result;
    });
    await tester.tap(find.text('打开选择器'));
    await tester.pumpAndSettle();

    expect(
      find.text(copy.text('status.in_collection')),
      findsNothing,
      reason: '还有一条没加入，行不该禁用',
    );
    await tester.tap(find.text('周末计划'));
    await tester.pump();
    await tester.tap(
      find.widgetWithText(CmpButton, copy.text('btn.add_to_collection')),
    );
    await tester.pumpAndSettle();

    expect(result!.added, 1);
    expect(result!.skipped, 1, reason: '已在集合中的那条计入跳过');
    expect(result!.failedItemIds, isEmpty);
    expect(await graph.collections.countItems(weekend.id), 2, reason: '不重复计数');
  });

  testWidgets('全部已在集合中：该行禁用并标「已在集合中」', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem());
    await graph.items.upsert(buildLikeRow());
    final Collection weekend = await graph.collections.create(name: '周末计划');
    await graph.collections.addItem(weekend.id, 'bilibili:BV1test:favorite');
    await graph.collections.addItem(weekend.id, 'bilibili:BV1test:like');

    AddToCollectionResult? result;
    await pumpSheetHost(tester, (BuildContext context) async {
      result = await AddToCollectionSheet(
        copy: copy,
        collections: graph.collections,
        items: graph.items,
        contentKeys: const <String>{'bilibili:BV1test'},
      ).show(context);
      return result;
    });
    await tester.tap(find.text('打开选择器'));
    await tester.pumpAndSettle();

    expect(find.text(copy.text('status.in_collection')), findsOneWidget);
    // 行禁用：点击不选中；确认按钮保持禁用。
    await tester.tap(find.text('周末计划'));
    await tester.pump();
    final CmpButton confirm = tester.widget<CmpButton>(
      find.widgetWithText(CmpButton, copy.text('btn.add_to_collection')),
    );
    expect(confirm.onPressed, isNull, reason: '没有可写入条目时确认按钮禁用');

    await tester.tap(find.widgetWithText(CmpButton, copy.text('btn.cancel')));
    await tester.pumpAndSettle();
    expect(result, isNull);
    expect(await graph.collections.countItems(weekend.id), 2);
  });

  testWidgets('部分失败：结果带回失败条目，写入成功的照常保留', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem());
    await graph.items.upsert(buildLikeRow());
    final Collection weekend = await graph.collections.create(name: '周末计划');
    final _FaultyCollections faulty = _FaultyCollections(graph.collections)
      ..failItemIds.add('bilibili:BV1test:like');

    AddToCollectionResult? result;
    await pumpSheetHost(tester, (BuildContext context) async {
      result = await AddToCollectionSheet(
        copy: copy,
        collections: faulty,
        items: graph.items,
        contentKeys: const <String>{'bilibili:BV1test'},
      ).show(context);
      return result;
    });
    await tester.tap(find.text('打开选择器'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('周末计划'));
    await tester.pump();
    await tester.tap(
      find.widgetWithText(CmpButton, copy.text('btn.add_to_collection')),
    );
    await tester.pumpAndSettle();

    expect(result!.added, 1);
    expect(result!.failedItemIds, <String>['bilibili:BV1test:like']);
    expect(
      await graph.collections.countItems(weekend.id),
      1,
      reason: '成功的保留，失败的没写进去',
    );
  });

  testWidgets('确认前集合被删：整批失败、不崩、结果可带回页面', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem());
    await graph.items.upsert(buildLikeRow());
    final Collection weekend = await graph.collections.create(name: '周末计划');
    final _FaultyCollections faulty = _FaultyCollections(graph.collections)
      ..collectionDeleted = true;

    AddToCollectionResult? result;
    await pumpSheetHost(tester, (BuildContext context) async {
      result = await AddToCollectionSheet(
        copy: copy,
        collections: faulty,
        items: graph.items,
        contentKeys: const <String>{'bilibili:BV1test'},
      ).show(context);
      return result;
    });
    await tester.tap(find.text('打开选择器'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('周末计划'));
    await tester.pump();
    await tester.tap(
      find.widgetWithText(CmpButton, copy.text('btn.add_to_collection')),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull, reason: '集合被删不应把异常抛到页面');
    expect(result!.added, 0);
    expect(result!.failedItemIds.length, 2, reason: '整批计入失败');
    expect(await graph.collections.countItems(weekend.id), 0);
  });

  testWidgets('页面：部分失败出横幅，重试只重发失败条目并清横幅', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem());
    await graph.items.upsert(buildLikeRow());
    final Collection weekend = await graph.collections.create(name: '周末计划');

    await pumpPage(
      tester,
      P08InboxPage(
        deps: CollectDeps(
          graph: graph,
          // 模拟选择器结果：收藏行写入成功，点赞行失败（丢给页面重试）。
          onAddToCollection: (Set<String> keys) async => AddToCollectionResult(
            collectionId: weekend.id,
            collectionName: '周末计划',
            added: 1,
            skipped: 0,
            failedItemIds: const <String>['bilibili:BV1test:like'],
          ),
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

    // 成功 toast 上屏 + 失败横幅（卡面第 4 条与部分失败口径）。
    expect(
      find.text(
        copy.text('toast.added_to_collection', <String, Object?>{
          'n': 1,
          'name': '周末计划',
        }),
      ),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(
      find.text(copy.text('fail.add_to_collection', <String, Object?>{'n': 1})),
      findsOneWidget,
    );

    // 重试：只重发失败的那 1 条（真实仓储此时能写入），横幅消失。
    // 横幅动作渲染为 TextButton（CmpBanner 口径），按文案点。
    await tester.tap(find.text(copy.text('btn.retry')));
    await tester.pumpAndSettle();

    expect(
      find.text(copy.text('fail.add_to_collection', <String, Object?>{'n': 1})),
      findsNothing,
      reason: '重试成功清掉横幅',
    );
    expect(await graph.collections.countItems(weekend.id), 1);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('页面：集合已删时重试仍失败，横幅保留、页面不崩', (WidgetTester tester) async {
    final AppGraph graph = await openGraph();
    addTearDown(graph.close);
    await graph.items.upsert(buildItem());
    await graph.items.upsert(buildLikeRow());

    await pumpPage(
      tester,
      P08InboxPage(
        deps: CollectDeps(
          graph: graph,
          // 集合在确认前被删：选择器带回整批失败。
          onAddToCollection: (Set<String> keys) async =>
              const AddToCollectionResult(
                collectionId: 'collection-gone',
                collectionName: '已删除的集合',
                added: 0,
                skipped: 0,
                failedItemIds: <String>[
                  'bilibili:BV1test:favorite',
                  'bilibili:BV1test:like',
                ],
              ),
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

    // toast 与横幅同文案（都来自 fail.add_to_collection），先等 toast 过期。
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(
      find.text(copy.text('fail.add_to_collection', <String, Object?>{'n': 2})),
      findsOneWidget,
    );

    await tester.tap(find.text(copy.text('btn.retry')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull, reason: '集合不存在不应把异常抛到页面');
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(
      find.text(copy.text('fail.add_to_collection', <String, Object?>{'n': 2})),
      findsOneWidget,
      reason: '两条都还失败，横幅保留',
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });
}
