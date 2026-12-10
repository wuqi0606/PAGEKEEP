/// 应用外壳（#64）测试：三栏/底部导航、引导、快捷键、右栏详情与同步流程入口。
///
/// 全部离线：数据库用内存库，同步桥与书签来源注入假实现，不发真实网络；
/// 界面文字一律从 [appCopyBundle] 取，不在测试里写中文界面文字。
library;

import 'package:bookmark_hub/app/app_shell.dart';
import 'package:bookmark_hub/app/copy_bundle.dart';
import 'package:bookmark_hub/app/sync_bridge.dart';
import 'package:bookmark_hub/bootstrap/bootstrap.dart';
import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/importers/bookmark_import_result.dart';
import 'package:bookmark_hub/pages/collect/collect.dart';
import 'package:bookmark_hub/pages/import/import.dart';
import 'package:bookmark_hub/pages/onboard/onboard.dart';
import 'package:bookmark_hub/sync/sync.dart';
import 'package:bookmark_hub/ui/cmp_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../pages/collect/collect_fixtures.dart' as fx;

/// 书签来源假实现：测试里不碰真实文件系统。
class _FakeImportSource implements ImportSource {
  @override
  Future<List<BookmarkSourceCandidate>> detect() async =>
      const <BookmarkSourceCandidate>[];

  @override
  Future<BookmarkFilePayload?> pickFile() async => null;

  @override
  Future<BookmarkFilePayload> readPath(String path) async =>
      BookmarkFilePayload(
        path: path,
        content: '<!DOCTYPE NETSCAPE-Bookmark-file-1>',
        format: BookmarkFormat.netscapeHtml,
      );
}

/// 同步源假实现：一页一条，拉完即止。
class _OnePageSource implements SyncSourcePort {
  _OnePageSource(this.item);

  final Item item;

  @override
  String get platform => 'bilibili';

  @override
  SyncScope get scope => SyncScope.favorite;

  @override
  int get batchSize => 20;

  @override
  int get intervalMs => 0;

  @override
  int get maxRetries => 0;

  @override
  String get rateLimitSource => 'fake';

  @override
  bool get rateLimitVerified => false;

  @override
  Future<SyncPageResult> fetchPage(String? cursor) async => SyncPageResult.ok(
    items: cursor == null ? <Item>[item] : const <Item>[],
    hasMore: false,
    cursorValue: null,
  );
}

/// 同步桥假实现：固定一个收藏夹，不读网络。
class _FakeSyncBridge implements ShellSyncBridge {
  _FakeSyncBridge(this.graph);

  final AppGraph graph;

  /// folders() 被调用次数（断言外壳确实走同步入口）。
  int foldersCalls = 0;

  @override
  Future<ShellFolderResult> folders(Platform platform) async {
    foldersCalls++;
    return const ShellFolderResult(
      folders: <SyncFolderView>[
        SyncFolderView(id: '49185198', name: '默认收藏夹', itemCount: 1),
      ],
      failed: false,
    );
  }

  @override
  OnboardSyncController? create(
    OnboardSyncSelection selection,
    List<SyncFolderView> folders,
  ) {
    return OnboardSyncController(
      engine: graph.engine,
      accountId: 'bilibili:test',
      platform: Platform.bilibili,
      sources: <OnboardSyncSource>[
        OnboardSyncSource(
          cursorKey: 'fav:49185198',
          source: _OnePageSource(fx.buildItem()),
        ),
      ],
    );
  }
}

Widget _host(Widget shell) =>
    MaterialApp(theme: buildCmpLightTheme(), home: shell);

void _sizeTo(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<AppGraph> _graph(WidgetTester tester) async {
  final AppGraph graph = await fx.openGraph();
  addTearDown(graph.close);
  return graph;
}

void main() {
  group('应用外壳', () {
    testWidgets('宽屏：侧栏 4 个目的地，默认停在收藏箱', (WidgetTester tester) async {
      _sizeTo(tester, const Size(1500, 900));
      final AppGraph graph = await _graph(tester);
      await tester.pumpWidget(
        _host(
          AppShell(
            graph: graph,
            showGuideOnEmpty: false,
            syncBridge: _FakeSyncBridge(graph),
            importSource: _FakeImportSource(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(P08InboxPage), findsOneWidget);
      for (final String key in <String>[
        'nav.inbox',
        'nav.search',
        'nav.import',
        'nav.settings',
      ]) {
        expect(find.text(appCopyText(key)), findsWidgets, reason: '侧栏缺 $key');
      }
      expect(find.byType(NavigationBar), findsNothing);
    });

    testWidgets('空库首次启动显示 P-01 引导，跳过进入外壳', (WidgetTester tester) async {
      _sizeTo(tester, const Size(1500, 900));
      final AppGraph graph = await _graph(tester);
      await tester.pumpWidget(
        _host(
          AppShell(
            graph: graph,
            syncBridge: _FakeSyncBridge(graph),
            importSource: _FakeImportSource(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(P01GuidePage), findsOneWidget);
      await tester.tap(find.text(appCopyText('btn.skip')));
      await tester.pumpAndSettle();
      expect(find.byType(P01GuidePage), findsNothing);
      expect(find.byType(P08InboxPage), findsOneWidget);
    });

    testWidgets('引导页点「去连接」进平台总览，引导不再挡住外壳', (WidgetTester tester) async {
      _sizeTo(tester, const Size(1500, 900));
      final AppGraph graph = await _graph(tester);
      await tester.pumpWidget(
        _host(
          AppShell(
            graph: graph,
            syncBridge: _FakeSyncBridge(graph),
            importSource: _FakeImportSource(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(P01GuidePage), findsOneWidget);
      await tester.tap(find.text(appCopyText('btn.connect')));
      await tester.pumpAndSettle();
      expect(find.byType(P01GuidePage), findsNothing);
      expect(find.byType(P02PlatformOverviewPage), findsOneWidget);
    });

    testWidgets('窄屏：底部 4 个 tab，切到导入与同步显示平台总览', (WidgetTester tester) async {
      _sizeTo(tester, const Size(420, 860));
      final AppGraph graph = await _graph(tester);
      await tester.pumpWidget(
        _host(
          AppShell(
            graph: graph,
            showGuideOnEmpty: false,
            syncBridge: _FakeSyncBridge(graph),
            importSource: _FakeImportSource(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final NavigationBar bar = tester.widget(find.byType(NavigationBar));
      expect(bar.destinations.length, ShellDestination.values.length);

      await tester.tap(find.text(appCopyText('nav.import')));
      await tester.pumpAndSettle();
      expect(find.byType(P02PlatformOverviewPage), findsOneWidget);
    });

    testWidgets('Ctrl+K 打开搜索页并聚焦输入框', (WidgetTester tester) async {
      _sizeTo(tester, const Size(1500, 900));
      final AppGraph graph = await _graph(tester);
      await tester.pumpWidget(
        _host(
          AppShell(
            graph: graph,
            showGuideOnEmpty: false,
            syncBridge: _FakeSyncBridge(graph),
            importSource: _FakeImportSource(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();

      expect(find.byType(P11SearchPage), findsOneWidget);
      // P-11 规格 DUAL-01「进入后自动聚焦」：输入连接已激活，可直接打字。
      expect(tester.testTextInput.isVisible, isTrue);
    });

    testWidgets('宽屏按 J 选中条目后右栏显示 P-09 详情', (WidgetTester tester) async {
      _sizeTo(tester, const Size(1500, 900));
      final AppGraph graph = await _graph(tester);
      await graph.items.upsert(fx.buildItem());
      await tester.pumpWidget(
        _host(
          AppShell(
            graph: graph,
            showGuideOnEmpty: false,
            syncBridge: _FakeSyncBridge(graph),
            importSource: _FakeImportSource(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(P09ItemDetailPage), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
      await tester.pumpAndSettle();
      expect(find.byType(P09ItemDetailPage), findsOneWidget);
    });

    testWidgets('窄屏按 J 选中后再按 Enter 打开详情抽屉', (WidgetTester tester) async {
      _sizeTo(tester, const Size(420, 860));
      final AppGraph graph = await _graph(tester);
      await graph.items.upsert(fx.buildItem());
      await tester.pumpWidget(
        _host(
          AppShell(
            graph: graph,
            showGuideOnEmpty: false,
            syncBridge: _FakeSyncBridge(graph),
            importSource: _FakeImportSource(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(find.byType(P09ItemDetailPage), findsOneWidget);
    });

    testWidgets('宽屏按 T 打开编辑标签弹窗，保存后标签落到条目', (WidgetTester tester) async {
      _sizeTo(tester, const Size(1500, 900));
      final AppGraph graph = await _graph(tester);
      final Item item = fx.buildItem();
      await graph.items.upsert(item);
      await tester.pumpWidget(
        _host(
          AppShell(
            graph: graph,
            showGuideOnEmpty: false,
            syncBridge: _FakeSyncBridge(graph),
            importSource: _FakeImportSource(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyT);
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.enterText(find.byType(TextField), '露营');
      // 弹窗标题、确认按钮都叫「编辑标签」：限定到弹窗里的主按钮。
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(
            CmpButton,
            fx.copy.text('btn.edit_tags'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect((await graph.items.getById(item.id))!.tags, contains('露营'));
    });

    testWidgets('窄屏按 T 打开详情抽屉并弹出编辑标签', (WidgetTester tester) async {
      _sizeTo(tester, const Size(420, 860));
      final AppGraph graph = await _graph(tester);
      await graph.items.upsert(fx.buildItem());
      await tester.pumpWidget(
        _host(
          AppShell(
            graph: graph,
            showGuideOnEmpty: false,
            syncBridge: _FakeSyncBridge(graph),
            importSource: _FakeImportSource(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyT);
      await tester.pumpAndSettle();

      expect(find.byType(P09ItemDetailPage), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget);
    });

    testWidgets('宽屏跨页：P-08 多选加标签后已打开的 P-09 详情立即刷新', (
      WidgetTester tester,
    ) async {
      _sizeTo(tester, const Size(1500, 900));
      final AppGraph graph = await _graph(tester);
      final Item item = fx.buildItem();
      await graph.items.upsert(item);
      await graph.items.upsert(fx.buildZhihuItem());
      await tester.pumpWidget(
        _host(
          AppShell(
            graph: graph,
            showGuideOnEmpty: false,
            syncBridge: _FakeSyncBridge(graph),
            importSource: _FakeImportSource(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 宽屏：点列表条目 → 右栏打开 P-09 详情。
      final Finder listItem = find.descendant(
        of: find.byType(P08InboxPage),
        matching: find.text('露营装备清单'),
      );
      await tester.tap(listItem);
      await tester.pumpAndSettle();
      expect(find.byType(P09ItemDetailPage), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(P09ItemDetailPage),
          matching: find.text('露营'),
        ),
        findsNothing,
        reason: '加标签前详情不应出现标签',
      );

      // 在 P-08 列表对同一条加标签：长按进多选 → 加标签 → 弹窗输入 → 确认。
      await tester.longPress(listItem);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(P08InboxPage),
          matching: find.widgetWithText(
            CmpButton,
            fx.copy.text('btn.edit_tags'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.enterText(find.byType(TextField), '露营');
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(
            CmpButton,
            fx.copy.text('btn.edit_tags'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 详情立即刷新：标签区出现「露营」，且条目确实写了库。
      expect(
        find.descendant(
          of: find.byType(P09ItemDetailPage),
          matching: find.text('露营'),
        ),
        findsWidgets,
        reason: '跨页加标签后右栏详情应立即重载显示标签',
      );
      expect((await graph.items.getById(item.id))!.tags, contains('露营'));

      // 切到另一条：详情换成另一条，不串上一条的标签。
      await tester.tap(
        find.descendant(
          of: find.byType(P08InboxPage),
          matching: find.text('测试回答'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(P09ItemDetailPage),
          matching: find.text('露营'),
        ),
        findsNothing,
        reason: '切换条目后不残留上一条的标签',
      );
      expect(
        find.descendant(
          of: find.byType(P09ItemDetailPage),
          matching: find.text('测试回答'),
        ),
        findsWidgets,
      );
    });

    testWidgets('点「立即同步」进入 P-05 并显示平台收藏夹', (WidgetTester tester) async {
      _sizeTo(tester, const Size(1500, 900));
      final AppGraph graph = await _graph(tester);
      final _FakeSyncBridge bridge = _FakeSyncBridge(graph);
      await tester.pumpWidget(
        _host(
          AppShell(
            graph: graph,
            showGuideOnEmpty: false,
            syncBridge: bridge,
            importSource: _FakeImportSource(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(appCopyText('nav.import')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(appCopyText('btn.sync_now')));
      await tester.pumpAndSettle();

      expect(bridge.foldersCalls, 1);
      expect(find.byType(P05SyncScopePage), findsOneWidget);
      // 收藏夹行文案由 copy 模板「名称（条数）」拼出，这里只认名称片段。
      expect(find.textContaining('默认收藏夹'), findsOneWidget);
    });

    testWidgets('设置页账号快照：已接入账号带凭证键名，未接入平台不填', (WidgetTester tester) async {
      _sizeTo(tester, const Size(1500, 900));
      final AppGraph graph = await _graph(tester);
      await tester.pumpWidget(
        _host(
          AppShell(
            graph: graph,
            showGuideOnEmpty: false,
            syncBridge: _FakeSyncBridge(graph),
            importSource: _FakeImportSource(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(appCopyText('nav.settings')));
      await tester.pumpAndSettle();

      final P20AccountsPage page = tester.widget(find.byType(P20AccountsPage));
      final OnboardAccount bilibili = page.accounts.firstWhere(
        (OnboardAccount account) => account.platform == Platform.bilibili,
      );
      expect(
        bilibili.status,
        OnboardAccountStatus.connected,
        reason: '装配图注入了 B站凭证，应解析为已接入',
      );
      expect(
        bilibili.credentialKeyName,
        'bilibili.cookie',
        reason: '已接入账号照常展示凭证键名',
      );
      for (final OnboardAccount account in page.accounts.where(
        (OnboardAccount account) => account.platform != Platform.bilibili,
      )) {
        expect(account.status, OnboardAccountStatus.disconnected);
        expect(
          account.credentialKeyName,
          isEmpty,
          reason: '未接入平台不填凭证键名（${account.platform.wire}）',
        );
      }
    });
  });
}
