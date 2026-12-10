/// 写操作路由夹具测试：假执行器 + #9 内存数据层，不发真实网络、不用真实账号。
///
/// 按「输入形态 × 分类」覆盖：成功、失败（回滚）、unknown（不自动重试 + 回读两分支）、
/// 不支持（未注册执行器 + 执行器报 unsupported 两形态）、开关关闭、防抖合并。
/// WriteJob 落库走 #9 既有表结构（SqliteWriteJobRepository），字段与 arch/schema.sql 一致。
library;

import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/write/write.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_fixtures.dart';

void main() {
  group('成功路径（乐观更新 → pending → 请求 → succeeded）', () {
    test('成功：同 content_key 全行更新目标态，job 落库 succeeded', () async {
      final TestStore store = await TestStore.open();
      final (Item favorite, Item like) = await seedFavoriteLikePair(store);
      final ScriptedExecutor executor = ScriptedExecutor();
      final WriteRouter router = WriteRouter(
        items: store.items,
        jobs: store.jobs,
        policyGate: const AllWritePolicyGate(),
        executors: <Platform, WriteExecutor>{Platform.bilibili: executor},
        idFactory: (_) => 'wj-1',
        clock: () => DateTime.utc(2026, 12, 7, 8, 0, 0),
      );

      final WriteRouteResult result = await router.route(
        WriteAction.favoriteOff,
        favorite,
      );

      expect(result.isSucceeded, isTrue);
      expect(result.jobId, 'wj-1');
      expect(executor.requestCount, 1, reason: '只发一次请求（arch 6.3）');
      // 同 content_key 的收藏与点赞两行 favoriteState 都更新为 off
      final Item fAfter = (await store.items.getById(favorite.id))!;
      final Item lAfter = (await store.items.getById(like.id))!;
      expect(fAfter.favoriteState, StateValue.off);
      expect(lAfter.favoriteState, StateValue.off);
      // likeState 维度不受影响
      expect(fAfter.likeState, StateValue.unknown);
      // job 状态落库
      final WriteJob? job = await store.jobs.latestForItem(favorite.id);
      expect(job, isNotNull);
      expect(job!.status, WriteJobStatus.succeeded);
      expect(job.action, WriteAction.favoriteOff);
      expect(job.platform, Platform.bilibili);
      expect(job.contentKey, favorite.contentKey);
      expect(job.finishedAt, isNotNull);
      await store.close();
    });

    test('乐观更新先于请求发生（pending 先落库再执行）', () async {
      final TestStore store = await TestStore.open();
      final (Item favorite, _) = await seedFavoriteLikePair(store);
      // 执行器在请求时检查库内状态，验证乐观更新已生效
      final StateValueTracker tracker = StateValueTracker(store);
      final WriteRouter router = WriteRouter(
        items: store.items,
        jobs: store.jobs,
        policyGate: const AllWritePolicyGate(),
        executors: <Platform, WriteExecutor>{
          Platform.bilibili: _InspectingExecutor(
            onExecute: tracker.capture,
            result: const WriteExecutionResult.succeeded(),
          ),
        },
        idFactory: (_) => 'wj-opt',
        clock: () => DateTime.utc(2026, 12, 7, 8, 0, 1),
      );

      await router.route(WriteAction.favoriteOff, favorite);
      expect(tracker.seen, StateValue.off, reason: '请求发出前乐观更新已生效');
      await store.close();
    });
  });

  group('失败路径（回滚）', () {
    test('明确失败：job=failed 带错误码，本地状态回滚为原值', () async {
      final TestStore store = await TestStore.open();
      final (Item favorite, Item like) = await seedFavoriteLikePair(store);
      final WriteRouter router = WriteRouter(
        items: store.items,
        jobs: store.jobs,
        policyGate: const AllWritePolicyGate(),
        executors: <Platform, WriteExecutor>{
          Platform.bilibili: ScriptedExecutor(
            script: <WriteExecutionResult>[
              const WriteExecutionResult.failed(
                errorCode: '-101',
                message: '账号未登录',
              ),
            ],
          ),
        },
        idFactory: (_) => 'wj-f',
        clock: () => DateTime.utc(2026, 12, 7, 8, 0, 2),
      );

      final WriteRouteResult result = await router.route(
        WriteAction.favoriteOff,
        favorite,
      );

      expect(result.status, WriteRouteStatus.failed);
      expect(result.errorCode, '-101');
      // 本地回滚为点击前的真实原状态 on
      final Item fAfter = (await store.items.getById(favorite.id))!;
      final Item lAfter = (await store.items.getById(like.id))!;
      expect(fAfter.favoriteState, StateValue.on);
      expect(lAfter.favoriteState, StateValue.on);
      final WriteJob? job = await store.jobs.latestForItem(favorite.id);
      expect(job!.status, WriteJobStatus.failed);
      expect(job.errorCode, '-101');
      await store.close();
    });
  });

  group('unknown 路径（不自动重试，只回读）', () {
    test('unknown 且回读确认 → succeeded 并盖 readbackAt', () async {
      final TestStore store = await TestStore.open();
      final (Item favorite, _) = await seedFavoriteLikePair(store);
      final WriteRouter router = WriteRouter(
        items: store.items,
        jobs: store.jobs,
        policyGate: const AllWritePolicyGate(),
        executors: <Platform, WriteExecutor>{
          Platform.bilibili: ScriptedExecutor(
            script: <WriteExecutionResult>[
              const WriteExecutionResult.unknown(errorCode: 'timeout'),
            ],
          ),
        },
        readback: (Item item, WriteAction action) async => StateValue.off,
        idFactory: (_) => 'wj-u1',
        clock: () => DateTime.utc(2026, 12, 7, 8, 0, 3),
      );

      final WriteRouteResult result = await router.route(
        WriteAction.favoriteOff,
        favorite,
      );

      expect(result.isSucceeded, isTrue, reason: '回读确认 off → 最终 succeeded');
      final WriteJob? job = await store.jobs.latestForItem(favorite.id);
      expect(job!.status, WriteJobStatus.succeeded);
      expect(job.readbackAt, isNotNull);
      final Item fAfter = (await store.items.getById(favorite.id))!;
      expect(fAfter.favoriteState, StateValue.off);
      await store.close();
    });

    test('unknown 且回读不到 → 保持 unknown 盖 readbackAt，不自动重试', () async {
      final TestStore store = await TestStore.open();
      final (Item favorite, _) = await seedFavoriteLikePair(store);
      final WriteRouter router = WriteRouter(
        items: store.items,
        jobs: store.jobs,
        policyGate: const AllWritePolicyGate(),
        executors: <Platform, WriteExecutor>{
          Platform.bilibili: ScriptedExecutor(
            script: <WriteExecutionResult>[
              const WriteExecutionResult.unknown(errorCode: 'timeout'),
            ],
          ),
        },
        readback: (Item item, WriteAction action) async => null,
        idFactory: (_) => 'wj-u2',
        clock: () => DateTime.utc(2026, 12, 7, 8, 0, 4),
      );

      final WriteRouteResult result = await router.route(
        WriteAction.favoriteOff,
        favorite,
      );

      expect(result.status, WriteRouteStatus.unknown);
      final WriteJob? job = await store.jobs.latestForItem(favorite.id);
      expect(job!.status, WriteJobStatus.unknown);
      expect(job.readbackAt, isNotNull);
      // 本地回滚，不假装成功
      final Item fAfter = (await store.items.getById(favorite.id))!;
      expect(fAfter.favoriteState, StateValue.on);
      // unknown 任务出现在待处理列表（P-24「操作待确认」数据源）
      final List<WriteJob> pending = await store.jobs.pendingOrUnknown();
      expect(pending.map((WriteJob j) => j.id), contains('wj-u2'));
      await store.close();
    });

    test('rerouteUnknown：回读确认 → succeeded；再读不到 → 保持 unknown', () async {
      final TestStore store = await TestStore.open();
      final (Item favorite, _) = await seedFavoriteLikePair(store);
      final StateValueTracker2 tracker = StateValueTracker2();
      final DateTime fakeNowStart = DateTime.utc(2026, 12, 7, 8, 0, 5);
      final DateTime fakeNow = fakeNowStart;
      final SeqGen seqGen = SeqGen();
      final WriteRouter router = WriteRouter(
        items: store.items,
        jobs: store.jobs,
        policyGate: const AllWritePolicyGate(),
        executors: <Platform, WriteExecutor>{
          Platform.bilibili: ScriptedExecutor(
            script: <WriteExecutionResult>[
              const WriteExecutionResult.unknown(errorCode: 'timeout'),
              const WriteExecutionResult.unknown(errorCode: 'timeout'),
            ],
          ),
        },
        readback: (Item item, WriteAction action) async => tracker.answer,
        idFactory: (_) => 'wj-u3-${seqGen.next()}',
        clock: () => fakeNow,
      );

      // 第一次路由：unknown 且回读不到 → job 标 unknown
      final WriteRouteResult first = await router.route(
        WriteAction.favoriteOff,
        favorite,
      );
      expect(first.status, WriteRouteStatus.unknown);

      // 人工重新检查：回读确认 → succeeded
      tracker.answer = StateValue.off;
      final WriteRouteResult rerun = await router.rerouteUnknown(
        favorite,
        WriteAction.favoriteOff,
      );
      expect(rerun.isSucceeded, isTrue);
      final WriteJob? job1 = await store.jobs.latestForItem(favorite.id);
      expect(job1!.status, WriteJobStatus.succeeded);
      final Item fAfter = (await store.items.getById(favorite.id))!;
      expect(fAfter.favoriteState, StateValue.off);
      await store.close();
    });

    test('rerouteUnknown：回读仍读不到 → 保持 unknown 且盖 readbackAt', () async {
      final TestStore store = await TestStore.open();
      final (Item favorite, _) = await seedFavoriteLikePair(store);
      final WriteRouter router = WriteRouter(
        items: store.items,
        jobs: store.jobs,
        policyGate: const AllWritePolicyGate(),
        executors: <Platform, WriteExecutor>{
          Platform.bilibili: ScriptedExecutor(
            script: <WriteExecutionResult>[
              const WriteExecutionResult.unknown(errorCode: 'timeout'),
            ],
          ),
        },
        readback: (Item item, WriteAction action) async => null,
        idFactory: (_) => 'wj-u4',
        clock: () => DateTime.utc(2026, 12, 7, 8, 0, 6),
      );

      await router.route(WriteAction.favoriteOff, favorite);
      final WriteRouteResult rerun = await router.rerouteUnknown(
        favorite,
        WriteAction.favoriteOff,
      );
      expect(rerun.status, WriteRouteStatus.unknown);
      final WriteJob? job2 = await store.jobs.latestForItem(favorite.id);
      expect(job2!.status, WriteJobStatus.unknown);
      expect(job2.readbackAt, isNotNull);
      await store.close();
    });
  });

  group('不支持路径（不伪装能力）', () {
    test('未注册执行器的平台 → unsupported，不发请求、不建 job、不动状态', () async {
      final TestStore store = await TestStore.open();
      final Item zhihu = await seedZhihuItem(store);
      final ScriptedExecutor bilibiliExecutor = ScriptedExecutor();
      final WriteRouter router = WriteRouter(
        items: store.items,
        jobs: store.jobs,
        policyGate: const AllWritePolicyGate(),
        executors: <Platform, WriteExecutor>{
          Platform.bilibili: bilibiliExecutor,
        },
        idFactory: (_) => 'wj-x1',
        clock: () => DateTime.utc(2026, 12, 7, 8, 0, 7),
      );

      final WriteRouteResult result = await router.route(
        WriteAction.likeOn,
        zhihu,
      );

      expect(result.status, WriteRouteStatus.unsupported);
      expect(result.jobId, isNull);
      expect(bilibiliExecutor.requestCount, 0, reason: '其他平台的执行器不被调用');
      final Item after = (await store.items.getById(zhihu.id))!;
      expect(after.likeState, StateValue.unknown, reason: '本地状态不动');
      final WriteJob? job = await store.jobs.latestForItem(zhihu.id);
      expect(job, isNull, reason: '不发请求也不建 job');
      await store.close();
    });

    test(
      '执行器报 unsupported → 透传为 unsupported，job 记 failed(unsupported)，状态回滚',
      () async {
        final TestStore store = await TestStore.open();
        final (Item favorite, _) = await seedFavoriteLikePair(store);
        final WriteRouter router = WriteRouter(
          items: store.items,
          jobs: store.jobs,
          policyGate: const AllWritePolicyGate(),
          executors: <Platform, WriteExecutor>{
            Platform.bilibili: ScriptedExecutor(
              script: <WriteExecutionResult>[
                const WriteExecutionResult.unsupported(message: '平台不支持该写动作'),
              ],
            ),
          },
          idFactory: (_) => 'wj-x2',
          clock: () => DateTime.utc(2026, 12, 7, 8, 0, 8),
        );

        final WriteRouteResult result = await router.route(
          WriteAction.likeOn,
          favorite,
        );

        expect(result.status, WriteRouteStatus.unsupported);
        expect(result.errorCode, 'unsupported');
        final WriteJob? job = await store.jobs.latestForItem(favorite.id);
        expect(job!.status, WriteJobStatus.failed, reason: '明确不可写，不是 unknown');
        expect(job.errorCode, 'unsupported');
        final Item after = (await store.items.getById(favorite.id))!;
        expect(after.likeState, StateValue.unknown, reason: '回滚为原值');
        await store.close();
      },
    );
  });

  group('D9 开关（可注入）', () {
    test('开关关闭：不发请求、不建 job、直接返回 disabled', () async {
      final TestStore store = await TestStore.open();
      final (Item favorite, _) = await seedFavoriteLikePair(store);
      final ScriptedExecutor executor = ScriptedExecutor();
      final WriteRouter router = WriteRouter(
        items: store.items,
        jobs: store.jobs,
        policyGate: MapWritePolicyGate(
          enabled: <Platform, bool>{Platform.bilibili: false},
        ),
        executors: <Platform, WriteExecutor>{Platform.bilibili: executor},
        idFactory: (_) => 'wj-d1',
        clock: () => DateTime.utc(2026, 12, 7, 8, 0, 9),
      );

      final WriteRouteResult result = await router.route(
        WriteAction.favoriteOn,
        favorite,
      );

      expect(result.status, WriteRouteStatus.disabled);
      expect(result.jobId, isNull);
      expect(executor.requestCount, 0);
      final WriteJob? job = await store.jobs.latestForItem(favorite.id);
      expect(job, isNull);
      // 本地状态也不动（按钮本应隐藏，这里是兜底）
      final Item after = (await store.items.getById(favorite.id))!;
      expect(after.favoriteState, StateValue.on);
      await store.close();
    });

    test('默认策略（AllWritePolicyGate）全部平台放行', () async {
      const AllWritePolicyGate gate = AllWritePolicyGate();
      for (final Platform p in Platform.values) {
        expect(await gate.isWriteEnabled(p), isTrue, reason: 'D9 默认全开');
      }
    });
  });

  group('防抖（arch 6.3：3 秒内同 item+action 合并）', () {
    test('3 秒内重复点击 → debounced，第二次不发请求', () async {
      final TestStore store = await TestStore.open();
      final (Item favorite, _) = await seedFavoriteLikePair(store);
      final ScriptedExecutor executor = ScriptedExecutor();
      DateTime fakeNow = DateTime.utc(2026, 12, 7, 8, 0, 10);
      final WriteRouter router = WriteRouter(
        items: store.items,
        jobs: store.jobs,
        policyGate: const AllWritePolicyGate(),
        executors: <Platform, WriteExecutor>{Platform.bilibili: executor},
        idFactory: (_) => 'wj-b${executor.requestCount}',
        clock: () => fakeNow,
      );

      final WriteRouteResult first = await router.route(
        WriteAction.likeOn,
        favorite,
      );
      expect(first.isSucceeded, isTrue);
      final int requestsAfterFirst = executor.requestCount;

      fakeNow = DateTime.utc(2026, 12, 7, 8, 0, 11); // +1 秒
      final WriteRouteResult second = await router.route(
        WriteAction.likeOn,
        favorite,
      );
      expect(second.status, WriteRouteStatus.debounced);
      expect(second.jobId, first.jobId);
      expect(executor.requestCount, requestsAfterFirst, reason: '合并为一次，不再发请求');
      await store.close();
    });

    test('超过 3 秒的重复点击正常路由', () async {
      final TestStore store = await TestStore.open();
      final (Item favorite, _) = await seedFavoriteLikePair(store);
      final ScriptedExecutor executor = ScriptedExecutor();
      DateTime fakeNow = DateTime.utc(2026, 12, 7, 8, 0, 12);
      final WriteRouter router = WriteRouter(
        items: store.items,
        jobs: store.jobs,
        policyGate: const AllWritePolicyGate(),
        executors: <Platform, WriteExecutor>{Platform.bilibili: executor},
        idFactory: (_) => 'wj-c${executor.requestCount}',
        clock: () => fakeNow,
      );

      await router.route(WriteAction.likeOn, favorite);
      fakeNow = DateTime.utc(2026, 12, 7, 8, 0, 16); // +4 秒，出窗口
      final WriteRouteResult second = await router.route(
        WriteAction.likeOff,
        favorite,
      );
      expect(second.isSucceeded, isTrue);
      expect(executor.requestCount, 2);
      await store.close();
    });
  });
}

/// 在执行时检查库内状态的假执行器（乐观更新时序验证用）。
class _InspectingExecutor implements WriteExecutor {
  _InspectingExecutor({required this.onExecute, required this.result});

  final Future<void> Function(Item item) onExecute;
  final WriteExecutionResult result;

  @override
  Future<WriteExecutionResult> execute(WriteAction action, Item item) async {
    await onExecute(item);
    return result;
  }
}

/// 记录执行时刻某条目的 favoriteState（时序验证用）。
class StateValueTracker {
  StateValueTracker(this._store);

  final TestStore _store;
  StateValue? seen;

  Future<void> capture(Item item) async {
    final Item current = (await _store.items.getById(item.id))!;
    seen = current.favoriteState;
  }
}

/// 可变的回读答案容器（闭包捕获 final 变量场景用）。
class StateValueTracker2 {
  /// 当前回读答案。
  StateValue? answer;
}

/// 线程无关的自增序号（闭包捕获 final 变量场景用）。
class SeqGen {
  int _n = 0;

  /// 取下一个序号。
  int next() => _n++;
}
