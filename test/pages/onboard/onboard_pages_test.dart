/// 接入与同步域六页的 widget 测试：状态覆盖与关键交互。
///
/// 文案从 copy/ui-strings.json 真实载入（[loadOnboardCopy]），不复制字面量；
/// 同步进度/结果用真实 [SyncEngine] + 假端口回放，数字来自引擎而非编造。
library;

import 'dart:async';

import 'package:bookmark_hub/app/copy_bundle.dart';
import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/pages/onboard/onboard.dart';
import 'package:bookmark_hub/sync/sync.dart';
import 'package:bookmark_hub/ui/cmp_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../sync/fake_ports.dart';
import '../../sync/test_fixtures.dart';
import 'copy_fixture.dart';

final OnboardCopy _copy = loadOnboardCopy();

Widget _host(Widget child, {bool dark = false, CmpDensityKind? density}) =>
    MaterialApp(
      theme: dark ? buildCmpDarkTheme() : buildCmpLightTheme(),
      home: Scaffold(
        body: density == null
            ? child
            : CmpDensityScope(kind: density, child: child),
      ),
    );

OnboardAccount _account(
  Platform platform, {
  OnboardAccountStatus status = OnboardAccountStatus.disconnected,
  String name = '',
  String credentialKeyName = '',
  String avatarUrl = '',
  DateTime? lastSyncAt,
  bool writeAllowed = true,
}) => OnboardAccount(
  platform: platform,
  status: status,
  displayName: name,
  credentialKeyName: credentialKeyName,
  avatarUrl: avatarUrl,
  lastSyncAt: lastSyncAt,
  writeAllowed: writeAllowed,
);

void main() {
  test('文案库里本域用到的 key 全部存在', () {
    final List<String> keys = <String>[
      'guide.hero.title',
      'guide.hero.desc',
      'guide.offline_bookmark_first',
      'guide.offline_bookmark_desc',
      'guide.detect_fallback',
      'guide.detect_fallback_desc',
      'guide.bookmark_source_file',
      'offline.onboarding',
      'fail.detect_no_bookmark',
      'guide.skip_note',
      'guide.bookmark_file_hint',
      'status.research_reason',
      'status.android_only_reason',
      'fail.auth_expired',
      'fail.limit',
      'fail.limit_note',
      'fail.partial',
      'fail.partial.result',
      'fail.details_summary',
      'fail.detail_row',
      'fail.reason_timeout',
      'fail.reason_auth',
      'fail.reason_gone',
      'fail.truncated',
      'guide.security_note',
      'dialog.logout.title',
      'dialog.logout.body',
      'dialog.logout.cancel',
      'toast.failures_copied',
    ];
    for (final String key in keys) {
      expect(_copy.keys, contains(key), reason: '缺文案 key：$key');
    }
  });

  group('P-01 首次引导', () {
    testWidgets('默认态：标题、说明与两个入口', (WidgetTester tester) async {
      await tester.pumpWidget(_host(P01GuidePage(copy: _copy)));
      expect(find.text(_copy.text('guide.hero.title')), findsOneWidget);
      expect(find.text(_copy.text('btn.connect')), findsOneWidget);
      expect(find.text(_copy.text('btn.import_bookmarks')), findsOneWidget);
      expect(find.text(_copy.text('btn.skip')), findsOneWidget);
    });

    testWidgets('已跳过：不再显示跳过按钮', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(P01GuidePage(copy: _copy, firstRunDone: true)),
      );
      expect(find.text(_copy.text('btn.skip')), findsNothing);
      expect(find.text(_copy.text('guide.hero.title')), findsOneWidget);
    });

    testWidgets('离线：横幅提示且平台入口置灰、书签入口保留', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          P01GuidePage(
            copy: _copy,
            connectivity: false,
            onImportBookmarks: () {},
          ),
        ),
      );
      expect(find.text(_copy.text('offline.onboarding')), findsOneWidget);
      final CmpButton connect = tester.widget<CmpButton>(
        find.widgetWithText(CmpButton, _copy.text('btn.connect')),
      );
      expect(connect.onPressed, isNull);
      final CmpButton bookmarks = tester.widget<CmpButton>(
        find.widgetWithText(CmpButton, _copy.text('btn.import_bookmarks')),
      );
      expect(bookmarks.onPressed, isNotNull);
    });

    testWidgets('探测失败：横幅与导入 HTML 主入口', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          P01GuidePage(
            copy: _copy,
            bookmark: const OnboardBookmarkCard(
              state: OnboardBookmarkState.detectFailed,
            ),
          ),
        ),
      );
      expect(find.text(_copy.text('fail.detect_no_bookmark')), findsOneWidget);
      expect(
        find.text(_copy.text('guide.bookmark_source_file')),
        findsOneWidget,
      );
    });

    testWidgets('已有条目：本页不出现（入口规则）', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(P01GuidePage(copy: _copy, libraryItemCount: 3)),
      );
      expect(find.byType(P01GuidePage), findsOneWidget);
      expect(find.text(_copy.text('guide.hero.title')), findsNothing);
    });
  });

  group('P-02 平台总览', () {
    testWidgets('默认：六张来源卡（五平台 + 书签）', (WidgetTester tester) async {
      final List<OnboardAccount> accounts = <OnboardAccount>[
        _account(
          Platform.bilibili,
          name: '阿B',
          lastSyncAt: DateTime(2026, 12, 7, 9, 30),
          status: OnboardAccountStatus.connected,
        ),
        _account(Platform.zhihu),
        _account(Platform.tieba),
        _account(
          Platform.xiaohongshu,
          status: OnboardAccountStatus.androidOnly,
        ),
        _account(Platform.xiaoheihe, status: OnboardAccountStatus.research),
      ];
      await tester.pumpWidget(
        _host(P02PlatformOverviewPage(copy: _copy, accounts: accounts)),
      );
      expect(find.byType(CmpSourceCard), findsNWidgets(6));
      expect(find.text(_copy.text('status.research_reason')), findsOneWidget);
      expect(
        find.text(_copy.text('status.android_only_reason')),
        findsOneWidget,
      );
      expect(find.text(_copy.text('guide.xhs_note')), findsOneWidget);
    });

    testWidgets('凭证过期：错误横幅带重新登录并回调', (WidgetTester tester) async {
      OnboardAccount? asked;
      final List<OnboardAccount> accounts = <OnboardAccount>[
        _account(Platform.bilibili, status: OnboardAccountStatus.expired),
      ];
      await tester.pumpWidget(
        _host(
          P02PlatformOverviewPage(
            copy: _copy,
            accounts: accounts,
            onRelogin: (OnboardAccount a) => asked = a,
          ),
        ),
      );
      // 横幅与过期卡片的副标题都是这句，两处都在。
      expect(find.text(_copy.text('fail.auth_expired')), findsNWidgets(2));
      await tester.tap(find.text(_copy.text('btn.relogin')));
      expect(asked?.platform, Platform.bilibili);
    });

    testWidgets('离线：横幅提示且平台卡不可点', (WidgetTester tester) async {
      final List<OnboardAccount> accounts = <OnboardAccount>[
        _account(Platform.bilibili),
      ];
      await tester.pumpWidget(
        _host(
          P02PlatformOverviewPage(
            copy: _copy,
            accounts: accounts,
            connectivity: false,
          ),
        ),
      );
      expect(find.text(_copy.text('offline.overview')), findsOneWidget);
      final CmpSourceCard card = tester.widget<CmpSourceCard>(
        find.byType(CmpSourceCard).first,
      );
      expect(card.onOpen, isNull);
    });

    testWidgets('空态：没有任何来源接入时显示「只接一个来源也能用」注记', (WidgetTester tester) async {
      // S1（#58 走查 3 节）：空态注记已实现，本卡补页面测试断言。
      await tester.pumpWidget(
        _host(
          P02PlatformOverviewPage(
            copy: _copy,
            accounts: <OnboardAccount>[_account(Platform.bilibili)],
          ),
        ),
      );
      expect(find.text(_copy.text('empty.overview_note')), findsOneWidget);

      // 有来源接入后注记消失（避免常驻误导）。
      await tester.pumpWidget(
        _host(
          P02PlatformOverviewPage(
            copy: _copy,
            accounts: <OnboardAccount>[
              _account(
                Platform.bilibili,
                status: OnboardAccountStatus.connected,
              ),
            ],
          ),
        ),
      );
      expect(find.text(_copy.text('empty.overview_note')), findsNothing);
    });
  });

  group('P-05 同步范围', () {
    List<SyncFolderView> folders() => <SyncFolderView>[
      const SyncFolderView(id: 'f1', name: '默认收藏夹', itemCount: 12),
      const SyncFolderView(id: 'f2', name: '学习', itemCount: 3),
    ];

    List<OnboardLikeScope> likes() => const <OnboardLikeScope>[
      OnboardLikeScope(
        platform: Platform.bilibili,
        support: OnboardLikeSupport.verified,
        labelKey: 'filter.scope_like_bilibili',
        itemCount: 19,
      ),
      OnboardLikeScope(
        platform: Platform.zhihu,
        support: OnboardLikeSupport.unverified,
        labelKey: 'filter.scope_like_zhihu_unverified',
      ),
    ];

    /// 收藏夹行文案（S4：改为 P-05 专属 scope.folder_row）。
    String folderRow(String name, int n) => _copy.format(
      'scope.folder_row',
      <String, String>{'label': name, 'n': '$n'},
    );

    testWidgets('默认全选：开始同步回调带全部勾选', (WidgetTester tester) async {
      OnboardSyncSelection? got;
      await tester.pumpWidget(
        _host(
          P05SyncScopePage(
            copy: _copy,
            folders: folders(),
            likes: likes(),
            onStart: (OnboardSyncSelection s) => got = s,
          ),
        ),
      );
      expect(find.text(_copy.text('guide.batch_note')), findsOneWidget);
      await tester.tap(find.text(_copy.text('btn.start_sync')));
      expect(got?.folderIds, <String>{'f1', 'f2'});
      expect(got?.likePlatforms, <Platform>{Platform.bilibili});
    });

    testWidgets('点赞不可拉取：置灰并写明原因', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          P05SyncScopePage(copy: _copy, folders: folders(), likes: likes()),
        ),
      );
      expect(
        find.text(_copy.text('filter.scope_like_zhihu_unverified')),
        findsOneWidget,
      );
      final List<CmpCheckRow> rows = tester
          .widgetList<CmpCheckRow>(find.byType(CmpCheckRow))
          .toList();
      expect(rows.length, 4);
      expect(rows.last.enabled, isFalse);
    });

    testWidgets('收藏夹行用 scope.folder_row 文案（收藏 · 名称（条数））', (
      WidgetTester tester,
    ) async {
      // S4（#58 走查 7.1）：收藏夹行不能再用「选择文件夹」的 P-17 语义。
      await tester.pumpWidget(
        _host(
          P05SyncScopePage(copy: _copy, folders: folders(), likes: likes()),
        ),
      );
      expect(find.text(folderRow('默认收藏夹', 12)), findsOneWidget);
      expect(find.text(folderRow('学习', 3)), findsOneWidget);
      expect(
        find.text(
          _copy.format('filter.folder_row', <String, String>{
            'label': '默认收藏夹',
            'n': '12',
          }),
        ),
        findsNothing,
      );
    });

    testWidgets('数据刷新：保留已勾选、新增项默认选中、消失项不留', (WidgetTester tester) async {
      // S6：重试/刷新后不再清空全选，按上次勾选合并。
      OnboardSyncSelection? got;
      List<SyncFolderView> current = folders();
      Widget build() => _host(
        P05SyncScopePage(
          copy: _copy,
          folders: current,
          likes: likes(),
          onStart: (OnboardSyncSelection s) => got = s,
        ),
      );

      await tester.pumpWidget(build());
      // 取消勾选「学习」（f2），模拟用户在数据刷新前的改动。
      await tester.tap(find.text(folderRow('学习', 3)));
      await tester.pump();

      // 数据变化：f1、f2 保留，f3 新增（收藏夹数量变化后重新拉取）。
      current = <SyncFolderView>[
        const SyncFolderView(id: 'f1', name: '默认收藏夹', itemCount: 12),
        const SyncFolderView(id: 'f2', name: '学习', itemCount: 3),
        const SyncFolderView(id: 'f3', name: '新收藏夹', itemCount: 7),
      ];
      await tester.pumpWidget(build());
      await tester.pump();

      final Map<String, bool> checked = <String, bool>{
        for (final CmpCheckRow row in tester.widgetList<CmpCheckRow>(
          find.byType(CmpCheckRow),
        ))
          row.label: row.checked,
      };
      expect(checked[folderRow('默认收藏夹', 12)], isTrue);
      expect(checked[folderRow('学习', 3)], isFalse, reason: '已取消的项刷新后保持取消');
      expect(checked[folderRow('新收藏夹', 7)], isTrue, reason: '新增项默认选中');

      await tester.tap(find.text(_copy.text('btn.start_sync')));
      expect(got?.folderIds, <String>{'f1', 'f3'});
    });

    testWidgets('数据刷新：收藏夹消失后不留在勾选里', (WidgetTester tester) async {
      OnboardSyncSelection? got;
      List<SyncFolderView> current = folders();
      Widget build() => _host(
        P05SyncScopePage(
          copy: _copy,
          folders: current,
          likes: likes(),
          onStart: (OnboardSyncSelection s) => got = s,
        ),
      );
      await tester.pumpWidget(build());
      await tester.tap(find.text(folderRow('学习', 3)));
      await tester.pump();

      // f2 从平台侧消失，只剩 f1。
      current = <SyncFolderView>[
        const SyncFolderView(id: 'f1', name: '默认收藏夹', itemCount: 12),
      ];
      await tester.pumpWidget(build());
      await tester.pump();
      await tester.tap(find.text(_copy.text('btn.start_sync')));
      expect(got?.folderIds, <String>{'f1'});
    });

    testWidgets('收藏夹为空：空态给返回平台入口', (WidgetTester tester) async {
      int back = 0;
      await tester.pumpWidget(
        _host(
          P05SyncScopePage(
            copy: _copy,
            folders: const <SyncFolderView>[],
            likes: likes(),
            onBackToPlatforms: () => back++,
          ),
        ),
      );
      expect(find.text(_copy.text('empty.folder.title')), findsOneWidget);
      await tester.tap(find.text(_copy.text('btn.go_connect')));
      expect(back, 1);
    });

    testWidgets('读取收藏夹失败：错误横幅可重试', (WidgetTester tester) async {
      int retried = 0;
      await tester.pumpWidget(
        _host(
          P05SyncScopePage(
            copy: _copy,
            folders: const <SyncFolderView>[],
            likes: likes(),
            foldersFailed: true,
            onRetryFolders: () => retried++,
          ),
        ),
      );
      expect(find.text(_copy.text('fail.folders_timeout')), findsOneWidget);
      await tester.tap(find.text(_copy.text('btn.retry')));
      expect(retried, 1);
    });

    testWidgets('离线：全部勾选禁用并提示', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          P05SyncScopePage(
            copy: _copy,
            folders: folders(),
            likes: likes(),
            connectivity: false,
          ),
        ),
      );
      expect(find.text(_copy.text('offline.sync')), findsOneWidget);
      final List<CmpCheckRow> rows = tester
          .widgetList<CmpCheckRow>(find.byType(CmpCheckRow))
          .toList();
      expect(rows.every((CmpCheckRow r) => !r.enabled), isTrue);
    });
  });

  group('P-06 同步进度', () {
    SyncEngine engineOf(SyncTestStore store) => SyncEngine(
      items: store.items,
      cursors: store.cursors,
      credentials: FixedCredentialPort('cookie=fake'),
      sleeper: RecordingSleeper(),
    );

    FakeSyncSourcePort scripted() => FakeSyncSourcePort(
      script: <SyncPageResult>[
        SyncPageResult.ok(
          items: <Item>[buildItem(nativeId: 'a1')],
          hasMore: true,
          cursorValue: null,
        ),
        SyncPageResult.ok(
          items: <Item>[buildItem(nativeId: 'a2')],
          hasMore: false,
          cursorValue: null,
        ),
      ],
      intervalMs: 0,
    );

    // 不定进度条的动画不会收敛，pumpAndSettle 会一直等；这里只推进微任务与
    // 帧，让引擎的真实异步跑完。
    Future<void> flush(WidgetTester tester) async {
      for (int i = 0; i < 8; i++) {
        await tester.pump();
      }
    }

    testWidgets('进行中：不定进度 + 中止按钮，取消走引擎', (WidgetTester tester) async {
      final SyncTestStore store = (await tester.runAsync(SyncTestStore.open))!;
      addTearDown(() => tester.runAsync(store.close));
      final Completer<void> gate = Completer<void>();
      final OnboardSyncController controller = OnboardSyncController(
        engine: engineOf(store),
        accountId: 'acc-1',
        platform: Platform.bilibili,
        sources: <OnboardSyncSource>[
          OnboardSyncSource(
            cursorKey: 'bilibili:fav:f1',
            source: _GatedSource(scripted(), gate.future),
          ),
        ],
        expectedTotal: 20,
      );
      addTearDown(controller.dispose);
      int cancelled = 0;
      await tester.pumpWidget(
        _host(
          P06SyncProgressPage(
            copy: _copy,
            controller: controller,
            onCancel: () => cancelled++,
          ),
        ),
      );
      final Future<dynamic> run = tester.runAsync(controller.start);
      await flush(tester);
      expect(controller.snapshot.running, isTrue);
      expect(find.text(_copy.text('btn.cancel_sync')), findsOneWidget);
      expect(find.text(_copy.text('guide.sync_progress_note')), findsOneWidget);
      await tester.tap(find.text(_copy.text('btn.cancel_sync')));
      expect(cancelled, 1);
      gate.complete();
      await run;
      await flush(tester);
      expect(controller.snapshot.running, isFalse);
    });

    testWidgets('完成：回调带真实引擎结果', (WidgetTester tester) async {
      final SyncTestStore store = (await tester.runAsync(SyncTestStore.open))!;
      addTearDown(() => tester.runAsync(store.close));
      final OnboardSyncController controller = OnboardSyncController(
        engine: engineOf(store),
        accountId: 'acc-1',
        platform: Platform.bilibili,
        sources: <OnboardSyncSource>[
          OnboardSyncSource(cursorKey: 'bilibili:fav:f1', source: scripted()),
        ],
      );
      addTearDown(controller.dispose);
      OnboardSyncOutcome? outcome;
      await tester.pumpWidget(
        _host(
          P06SyncProgressPage(
            copy: _copy,
            controller: controller,
            onFinished: (OnboardSyncOutcome o) => outcome = o,
          ),
        ),
      );
      await tester.runAsync(controller.start);
      await flush(tester);
      expect(outcome, isNotNull);
      expect(outcome!.added, 2);
      expect(outcome!.failed, 0);
      expect(find.text(_copy.text('status.result_sync_done')), findsOneWidget);
    });

    testWidgets('限流：参数（已读/剩余）可见', (WidgetTester tester) async {
      final SyncTestStore store = (await tester.runAsync(SyncTestStore.open))!;
      addTearDown(() => tester.runAsync(store.close));
      final FakeSyncSourcePort port = FakeSyncSourcePort(
        script: <SyncPageResult>[
          SyncPageResult.ok(
            items: <Item>[buildItem(nativeId: 'a1')],
            hasMore: true,
            cursorValue: null,
          ),
          SyncPageResult.fail(
            SyncErrorCategory.rateLimited,
            errorCode: '429',
            errorMessage: '限流',
          ),
        ],
        intervalMs: 0,
      );
      final OnboardSyncController controller = OnboardSyncController(
        engine: engineOf(store),
        accountId: 'acc-1',
        platform: Platform.bilibili,
        sources: <OnboardSyncSource>[
          OnboardSyncSource(cursorKey: 'bilibili:fav:f1', source: port),
        ],
        expectedTotal: 10,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _host(P06SyncProgressPage(copy: _copy, controller: controller)),
      );
      await tester.runAsync(controller.start);
      await flush(tester);
      expect(
        find.text(
          _copy.format('fail.limit', <String, String>{'n': '1', 'count': '9'}),
        ),
        findsOneWidget,
      );
      expect(find.text(_copy.text('fail.limit_note')), findsOneWidget);
      expect(find.text(_copy.text('btn.retry_later')), findsOneWidget);
    });

    testWidgets('离线：中断提示给「继续」', (WidgetTester tester) async {
      final SyncTestStore store = (await tester.runAsync(SyncTestStore.open))!;
      addTearDown(() => tester.runAsync(store.close));
      final Completer<void> gate = Completer<void>();
      final OnboardSyncController controller = OnboardSyncController(
        engine: engineOf(store),
        accountId: 'acc-1',
        platform: Platform.bilibili,
        sources: <OnboardSyncSource>[
          OnboardSyncSource(
            cursorKey: 'bilibili:fav:f1',
            source: _GatedSource(scripted(), gate.future),
          ),
        ],
      );
      addTearDown(controller.dispose);
      int resumed = 0;
      await tester.pumpWidget(
        _host(
          P06SyncProgressPage(
            copy: _copy,
            controller: controller,
            connectivity: false,
            onResume: () => resumed++,
          ),
        ),
      );
      final Future<dynamic> run = tester.runAsync(controller.start);
      await flush(tester);
      expect(find.text(_copy.text('offline.sync_interrupted')), findsOneWidget);
      await tester.tap(find.text(_copy.text('btn.resume_sync')));
      expect(resumed, 1);
      // 页面离开时外壳会取消这次同步；这里同样先取消再放行被 gate 的首屏，
      // 引擎在页边界停下，不在测试里跑完整的写库流程（写库流程由「完成」用例覆盖）。
      controller.cancel();
      gate.complete();
      await run;
      await flush(tester);
      expect(controller.snapshot.running, isFalse);
    });
  });

  group('P-07 同步结果', () {
    OnboardSyncOutcome outcome({
      SyncJobStatus status = SyncJobStatus.succeeded,
      int added = 3,
      int updated = 1,
      int failed = 0,
      bool truncated = false,
      List<OnboardFailureRow> failures = const <OnboardFailureRow>[],
      String? stopReason,
    }) => OnboardSyncOutcome(
      added: added,
      updated: updated,
      skipped: 0,
      failed: failed,
      truncated: truncated,
      expectedTotal: 10,
      failures: failures,
      status: status,
      stopReason: stopReason,
    );

    testWidgets('全部成功：四数字与去收藏箱', (WidgetTester tester) async {
      int inbox = 0;
      await tester.pumpWidget(
        _host(
          P07SyncResultPage(
            copy: _copy,
            outcome: outcome(),
            onGoInbox: () => inbox++,
          ),
        ),
      );
      expect(find.text(_copy.text('status.result_sync_done')), findsOneWidget);
      expect(
        find.text(
          _copy.format('status.result_sync_added', <String, String>{'n': '3'}),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text(_copy.text('btn.go_inbox')));
      expect(inbox, 1);
    });

    testWidgets('部分失败：横幅、失败明细与重试入口', (WidgetTester tester) async {
      OnboardFailureRow? retried;
      int retriedAll = 0;
      await tester.pumpWidget(
        _host(
          P07SyncResultPage(
            copy: _copy,
            outcome: outcome(
              status: SyncJobStatus.partial,
              added: 1,
              failed: 1,
              failures: <OnboardFailureRow>[
                const OnboardFailureRow(
                  platform: Platform.bilibili,
                  code: '500',
                  category: SyncErrorCategory.network,
                  message: '网络超时',
                  page: 2,
                  retryable: true,
                ),
              ],
            ),
            onRetryFailure: (OnboardFailureRow f) => retried = f,
            onRetryFailedAll: () => retriedAll++,
          ),
        ),
      );
      expect(
        find.text(_copy.format('fail.partial', <String, String>{'n': '1'})),
        findsOneWidget,
      );
      final String summary = _copy.format(
        'fail.details_summary',
        <String, String>{'n': '1'},
      );
      expect(find.text(summary), findsOneWidget);
      // 明细默认折叠：展开后才有逐条重试。
      await tester.tap(find.text(summary));
      await tester.pumpAndSettle();
      await tester.tap(find.text(_copy.text('btn.retry_failed')).first);
      expect(retried?.code, '500');
      await tester.tap(find.text(_copy.text('btn.retry_failed')).last);
      expect(retriedAll, 1);
    });

    testWidgets('单条重试：点击即弹「正在重试」toast（{item}=平台 · 错误码）', (
      WidgetTester tester,
    ) async {
      // S7（#58 走查 7.2）：单条重试不能没有反馈；口径见 #75 Thread（A 方案）。
      OnboardFailureRow? retried;
      await tester.pumpWidget(
        _host(
          P07SyncResultPage(
            copy: _copy,
            outcome: outcome(
              status: SyncJobStatus.partial,
              added: 1,
              failed: 1,
              failures: <OnboardFailureRow>[
                const OnboardFailureRow(
                  platform: Platform.bilibili,
                  code: '500',
                  category: SyncErrorCategory.network,
                  message: '网络超时',
                  page: 2,
                  retryable: true,
                ),
              ],
            ),
            onRetryFailure: (OnboardFailureRow f) => retried = f,
          ),
        ),
      );
      await tester.tap(
        find.text(
          _copy.format('fail.details_summary', <String, String>{'n': '1'}),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(_copy.text('btn.retry_failed')).first);
      await tester.pump();
      expect(retried?.code, '500');
      expect(
        find.text(
          _copy.format('toast.retrying', <String, String>{
            'item': '${CmpPlatform.bilibili.label} · 500',
          }),
        ),
        findsOneWidget,
      );
    });

    testWidgets('登录失效：重新登录按钮出现', (WidgetTester tester) async {
      int relogin = 0;
      await tester.pumpWidget(
        _host(
          P07SyncResultPage(
            copy: _copy,
            outcome: outcome(
              status: SyncJobStatus.partial,
              added: 0,
              updated: 0,
              failed: 1,
              failures: <OnboardFailureRow>[
                const OnboardFailureRow(
                  platform: Platform.zhihu,
                  code: '401',
                  category: SyncErrorCategory.authExpired,
                  message: '登录失效',
                  page: 1,
                  retryable: false,
                ),
              ],
            ),
            onRelogin: () => relogin++,
          ),
        ),
      );
      await tester.tap(find.text(_copy.text('btn.relogin')).first);
      expect(relogin, 1);
    });

    testWidgets('截断：note 写明只同步了 N 条中的 M 条', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          P07SyncResultPage(
            copy: _copy,
            outcome: outcome(truncated: true, added: 4, updated: 1),
          ),
        ),
      );
      expect(
        find.text(
          _copy.format('fail.truncated', <String, String>{
            'count': '10',
            'n': '5',
          }),
        ),
        findsOneWidget,
      );
    });

    testWidgets('无新增：空结果文案', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          P07SyncResultPage(
            copy: _copy,
            outcome: outcome(added: 0, updated: 0),
          ),
        ),
      );
      expect(find.text(_copy.text('status.result_sync_empty')), findsOneWidget);
    });
  });

  group('P-20 账号与凭证设置', () {
    testWidgets('无账号：空态带添加账号入口', (WidgetTester tester) async {
      int add = 0;
      await tester.pumpWidget(
        _host(
          P20AccountsPage(
            copy: _copy,
            accounts: const <OnboardAccount>[],
            onAddAccount: () => add++,
          ),
        ),
      );
      expect(find.text(_copy.text('empty.accounts.title')), findsOneWidget);
      await tester.tap(find.text(_copy.text('btn.go_connect')));
      expect(add, 1);
    });

    testWidgets('已接入：退出确认弹窗，确认后回调删除', (WidgetTester tester) async {
      OnboardAccount? removed;
      await tester.pumpWidget(
        _host(
          P20AccountsPage(
            copy: _copy,
            accounts: <OnboardAccount>[
              _account(
                Platform.bilibili,
                status: OnboardAccountStatus.connected,
                name: '阿B',
              ),
            ],
            onLogout: (OnboardAccount a) => removed = a,
          ),
        ),
      );
      expect(find.text(_copy.text('set.write_toggle')), findsOneWidget);
      await tester.tap(find.text(_copy.text('btn.logout_confirm')));
      await tester.pumpAndSettle();
      expect(find.text(_copy.text('dialog.logout.title')), findsOneWidget);
      await tester.tap(find.text(_copy.text('btn.logout_confirm')).last);
      await tester.pumpAndSettle();
      expect(removed?.platform, Platform.bilibili);
    });

    testWidgets('PC：账号区是 CMP-14 表格（四列表头 + 行内容与操作保留）', (
      WidgetTester tester,
    ) async {
      // P-20 §3：PC 用列表表格。列名口径见 #78 Thread：平台/状态复用既有同名
      // key（guide.field_platform / filter.status），账号/最近同步用 P-20 专属
      // key（account.column_account / account.column_last_sync），快照未收录时
      // 列头留空、结构照做。
      OnboardAccount? removed;
      await tester.pumpWidget(
        _host(
          P20AccountsPage(
            copy: _copy,
            accounts: <OnboardAccount>[
              _account(
                Platform.bilibili,
                status: OnboardAccountStatus.connected,
                name: '阿B',
                credentialKeyName: 'bilibili.cookie',
                lastSyncAt: DateTime.utc(2026, 12, 9, 9, 30),
              ),
            ],
            onLogout: (OnboardAccount a) => removed = a,
          ),
          density: CmpDensityKind.pc,
        ),
      );
      final CmpTable table = tester.widget<CmpTable>(find.byType(CmpTable));
      expect(table.headers.length, 4);
      expect(table.headers[0], _copy.text('guide.field_platform'));
      expect(table.headers[1], _copy.text('account.column_account'));
      expect(table.headers[2], _copy.text('account.column_last_sync'));
      expect(table.headers[3], _copy.text('filter.status'));
      // 四列表头都在页面上可见（账号/最近同步两条是 #77 补的 P-20 专属 key）。
      expect(find.text(_copy.text('account.column_account')), findsOneWidget);
      expect(find.text(_copy.text('account.column_last_sync')), findsOneWidget);
      // 行内容：平台、昵称、凭证状态（#91：带「凭据键：」标签）、状态、操作、写开关都在。
      expect(find.text('B站'), findsOneWidget);
      expect(find.text('阿B'), findsOneWidget);
      expect(
        find.text(
          _copy.format('account.credential_key', <String, String>{
            'key': 'bilibili.cookie',
          }),
        ),
        findsOneWidget,
      );
      expect(find.text(_copy.text('status.connected')), findsOneWidget);
      expect(find.text(_copy.text('btn.logout_confirm')), findsOneWidget);
      expect(find.text(_copy.text('set.write_toggle')), findsOneWidget);
      // 表格行内退出仍走确认弹窗，没有绕过二次确认。
      await tester.tap(find.text(_copy.text('btn.logout_confirm')));
      await tester.pumpAndSettle();
      expect(find.text(_copy.text('dialog.logout.title')), findsOneWidget);
      expect(removed, isNull);
    });

    testWidgets('PC：用生产文案快照也能渲染（缺 key 走兜底，不抛 MissingCopyKey）', (
      WidgetTester tester,
    ) async {
      // 回归 #78 验收意见：生产注入的是内嵌文案快照 appCopyBundle，快照里没有
      // 的 key 直接 copy.text 会抛 MissingCopyKey（fail-fast），不是列头留空。
      // 四个表头一律 copy.has 兜底后，快照缺 key 时页面要能正常渲染。
      final OnboardCopy prod = OnboardCopy(appCopyBundle);
      await tester.pumpWidget(
        _host(
          P20AccountsPage(
            copy: prod,
            accounts: <OnboardAccount>[
              _account(
                Platform.bilibili,
                status: OnboardAccountStatus.connected,
                name: '阿B',
                credentialKeyName: 'bilibili.cookie',
                lastSyncAt: DateTime.utc(2026, 12, 9, 9, 30),
              ),
            ],
          ),
          density: CmpDensityKind.pc,
        ),
      );
      expect(tester.takeException(), isNull);
      final CmpTable table = tester.widget<CmpTable>(find.byType(CmpTable));
      expect(table.headers.length, 4);
      // 生产快照已是全量镜像（#78 Thread，416 条），四个表头都有字。
      expect(table.headers, <String>[
        prod.text('guide.field_platform'),
        prod.text('account.column_account'),
        prod.text('account.column_last_sync'),
        prod.text('filter.status'),
      ]);
      expect(table.headers.every((String h) => h.isNotEmpty), isTrue);
      expect(find.text(prod.text('account.column_account')), findsOneWidget);
      expect(find.text(prod.text('account.column_last_sync')), findsOneWidget);
      // 行内容照样渲染。
      expect(find.text('阿B'), findsOneWidget);
      expect(find.text(prod.text('status.connected')), findsOneWidget);
    });

    testWidgets('安卓：账号区仍是卡片行（CmpRow），不变成表格', (WidgetTester tester) async {
      // P-20 §3：安卓保持整页卡片行。
      await tester.pumpWidget(
        _host(
          P20AccountsPage(
            copy: _copy,
            accounts: <OnboardAccount>[
              _account(
                Platform.bilibili,
                status: OnboardAccountStatus.connected,
                name: '阿B',
              ),
            ],
          ),
          density: CmpDensityKind.android,
        ),
      );
      expect(find.byType(CmpTable), findsNothing);
      expect(find.byType(CmpRow), findsOneWidget);
    });

    testWidgets('凭证过期：错误横幅与重新登录', (WidgetTester tester) async {
      int relogin = 0;
      await tester.pumpWidget(
        _host(
          P20AccountsPage(
            copy: _copy,
            accounts: <OnboardAccount>[
              _account(Platform.tieba, status: OnboardAccountStatus.expired),
            ],
            onRelogin: (OnboardAccount a) => relogin++,
          ),
        ),
      );
      expect(find.text(_copy.text('fail.auth_expired')), findsOneWidget);
      await tester.tap(find.text(_copy.text('btn.relogin')).first);
      expect(relogin, 1);
    });

    testWidgets('安全说明常驻', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          P20AccountsPage(
            copy: _copy,
            accounts: <OnboardAccount>[_account(Platform.zhihu)],
          ),
        ),
      );
      expect(find.text(_copy.text('guide.security_note')), findsOneWidget);
    });

    testWidgets('凭证行：有键名给「凭据键：键名」，无凭证给「未保存凭证」，未接入不展示', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          P20AccountsPage(
            copy: _copy,
            accounts: <OnboardAccount>[
              _account(
                Platform.bilibili,
                status: OnboardAccountStatus.connected,
                name: '阿B',
                credentialKeyName: 'bilibili.cookie',
              ),
              _account(
                Platform.tieba,
                status: OnboardAccountStatus.expired,
                credentialKeyName: 'tieba.cookie',
              ),
              // 已接入但没有凭证键名：展示「未保存凭证」（#91 account.credential_empty）。
              _account(
                Platform.xiaohongshu,
                status: OnboardAccountStatus.connected,
                name: '小红',
              ),
              // 未接入：shell 也会给平台填键名，但页面按状态不展示。
              _account(Platform.zhihu, credentialKeyName: 'zhihu.cookie'),
            ],
          ),
        ),
      );
      expect(
        find.text(
          _copy.format('account.credential_key', <String, String>{
            'key': 'bilibili.cookie',
          }),
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          _copy.format('account.credential_key', <String, String>{
            'key': 'tieba.cookie',
          }),
        ),
        findsOneWidget,
      );
      expect(find.text(_copy.text('account.credential_empty')), findsOneWidget);
      expect(find.text('zhihu.cookie'), findsNothing);
      // 只展示键名，凭证内容（值）不在页面模型里，也不会被渲染。
      expect(find.textContaining('SESSDATA'), findsNothing);
      expect(find.textContaining('fake-'), findsNothing);
    });

    testWidgets('头像：缺资产显示平台默认标识，不留空白', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          P20AccountsPage(
            copy: _copy,
            accounts: <OnboardAccount>[
              _account(
                Platform.bilibili,
                status: OnboardAccountStatus.connected,
                name: '阿B',
              ),
            ],
          ),
        ),
      );
      final Finder avatar = find.byKey(
        const ValueKey<String>('account-avatar-bilibili'),
      );
      expect(avatar, findsOneWidget);
      expect(
        find.descendant(of: avatar, matching: find.text('B')),
        findsOneWidget,
        reason: '缺头像资产时用平台名首字兜底',
      );
    });
  });

  group('接入流程', () {
    testWidgets('引导→平台总览→选范围→进度→结果', (WidgetTester tester) async {
      final SyncTestStore store = (await tester.runAsync(SyncTestStore.open))!;
      addTearDown(() => tester.runAsync(store.close));
      final OnboardSyncController controller = OnboardSyncController(
        engine: SyncEngine(
          items: store.items,
          cursors: store.cursors,
          credentials: FixedCredentialPort('cookie=fake'),
          sleeper: RecordingSleeper(),
        ),
        accountId: 'acc-1',
        platform: Platform.bilibili,
        sources: <OnboardSyncSource>[
          OnboardSyncSource(
            cursorKey: 'bilibili:fav:f1',
            source: FakeSyncSourcePort(
              script: <SyncPageResult>[
                SyncPageResult.ok(
                  items: <Item>[buildItem(nativeId: 'b1')],
                  hasMore: false,
                  cursorValue: null,
                ),
              ],
              intervalMs: 0,
            ),
          ),
        ],
      );
      addTearDown(controller.dispose);

      int step = 0;
      OnboardSyncOutcome? finished;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCmpLightTheme(),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (BuildContext context, StateSetter setState) {
                switch (step) {
                  case 0:
                    return P01GuidePage(
                      copy: _copy,
                      onConnect: () => setState(() => step = 1),
                    );
                  case 1:
                    return P02PlatformOverviewPage(
                      copy: _copy,
                      accounts: <OnboardAccount>[
                        _account(Platform.bilibili, name: '阿B'),
                      ],
                      onOpenPlatform: (OnboardAccount a) =>
                          setState(() => step = 2),
                    );
                  case 2:
                    return P05SyncScopePage(
                      copy: _copy,
                      folders: const <SyncFolderView>[
                        SyncFolderView(id: 'f1', name: '默认收藏夹', itemCount: 1),
                      ],
                      likes: const <OnboardLikeScope>[],
                      onStart: (OnboardSyncSelection s) =>
                          setState(() => step = 3),
                    );
                  case 3:
                    return P06SyncProgressPage(
                      copy: _copy,
                      controller: controller,
                      onFinished: (OnboardSyncOutcome o) {
                        finished = o;
                        setState(() => step = 4);
                      },
                    );
                  default:
                    return P07SyncResultPage(copy: _copy, outcome: finished!);
                }
              },
            ),
          ),
        ),
      );

      // 引导 → 平台总览
      await tester.tap(find.text(_copy.text('btn.connect')));
      await tester.pump();
      expect(find.byType(P02PlatformOverviewPage), findsOneWidget);

      // 平台总览 → 选范围
      await tester.tap(find.byType(CmpSourceCard).first);
      await tester.pump();
      await tester.pump();
      expect(find.byType(P05SyncScopePage), findsOneWidget);

      // 选范围 → 进度
      await tester.tap(find.text(_copy.text('btn.start_sync')));
      await tester.pump();
      expect(find.byType(P06SyncProgressPage), findsOneWidget);

      // 进度 → 结果（真实引擎跑完一批）
      await tester.runAsync(controller.start);
      for (int i = 0; i < 8; i++) {
        await tester.pump();
      }
      expect(find.byType(P07SyncResultPage), findsOneWidget);
      expect(finished!.added, 1);
      expect(find.text(_copy.text('status.result_sync_done')), findsOneWidget);
    });

    testWidgets('设置里凭证过期→重新登录入口', (WidgetTester tester) async {
      int relogin = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCmpLightTheme(),
          home: Scaffold(
            body: P20AccountsPage(
              copy: _copy,
              accounts: <OnboardAccount>[
                _account(Platform.zhihu, status: OnboardAccountStatus.expired),
              ],
              onRelogin: (OnboardAccount a) => relogin++,
            ),
          ),
        ),
      );
      expect(find.text(_copy.text('fail.auth_expired')), findsOneWidget);
      await tester.tap(find.text(_copy.text('btn.relogin')).first);
      expect(relogin, 1);
    });
  });
}

/// 首页前先等 [gate]：让页面停在「同步中」，测试再点中止/切离线。
class _GatedSource implements SyncSourcePort {
  _GatedSource(this._inner, this.gate);

  final SyncSourcePort _inner;
  final Future<void> gate;
  bool _held = false;

  @override
  String get platform => _inner.platform;

  @override
  SyncScope get scope => _inner.scope;

  @override
  int get batchSize => _inner.batchSize;

  @override
  int get intervalMs => _inner.intervalMs;

  @override
  int get maxRetries => _inner.maxRetries;

  @override
  String get rateLimitSource => _inner.rateLimitSource;

  @override
  bool get rateLimitVerified => _inner.rateLimitVerified;

  @override
  Future<SyncPageResult> fetchPage(String? cursor) async {
    if (!_held) {
      _held = true;
      await gate;
    }
    return _inner.fetchPage(cursor);
  }
}
