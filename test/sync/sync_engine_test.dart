/// 同步引擎 v0.1 测试：覆盖 QA 清单八条判定路径。
///
/// 数据层用 #9 真实 SQLite 内存库（判重/游标/状态一致性打在真实行为上），
/// 平台端口用假端口回放（不发真实网络），Sleeper 注入立即返回（零等待），
/// 凭证用固定假端口（不落盘）。全部断言值来自被测代码的真实返回。
library;

import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/sync/sync.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_ports.dart';
import 'test_fixtures.dart';

const Duration kPageInterval = Duration(milliseconds: 2000);

SyncEngine _engine(
  SyncTestStore store, {
  CredentialPort? credentials,
  Sleeper? sleeper,
}) {
  return SyncEngine(
    items: store.items,
    cursors: store.cursors,
    credentials: credentials ?? FixedCredentialPort('cookie'),
    sleeper: sleeper ?? RecordingSleeper(),
  );
}

void main() {
  group('同步引擎：全流程与游标', () {
    test('全流程成功：多页入库、游标推进、页间隔执行', () async {
      final SyncTestStore store = await SyncTestStore.open();
      final RecordingSleeper sleeper = RecordingSleeper();
      final FakeSyncSourcePort port = FakeSyncSourcePort(
        script: <SyncPageResult>[
          SyncPageResult.ok(
            items: <Item>[
              buildItem(nativeId: 'BV1a'),
              buildItem(nativeId: 'BV1b'),
            ],
            hasMore: true,
            cursorValue: 'p1',
          ),
          SyncPageResult.ok(
            items: <Item>[buildItem(nativeId: 'BV1c')],
            hasMore: true,
            cursorValue: 'p2',
          ),
          SyncPageResult.ok(
            items: const <Item>[],
            hasMore: false,
            cursorValue: null,
          ),
        ],
      );
      final SyncRunResult result = await _engine(
        store,
        sleeper: sleeper,
      ).run(accountId: 'acc', cursorKey: 'fav:p1', source: port);

      expect(result.status, SyncJobStatus.succeeded);
      expect(result.stopReason, isNull);
      expect(result.pagesFetched, 3);
      expect(result.itemsUpserted, 3);
      expect(result.itemsInserted, 3);
      expect(result.itemsUpdated, 0);
      expect(result.failures, isEmpty);
      expect(result.truncated, isFalse);
      expect(result.finalCursor, 'p2');
      expect(port.cursorRequests, <String?>[null, 'p1', 'p2']);
      expect(sleeper.waits, <Duration>[kPageInterval, kPageInterval]);
      expect(await store.items.getById('bilibili:BV1a:favorite'), isNotNull);
      expect(
        await store.cursors.read('acc', 'bilibili:favorite', 'fav:p1'),
        'p2',
      );
      await store.close();
    });

    test('游标续传：第二次 run 从上次游标继续，不从头拉', () async {
      final SyncTestStore store = await SyncTestStore.open();
      final FakeSyncSourcePort port1 = FakeSyncSourcePort(
        script: <SyncPageResult>[
          SyncPageResult.ok(
            items: <Item>[
              buildItem(nativeId: 'BV1a'),
              buildItem(nativeId: 'BV1b'),
            ],
            hasMore: true,
            cursorValue: 'p1',
          ),
          SyncPageResult.ok(
            items: <Item>[buildItem(nativeId: 'BV1c')],
            hasMore: false,
            cursorValue: 'p2',
          ),
        ],
      );
      final SyncRunResult run1 = await _engine(store)
          .run(accountId: 'acc', cursorKey: 'fav:p1', source: port1);
      expect(run1.status, SyncJobStatus.succeeded);
      expect(run1.finalCursor, 'p2');
      expect(
        await store.cursors.read('acc', 'bilibili:favorite', 'fav:p1'),
        'p2',
      );

      final FakeSyncSourcePort port2 = FakeSyncSourcePort(
        script: <SyncPageResult>[
          SyncPageResult.ok(
            items: <Item>[buildItem(nativeId: 'BV1d')],
            hasMore: false,
            cursorValue: 'p3',
          ),
        ],
      );
      final SyncRunResult run2 = await _engine(store)
          .run(accountId: 'acc', cursorKey: 'fav:p1', source: port2);
      expect(run2.status, SyncJobStatus.succeeded);
      // 续传：第二批次第一次拉取就带上第一次的最终游标。
      expect(port2.cursorRequests, <String?>['p2']);
      expect(run2.finalCursor, 'p3');
      expect((await store.items.query(const ItemQuery(limit: 100))).total, 4);
      await store.close();
    });

    test('判重：同 content_key+source_type 再同步走更新，inserted/updated 计数正确', () async {
      final SyncTestStore store = await SyncTestStore.open();
      final FakeSyncSourcePort port = FakeSyncSourcePort(
        script: <SyncPageResult>[
          SyncPageResult.ok(
            items: <Item>[buildItem(nativeId: 'BV1a', title: '第一版标题')],
            hasMore: true,
            cursorValue: 'p1',
          ),
          SyncPageResult.ok(
            items: <Item>[buildItem(nativeId: 'BV1a', title: '第二版标题')],
            hasMore: false,
            cursorValue: null,
          ),
        ],
      );
      final SyncRunResult result = await _engine(store)
          .run(accountId: 'acc', cursorKey: 'fav:p1', source: port);
      expect(result.status, SyncJobStatus.succeeded);
      expect(result.itemsInserted, 1);
      expect(result.itemsUpdated, 1);
      expect(result.itemsUpserted, 2);
      final Item? stored = await store.items.getById('bilibili:BV1a:favorite');
      expect(stored?.title, '第二版标题');
      expect((await store.items.query(const ItemQuery(limit: 100))).total, 1);
      await store.close();
    });
  });

  group('同步引擎：取消与截断', () {
    test('取消在页边界生效：已入库数据保留，不再发起下一页拉取', () async {
      final SyncTestStore store = await SyncTestStore.open();
      final SyncCancellation cancellation = SyncCancellation();
      final FakeSyncSourcePort port = FakeSyncSourcePort(
        script: <SyncPageResult>[
          SyncPageResult.ok(
            items: <Item>[buildItem(nativeId: 'BV1x')],
            hasMore: true,
            cursorValue: 'p1',
          ),
          SyncPageResult.ok(
            items: const <Item>[],
            hasMore: false,
            cursorValue: 'p2',
          ),
        ],
        // 第一页拉取期间收到取消请求：第二页边界停止。
        onFetch: (int fetchIndex) {
          if (fetchIndex == 0) {
            cancellation.cancel();
          }
        },
      );
      final SyncRunResult result = await _engine(store).run(
        accountId: 'acc',
        cursorKey: 'fav:p1',
        source: port,
        cancellation: cancellation,
      );

      expect(result.status, SyncJobStatus.cancelled);
      expect(result.stopReason, 'cancel');
      expect(result.pagesFetched, 1);
      expect(result.itemsUpserted, 1);
      expect(result.finalCursor, 'p1');
      expect(result.failures, isEmpty);
      expect(port.cursorRequests, <String?>[null]);
      expect(await store.items.getById('bilibili:BV1x:favorite'), isNotNull);
      await store.close();
    });

    test('截断（条数）：满 1000 条停止，truncated=true，游标停在最后成功页', () async {
      final SyncTestStore store = await SyncTestStore.open();
      final RecordingSleeper sleeper = RecordingSleeper();
      List<Item> pageItems(String idPrefix) => List<Item>.generate(
        200,
        (int i) => buildItem(nativeId: '$idPrefix$i'),
      );
      final FakeSyncSourcePort port = FakeSyncSourcePort(
        script: <SyncPageResult>[
          for (int p = 1; p <= 5; p++)
            SyncPageResult.ok(
              items: pageItems('BV1k$p-'),
              hasMore: true,
              cursorValue: 'p$p',
            ),
        ],
      );
      final SyncRunResult result = await _engine(
        store,
        sleeper: sleeper,
      ).run(accountId: 'acc', cursorKey: 'fav:p1', source: port);

      expect(result.truncated, isTrue);
      expect(result.stopReason, 'truncated');
      expect(result.status, SyncJobStatus.succeeded);
      expect(result.itemsUpserted, 1000);
      expect(result.pagesFetched, 5);
      expect(result.finalCursor, 'p5');
      // 第 6 页从未发起；页间隔只在第 1~4 页之后执行过 4 次。
      expect(port.cursorRequests, <String?>[null, 'p1', 'p2', 'p3', 'p4']);
      expect(sleeper.waits.length, 4);
      await store.close();
    });

    test('截断（页数）：满 50 页停止', () async {
      final SyncTestStore store = await SyncTestStore.open();
      final FakeSyncSourcePort port = FakeSyncSourcePort(
        script: <SyncPageResult>[
          for (int p = 1; p <= 50; p++)
            SyncPageResult.ok(
              items: const <Item>[],
              hasMore: true,
              cursorValue: 'p$p',
            ),
        ],
      );
      final SyncRunResult result = await _engine(store)
          .run(accountId: 'acc', cursorKey: 'fav:p1', source: port);
      expect(result.truncated, isTrue);
      expect(result.stopReason, 'truncated');
      expect(result.pagesFetched, 50);
      expect(result.itemsUpserted, 0);
      expect(result.finalCursor, 'p50');
      await store.close();
    });
  });

  group('同步引擎：失败分类（引擎路径）', () {
    test('限流不自动重试：整批止损，已有产出记 partial', () async {
      final SyncTestStore store = await SyncTestStore.open();
      final RecordingSleeper sleeper = RecordingSleeper();
      final FakeSyncSourcePort port = FakeSyncSourcePort(
        script: <SyncPageResult>[
          SyncPageResult.ok(
            items: <Item>[buildItem(nativeId: 'BV1r')],
            hasMore: true,
            cursorValue: 'p1',
          ),
          SyncPageResult.fail(
            SyncErrorCategory.rateLimited,
            errorCode: '-412',
            errorMessage: '触发风控',
          ),
        ],
      );
      final SyncRunResult result = await _engine(
        store,
        sleeper: sleeper,
      ).run(accountId: 'acc', cursorKey: 'fav:p1', source: port);

      expect(result.status, SyncJobStatus.partial);
      expect(result.stopReason, 'rate_limited');
      expect(result.pagesFetched, 2);
      expect(result.itemsUpserted, 1);
      expect(result.finalCursor, 'p1');
      expect(result.failures.length, 1);
      expect(result.failures.first.page, 2);
      expect(result.failures.first.category, SyncErrorCategory.rateLimited);
      expect(result.failures.first.code, '-412');
      expect(result.failures.first.retried, isFalse);
      expect(result.failures.first.recovered, isFalse);
      // 没有退避等待，只有第 1 页之后的页间隔。
      expect(sleeper.waits, <Duration>[kPageInterval]);
      expect(await store.items.getById('bilibili:BV1r:favorite'), isNotNull);
      await store.close();
    });

    test('permission 跳过该范围：有产出记 partial，不重试', () async {
      final SyncTestStore store = await SyncTestStore.open();
      final FakeSyncSourcePort port = FakeSyncSourcePort(
        script: <SyncPageResult>[
          SyncPageResult.ok(
            items: <Item>[buildItem(nativeId: 'BV1d')],
            hasMore: true,
            cursorValue: 'p1',
          ),
          SyncPageResult.fail(
            SyncErrorCategory.permission,
            errorCode: '53013',
            errorMessage: '对方隐私未公开',
          ),
        ],
      );
      final SyncRunResult result = await _engine(store)
          .run(accountId: 'acc', cursorKey: 'fav:p1', source: port);
      expect(result.status, SyncJobStatus.partial);
      expect(result.stopReason, 'permission_skipped');
      expect(result.failures.first.category, SyncErrorCategory.permission);
      expect(result.failures.first.code, '53013');
      expect(result.finalCursor, 'p1');
      expect(await store.items.getById('bilibili:BV1d:favorite'), isNotNull);
      await store.close();
    });

    test('authExpired 中途命中：整批止损，有产出记 partial', () async {
      final SyncTestStore store = await SyncTestStore.open();
      final FakeSyncSourcePort port = FakeSyncSourcePort(
        script: <SyncPageResult>[
          SyncPageResult.ok(
            items: <Item>[buildItem(nativeId: 'BV1e')],
            hasMore: true,
            cursorValue: 'p1',
          ),
          SyncPageResult.fail(
            SyncErrorCategory.authExpired,
            errorCode: '-101',
            errorMessage: '账号未登录',
          ),
        ],
      );
      final SyncRunResult result = await _engine(store)
          .run(accountId: 'acc', cursorKey: 'fav:p1', source: port);
      expect(result.status, SyncJobStatus.partial);
      expect(result.stopReason, 'not_logged_in');
      expect(result.failures.first.category, SyncErrorCategory.authExpired);
      expect(result.finalCursor, 'p1');
      await store.close();
    });

    test('parse 整批失败：已入库数据保留，批次终态 failed', () async {
      final SyncTestStore store = await SyncTestStore.open();
      final FakeSyncSourcePort port = FakeSyncSourcePort(
        script: <SyncPageResult>[
          SyncPageResult.ok(
            items: <Item>[buildItem(nativeId: 'BV1f')],
            hasMore: true,
            cursorValue: 'p1',
          ),
          SyncPageResult.fail(
            SyncErrorCategory.parse,
            errorCode: 'pattern',
            errorMessage: '响应结构不符',
          ),
        ],
      );
      final SyncRunResult result = await _engine(store)
          .run(accountId: 'acc', cursorKey: 'fav:p1', source: port);
      expect(result.status, SyncJobStatus.failed);
      expect(result.stopReason, 'unrecoverable_page_error');
      expect(result.failures.first.category, SyncErrorCategory.parse);
      expect(result.itemsUpserted, 1);
      // 已入库数据保留（游标也保留），修复适配器后可续跑。
      expect(await store.items.getById('bilibili:BV1f:favorite'), isNotNull);
      expect(result.finalCursor, 'p1');
      await store.close();
    });

    test('unknown 分类整批失败：记入失败明细', () async {
      final SyncTestStore store = await SyncTestStore.open();
      final FakeSyncSourcePort port = FakeSyncSourcePort(
        script: <SyncPageResult>[
          SyncPageResult.fail(
            SyncErrorCategory.unknown,
            errorCode: 'API-9',
            errorMessage: '未知错误码',
          ),
        ],
      );
      final SyncRunResult result = await _engine(store)
          .run(accountId: 'acc', cursorKey: 'fav:p1', source: port);
      expect(result.status, SyncJobStatus.failed);
      expect(result.stopReason, 'unrecoverable_page_error');
      expect(result.failures.first.category, SyncErrorCategory.unknown);
      expect(result.failures.first.code, 'API-9');
      expect(result.pagesFetched, 1);
      expect(result.itemsUpserted, 0);
      await store.close();
    });

    test('无凭证整批失败：不进入页循环，按 authExpired 处理', () async {
      final SyncTestStore store = await SyncTestStore.open();
      final FakeSyncSourcePort port = FakeSyncSourcePort(
        script: <SyncPageResult>[
          SyncPageResult.ok(
            items: const <Item>[],
            hasMore: false,
            cursorValue: null,
          ),
        ],
      );
      final FixedCredentialPort credentials = FixedCredentialPort(null);
      final SyncRunResult result = await _engine(
        store,
        credentials: credentials,
      ).run(accountId: 'acc', cursorKey: 'fav:p1', source: port);
      expect(result.status, SyncJobStatus.failed);
      expect(result.stopReason, 'not_logged_in');
      expect(result.failures.length, 1);
      expect(result.failures.first.page, 0);
      expect(result.failures.first.category, SyncErrorCategory.authExpired);
      expect(result.failures.first.code, 'missing_credential');
      expect(credentials.asked, <String>['bilibili']);
      expect(port.cursorRequests, isEmpty);
      expect(result.finalCursor, isNull);
      await store.close();
    });

    test('凭证为空字符串同样按无凭证处理', () async {
      final SyncTestStore store = await SyncTestStore.open();
      final FakeSyncSourcePort port = FakeSyncSourcePort(
        script: <SyncPageResult>[
          SyncPageResult.ok(
            items: const <Item>[],
            hasMore: false,
            cursorValue: null,
          ),
        ],
      );
      final SyncRunResult result = await _engine(
        store,
        credentials: FixedCredentialPort(''),
      ).run(accountId: 'acc', cursorKey: 'fav:p1', source: port);
      expect(result.status, SyncJobStatus.failed);
      expect(result.stopReason, 'not_logged_in');
      expect(port.cursorRequests, isEmpty);
      await store.close();
    });
  });

  group('同步引擎：限流退避', () {
    test('network 退避后重试成功：失败页标记 recovered，不拉低终态', () async {
      final SyncTestStore store = await SyncTestStore.open();
      final RecordingSleeper sleeper = RecordingSleeper();
      final FakeSyncSourcePort port = FakeSyncSourcePort(
        script: <SyncPageResult>[
          SyncPageResult.fail(
            SyncErrorCategory.network,
            errorCode: 'TIMEOUT',
            errorMessage: '请求超时',
            retryable: true,
          ),
          SyncPageResult.ok(
            items: <Item>[
              buildItem(nativeId: 'BV1g'),
              buildItem(nativeId: 'BV1h'),
            ],
            hasMore: true,
            cursorValue: 'p1',
          ),
          SyncPageResult.fail(
            SyncErrorCategory.network,
            errorCode: 'CONN',
            errorMessage: '连接失败',
            retryable: true,
          ),
          SyncPageResult.ok(
            items: <Item>[
              buildItem(nativeId: 'BV1i'),
              buildItem(nativeId: 'BV1j'),
            ],
            hasMore: false,
            cursorValue: 'p2',
          ),
        ],
      );
      final SyncRunResult result = await _engine(
        store,
        sleeper: sleeper,
      ).run(accountId: 'acc', cursorKey: 'fav:p1', source: port);

      expect(result.status, SyncJobStatus.succeeded);
      expect(result.stopReason, isNull);
      expect(result.pagesFetched, 4);
      expect(result.itemsUpserted, 4);
      expect(result.finalCursor, 'p2');
      expect(result.failures.length, 2);
      expect(result.failures[0].page, 1);
      expect(result.failures[0].category, SyncErrorCategory.network);
      expect(result.failures[0].retried, isTrue);
      expect(result.failures[0].recovered, isTrue);
      expect(result.failures[1].page, 3);
      expect(result.failures[1].recovered, isTrue);
      // 退避序列：30s（第 1 页）→ 页间隔 2s → 30s（第 3 页）。
      expect(sleeper.waits, <Duration>[
        const Duration(seconds: 30),
        kPageInterval,
        const Duration(seconds: 30),
      ]);
      await store.close();
    });

    test('network 重试耗尽（30s→2min 两次后仍失败）：整批 failed，游标不推进', () async {
      final SyncTestStore store = await SyncTestStore.open();
      final RecordingSleeper sleeper = RecordingSleeper();
      final FakeSyncSourcePort port = FakeSyncSourcePort(
        script: <SyncPageResult>[
          SyncPageResult.fail(
            SyncErrorCategory.network,
            errorCode: 'TIMEOUT',
            errorMessage: '请求超时',
            retryable: true,
          ),
          SyncPageResult.fail(
            SyncErrorCategory.network,
            errorCode: 'TIMEOUT',
            errorMessage: '请求超时',
            retryable: true,
          ),
          SyncPageResult.fail(
            SyncErrorCategory.network,
            errorCode: 'TIMEOUT',
            errorMessage: '请求超时',
            retryable: true,
          ),
        ],
      );
      final SyncRunResult result = await _engine(
        store,
        sleeper: sleeper,
      ).run(accountId: 'acc', cursorKey: 'fav:p1', source: port);

      expect(result.status, SyncJobStatus.failed);
      expect(result.stopReason, 'retry_exhausted');
      expect(result.pagesFetched, 3);
      expect(result.itemsUpserted, 0);
      expect(result.finalCursor, isNull);
      expect(result.failures.length, 3);
      for (final SyncPageFailure failure in result.failures) {
        expect(failure.retried, isTrue);
        expect(failure.recovered, isFalse);
      }
      // 恰好退避两次：30s → 2min；第三次失败不再重试。
      expect(sleeper.waits, <Duration>[
        const Duration(seconds: 30),
        const Duration(minutes: 2),
      ]);
      // 重试同一游标（三次拉取都从头）。
      expect(port.cursorRequests, <String?>[null, null, null]);
      await store.close();
    });
  });

  group('同步引擎：状态一致性（arch 5.5）', () {
    test('同 content_key 双来源：后到状态经 updateStates 同步全部行', () async {
      final SyncTestStore store = await SyncTestStore.open();
      // 库内已有同内容的点赞行：点赞状态 on、收藏状态 unknown。
      await store.items.upsert(
        buildItem(
          nativeId: 'BV1s',
          sourceType: SourceType.like,
          favoriteState: StateValue.unknown,
          likeState: StateValue.on,
        ),
      );
      final FakeSyncSourcePort port = FakeSyncSourcePort(
        script: <SyncPageResult>[
          SyncPageResult.ok(
            items: <Item>[buildItem(nativeId: 'BV1s')],
            hasMore: false,
            cursorValue: null,
          ),
        ],
      );
      final SyncRunResult result = await _engine(store)
          .run(accountId: 'acc', cursorKey: 'fav:p1', source: port);
      expect(result.status, SyncJobStatus.succeeded);

      final Item favoriteRow = (await store.items.getByContentKeyAll(
        'bilibili:BV1s',
      )).first;
      final Item? likeRow = await store.items.getById('bilibili:BV1s:like');
      // 收藏行：favorite=on（平台事实），like 跟随库内已知 on（不允许一条 on 一条 off）。
      expect(favoriteRow.favoriteState, StateValue.on);
      expect(favoriteRow.likeState, StateValue.on);
      // 点赞行：like=on 保持，favorite 跟随为 on。
      expect(likeRow?.likeState, StateValue.on);
      expect(likeRow?.favoriteState, StateValue.on);
      await store.close();
    });

    test('unknown 不覆盖库内已知值（同内容另一来源行的已知 like=off 保持）', () async {
      final SyncTestStore store = await SyncTestStore.open();
      // 库内已有同内容的点赞行：like=off（已知），favorite unknown。
      await store.items.upsert(
        buildItem(
          nativeId: 'BV1m',
          sourceType: SourceType.like,
          favoriteState: StateValue.unknown,
          likeState: StateValue.off,
        ),
      );
      // 同步页带来收藏行：favorite=on，like 平台没给（unknown）。
      final FakeSyncSourcePort port = FakeSyncSourcePort(
        script: <SyncPageResult>[
          SyncPageResult.ok(
            items: <Item>[buildItem(nativeId: 'BV1m')],
            hasMore: false,
            cursorValue: null,
          ),
        ],
      );
      final SyncRunResult result = await _engine(store)
          .run(accountId: 'acc', cursorKey: 'fav:p1', source: port);
      expect(result.status, SyncJobStatus.succeeded);

      final Item? favoriteRow = await store.items.getById(
        'bilibili:BV1m:favorite',
      );
      // 不合并的话 upsert 可变列会把 like_state 写回 unknown——必须保持库内已知 off。
      expect(favoriteRow?.favoriteState, StateValue.on);
      expect(favoriteRow?.likeState, StateValue.off);
      final Item? likeRow = await store.items.getById('bilibili:BV1m:like');
      expect(likeRow?.likeState, StateValue.off);
      expect(likeRow?.favoriteState, StateValue.on);
      await store.close();
    });

    test('全新条目 unknown 保持 unknown，不虚构状态', () async {
      final SyncTestStore store = await SyncTestStore.open();
      final FakeSyncSourcePort port = FakeSyncSourcePort(
        script: <SyncPageResult>[
          SyncPageResult.ok(
            items: <Item>[
              buildItem(nativeId: 'BV1n', likeState: StateValue.unknown),
            ],
            hasMore: false,
            cursorValue: null,
          ),
        ],
      );
      final SyncRunResult result = await _engine(store)
          .run(accountId: 'acc', cursorKey: 'fav:p1', source: port);
      expect(result.status, SyncJobStatus.succeeded);
      final Item? row = await store.items.getById('bilibili:BV1n:favorite');
      expect(row?.favoriteState, StateValue.on);
      expect(row?.likeState, StateValue.unknown);
      await store.close();
    });
  });

  group('纯函数：退避、重试判定与分类映射', () {
    test('backoffDelayFor：30s → 2min → 10min，越界取边界档', () {
      expect(backoffDelayFor(0), const Duration(seconds: 30));
      expect(backoffDelayFor(1), const Duration(minutes: 2));
      expect(backoffDelayFor(2), const Duration(minutes: 10));
      expect(backoffDelayFor(5), const Duration(minutes: 10));
      expect(backoffDelayFor(-1), const Duration(seconds: 30));
    });

    test('shouldRetry：只有 network 且未超 2 次才重试', () {
      expect(shouldRetry(0, true), isTrue);
      expect(shouldRetry(1, true), isTrue);
      expect(shouldRetry(2, true), isFalse);
      expect(shouldRetry(0, false), isFalse);
    });

    test('isRetryableCategory：仅 network 可重试', () {
      expect(isRetryableCategory(SyncErrorCategory.network), isTrue);
      for (final SyncErrorCategory category in SyncErrorCategory.values) {
        if (category == SyncErrorCategory.network) {
          continue;
        }
        expect(isRetryableCategory(category), isFalse, reason: category.name);
      }
    });

    test('mapCategory：适配器错误名到同步六分类的映射', () {
      expect(mapCategory('notLoggedIn'), SyncErrorCategory.authExpired);
      expect(mapCategory('rateLimited'), SyncErrorCategory.rateLimited);
      expect(mapCategory('riskControl'), SyncErrorCategory.rateLimited);
      expect(mapCategory('network'), SyncErrorCategory.network);
      expect(mapCategory('privacyHidden'), SyncErrorCategory.permission);
      expect(mapCategory('hide'), SyncErrorCategory.permission);
      expect(mapCategory('parse'), SyncErrorCategory.parse);
      expect(mapCategory('unsupported'), SyncErrorCategory.unknown);
      expect(mapCategory('apiError'), SyncErrorCategory.unknown);
      expect(mapCategory('unknown'), SyncErrorCategory.unknown);
      expect(mapCategory('其他任意串'), SyncErrorCategory.unknown);
    });

    test('pageIntervalFor：负值钳到零', () {
      expect(pageIntervalFor(2000), const Duration(milliseconds: 2000));
      expect(pageIntervalFor(-5), Duration.zero);
    });

    test('退避常量与 arch 5.4 一致', () {
      expect(kSyncBackoffSequence, <Duration>[
        const Duration(seconds: 30),
        const Duration(minutes: 2),
        const Duration(minutes: 10),
      ]);
      expect(kSyncMaxBackoffRetries, 2);
      expect(kSyncMaxItemsPerRun, 1000);
      expect(kSyncMaxPagesPerRun, 50);
    });
  });
}
