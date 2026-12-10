/// 写执行器注册表夹具测试：注册后 B站写动作经路由派发到 BilibiliWriteExecutor。
///
/// 复用 executors 的假传输夹具（不发真实网络、不用真实账号），
/// 数据层用 #9 内存库（与 write_router_test 同一套夹具思路，不复制 schema）。
library;

import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/write/write.dart';
import 'package:flutter_test/flutter_test.dart';

import 'executors/test_fixtures.dart';
import 'test_fixtures.dart';

void main() {
  group('注册表装配', () {
    test('bilibili 已注册（Map 含该键且为 BilibiliWriteExecutor 实例）', () {
      final Map<Platform, WriteExecutor> executors = buildWriteExecutors(
        bilibiliCredentials: () async => fakeCredentials(),
        bilibiliTransport: FakeBiliWriteTransport(
          postResponses: <String>[biliBody(0)],
          getScript: <String>[biliBody(0, data: 1)],
        ),
      );
      expect(executors, contains(Platform.bilibili));
      expect(executors[Platform.bilibili], isA<BilibiliWriteExecutor>());
    });

    test('其余平台不注册：zhihu/tieba/xiaohongshu/xiaoheihe/browser 不在 Map', () {
      final Map<Platform, WriteExecutor> executors = buildWriteExecutors(
        bilibiliCredentials: () async => fakeCredentials(),
        bilibiliTransport: FakeBiliWriteTransport(),
      );
      expect(executors.keys, <Platform>[Platform.bilibili]);
      expect(executors.containsKey(Platform.zhihu), isFalse);
      expect(executors.containsKey(Platform.tieba), isFalse);
      expect(executors.containsKey(Platform.xiaohongshu), isFalse);
      expect(executors.containsKey(Platform.xiaoheihe), isFalse);
      expect(executors.containsKey(Platform.browser), isFalse);
    });
  });

  group('注册后经路由派发（夹具端到端）', () {
    test('B站 likeOn 经路由走真执行器（不再 unsupported），job/状态流转正确', () async {
      final TestStore store = await TestStore.open();
      // 点赞维度条目：likeState 原值 unknown，目标 on
      final DateTime now = DateTime.utc(2026, 12, 7, 8);
      final Item item = Item(
        id: 'bilibili:BV1wtest:like',
        contentKey: 'bilibili:BV1wtest',
        sourceType: SourceType.like,
        platform: Platform.bilibili,
        nativeId: 'BV1wtest',
        title: '测试视频',
        url: 'https://www.bilibili.com/video/BV1wtest',
        jumpUrl: 'bilibili://video/BV1wtest',
        collectedAt: now,
        timeConfidence: TimeConfidence.exact,
        status: ItemStatus.available,
        favoriteState: StateValue.unknown,
        likeState: StateValue.unknown,
        importedAt: now,
        lastSeenAt: now,
        importBatchId: 'batch-r',
        extra: <String, Object?>{'aid': '80433022'},
      );
      await store.items.upsert(item);

      // 假传输：写请求 code=0，回读 has/like data=1（执行器轮询确认）
      final FakeBiliWriteTransport transport = FakeBiliWriteTransport(
        postResponses: <String>[biliBody(0)],
        getScript: <String>[biliBody(0, data: 1)],
      );
      final WriteRouter router = WriteRouter(
        items: store.items,
        jobs: store.jobs,
        policyGate: const AllWritePolicyGate(),
        executors: buildWriteExecutors(
          bilibiliCredentials: () async => fakeCredentials(),
          bilibiliTransport: transport,
        ),
        idFactory: (_) => 'wj-reg-1',
        clock: () => DateTime.utc(2026, 12, 7, 8, 0, 0),
      );

      final WriteRouteResult result = await router.route(
        WriteAction.likeOn,
        item,
      );

      // 不再 unsupported：真执行器被调用，路由结果 succeeded
      expect(result.status, WriteRouteStatus.succeeded);
      expect(result.jobId, 'wj-reg-1');
      expect(
        transport.postRequests.single.$1,
        '/x/web-interface/archive/like',
        reason: '写请求确实发到了 BilibiliWriteExecutor 的接口',
      );
      expect(transport.postRequests.single.$2, contains('like=1'));
      // 本地状态流转：likeState 置 on（like 条目单行）
      final Item after = (await store.items.getById(item.id))!;
      expect(after.likeState, StateValue.on);
      // job 落库流转：pending → succeeded
      final WriteJob? job = await store.jobs.latestForItem(item.id);
      expect(job, isNotNull);
      expect(job!.status, WriteJobStatus.succeeded);
      expect(job.action, WriteAction.likeOn);
      expect(job.platform, Platform.bilibili);
      await store.close();
    });

    test('注册后收藏动作缺收藏夹 ID：路由层收到 failed（不再 unsupported），状态回滚', () async {
      final TestStore store = await TestStore.open();
      final (Item favorite, Item like) = await seedFavoriteLikePair(store);
      final WriteRouter router = WriteRouter(
        items: store.items,
        jobs: store.jobs,
        policyGate: const AllWritePolicyGate(),
        executors: buildWriteExecutors(
          bilibiliCredentials: () async => fakeCredentials(),
          bilibiliTransport: FakeBiliWriteTransport(),
        ),
        idFactory: (_) => 'wj-reg-2',
        clock: () => DateTime.utc(2026, 12, 7, 8, 0, 1),
      );

      final WriteRouteResult result = await router.route(
        WriteAction.favoriteOn,
        favorite,
      );

      // 执行器参数校验 failed（missing_media_id），路由层回滚为原值快照
      expect(result.status, WriteRouteStatus.failed);
      expect(result.errorCode, 'missing_media_id');
      final Item fAfter = (await store.items.getById(favorite.id))!;
      final Item lAfter = (await store.items.getById(like.id))!;
      expect(fAfter.favoriteState, StateValue.on, reason: '回滚为原值 on');
      expect(lAfter.favoriteState, StateValue.on);
      final WriteJob? job = await store.jobs.latestForItem(favorite.id);
      expect(job!.status, WriteJobStatus.failed);
      expect(job.errorCode, 'missing_media_id');
      await store.close();
    });

    test('未注册平台（知乎）仍一律 unsupported 的回归断言', () async {
      final TestStore store = await TestStore.open();
      final Item zhihuItem = await seedZhihuItem(store);
      final FakeBiliWriteTransport transport = FakeBiliWriteTransport();
      final WriteRouter router = WriteRouter(
        items: store.items,
        jobs: store.jobs,
        policyGate: const AllWritePolicyGate(),
        executors: buildWriteExecutors(
          bilibiliCredentials: () async => fakeCredentials(),
          bilibiliTransport: transport,
        ),
        idFactory: (_) => 'wj-reg-3',
        clock: () => DateTime.utc(2026, 12, 7, 8, 0, 2),
      );

      final WriteRouteResult result = await router.route(
        WriteAction.likeOn,
        zhihuItem,
      );

      expect(result.status, WriteRouteStatus.unsupported);
      expect(result.jobId, isNull, reason: '未注册不建 job');
      expect(transport.postRequests, isEmpty, reason: '不发任何请求');
      final Item after = (await store.items.getById(zhihuItem.id))!;
      expect(after.favoriteState, StateValue.on, reason: '本地状态不动');
      final WriteJob? job = await store.jobs.latestForItem(zhihuItem.id);
      expect(job, isNull);
      await store.close();
    });
  });
}
