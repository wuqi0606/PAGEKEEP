/// 装配层测试：装配入口能构造、依赖类型正确、缺凭证行为如实。
///
/// 不发真实网络、不用真实账号：B站写传输注入 #44 假传输夹具；
/// 缺凭证同步用例走引擎前置检查（适配器零请求）。
library;

import 'package:bookmark_hub/adapters/bilibili/bilibili_adapter.dart' as bili;
import 'package:bookmark_hub/bootstrap/bootstrap.dart';
import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/sync/sync.dart';
import 'package:bookmark_hub/write/write.dart';
import 'package:flutter_test/flutter_test.dart';

import '../write/executors/test_fixtures.dart';

void main() {
  group('AppGraph 装配', () {
    test('内存装配成功：六个仓储与引擎/写路由类型正确，注册表仅 bilibili', () async {
      final AppGraph graph = await AppGraph.openInMemory();
      addTearDown(graph.close);

      expect(graph.items, isA<SqliteItemRepository>());
      expect(graph.tags, isA<SqliteTagRepository>());
      expect(graph.collections, isA<SqliteCollectionRepository>());
      expect(graph.cursors, isA<SqliteSyncCursorRepository>());
      expect(graph.jobs, isA<SqliteWriteJobRepository>());
      expect(graph.engine, isA<SyncEngine>());
      expect(graph.writeRouter, isA<WriteRouter>());
      // 注册表现状：仅 bilibili（#45 口径）。
      expect(graph.writeExecutors.keys, <Platform>[Platform.bilibili]);
      // 凭证默认空注入。
      expect(await graph.credentials.credentialFor('bilibili'), isNull);
    });

    test('集合仓储经装配可用：建集合、加入条目、按集合取回', () async {
      final AppGraph graph = await AppGraph.openInMemory();
      addTearDown(graph.close);
      final Item item = buildBiliItem();
      await graph.items.upsert(item);

      final Collection collection = await graph.collections.create(
        name: '稍后再看',
      );
      await graph.collections.addItem(collection.id, item.id);

      final List<Collection> listed = await graph.collections.list();
      expect(listed.single.name, '稍后再看');
      final List<Item> members = await graph.collections.listItems(
        collection.id,
      );
      expect(members.single.id, item.id);
      expect(await graph.collections.countItems(collection.id), 1);
    });

    test('凭证注入：cookieSource 经 MapCredentialPort 可取到（内存，不落盘）', () async {
      final AppGraph graph = await AppGraph.openInMemory(
        cookieSource: <String, String?>{
          'bilibili': 'SESSDATA=fake; bili_jct=fake-csrf',
        },
      );
      addTearDown(graph.close);
      expect(
        await graph.credentials.credentialFor('bilibili'),
        'SESSDATA=fake; bili_jct=fake-csrf',
      );
      expect(await graph.credentials.credentialFor('zhihu'), isNull);
    });

    test('缺凭证同步走 authExpired 前置路径：整批 failed、零入库（引擎行为不变）', () async {
      final AppGraph graph = await AppGraph.openInMemory();
      addTearDown(graph.close);
      // B站收藏端口（#47 装配）：缺凭证时引擎前置检查先返回，适配器零请求。
      final SyncRunResult result = await graph.engine.run(
        accountId: 'acc',
        cursorKey: 'fav:p1',
        source: BilibiliFavoriteSource(
          adapter: bili.BilibiliAdapter(),
          folderId: '1',
          credential: () => graph.credentials.credentialFor('bilibili'),
        ),
      );
      expect(result.status, SyncJobStatus.failed);
      expect(result.stopReason, 'not_logged_in');
      expect(result.failures.first.category, SyncErrorCategory.authExpired);
      expect(result.itemsUpserted, 0);
    });

    test('writePolicyGate 可注入：关闭后经路由返回 disabled（不发请求不建 job）', () async {
      final AppGraph graph = await AppGraph.openInMemory(
        writePolicyGate: const _AllClosedGate(),
      );
      addTearDown(graph.close);
      final Item item = buildBiliItem();
      await graph.items.upsert(item);
      final WriteRouteResult result = await graph.writeRouter.route(
        WriteAction.likeOn,
        item,
      );
      expect(result.status, WriteRouteStatus.disabled);
      expect(result.jobId, isNull);
      expect(await graph.jobs.latestForItem(item.id), isNull);
    });

    test('B站写路由端到端（假传输经装配注入）：job 与本地状态流转正确', () async {
      final AppGraph graph = await AppGraph.openInMemory(
        bilibiliTransport: FakeBiliWriteTransport(
          postResponses: <String>[biliBody(0)],
          getScript: <String>[biliBody(0, data: 1)],
        ),
        cookieSource: <String, String?>{
          'bilibili': 'SESSDATA=fake; bili_jct=fake-csrf',
        },
      );
      addTearDown(graph.close);
      final Item item = buildBiliItem();
      await graph.items.upsert(item);
      final WriteRouteResult result = await graph.writeRouter.route(
        WriteAction.likeOn,
        item,
      );
      expect(result.status, WriteRouteStatus.succeeded);
      expect((await graph.items.getById(item.id))!.likeState, StateValue.on);
      final WriteJob? job = await graph.jobs.latestForItem(item.id);
      expect(job!.status, WriteJobStatus.succeeded);
      expect(job.action, WriteAction.likeOn);
    });

    test('未注册平台（zhihu）经装配后的路由仍返回 unsupported（#45 回归口径）', () async {
      final AppGraph graph = await AppGraph.openInMemory();
      addTearDown(graph.close);
      final Item item = await buildZhihuItemForTest(graph);
      await graph.items.upsert(item);
      final WriteRouteResult result = await graph.writeRouter.route(
        WriteAction.likeOn,
        item,
      );
      expect(result.status, WriteRouteStatus.unsupported);
      expect(result.jobId, isNull);
    });
  });
}

/// 造一条知乎条目（未注册执行器平台）。
Future<Item> buildZhihuItemForTest(AppGraph graph) async {
  final DateTime now = DateTime.utc(2026, 12, 7, 12);
  return Item(
    id: 'zhihu:q-1:favorite',
    contentKey: 'zhihu:q-1',
    sourceType: SourceType.favorite,
    platform: Platform.zhihu,
    nativeId: 'q-1',
    title: '测试回答',
    url: 'https://www.zhihu.com/question/1/answer/1',
    jumpUrl: 'https://www.zhihu.com/question/1/answer/1',
    collectedAt: now,
    timeConfidence: TimeConfidence.exact,
    status: ItemStatus.available,
    favoriteState: StateValue.on,
    likeState: StateValue.unknown,
    importedAt: now,
    lastSeenAt: now,
    importBatchId: 'batch-b',
  );
}

/// 全关的写开关（测试注入）。
class _AllClosedGate implements WritePolicyGate {
  const _AllClosedGate();

  @override
  Future<bool> isWriteEnabled(Platform platform) async => false;
}
