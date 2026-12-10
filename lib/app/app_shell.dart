/// 应用外壳：把页面接进三栏（PC）/ 底部导航（安卓），并接好跨页跳转、
/// 全局快捷键与 P-24 横幅宿主。
///
/// 依据 #64 卡与走查记录第 6 节：三栏 = 侧栏导航 + 列表 + 右栏详情；安卓用
/// 底部 4 个 tab，详情用底部抽屉承载。快捷键按 FOC-05 规格：J/K 上下条、
/// Enter 打开详情、O 打开原平台、T 在详情页编辑标签、Ctrl+K 打开搜索。
///
/// v0.1 只接已实现的 15 个 P0 页面（P-01~P-09、P-11、P-16~P-18、P-20、P-24）；
/// 标签与集合（P-12/P-13/P-14）属 P1 未实现，导航里不露出。
library;

import 'dart:async';
import 'dart:io' as io show Platform, Process, ProcessException;

import 'package:flutter/foundation.dart' show ValueNotifier, kIsWeb;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../bootstrap/bootstrap.dart';
import '../core/core.dart';
import '../importers/bookmarks_importer.dart';
import '../pages/collect/collect.dart';
import '../pages/import/import.dart';
import '../pages/login/login.dart';
import '../pages/onboard/onboard.dart';
import '../ui/theme/app_theme.dart';
import 'copy_bundle.dart';
import 'sync_bridge.dart';

/// 导航目的地：PC 侧栏一项 = 安卓底部一个 tab。
enum ShellDestination {
  /// 收藏箱（P-08 列表 + P-09 右栏/底部抽屉详情）。
  inbox('nav.inbox', 'nav.tab.inbox', Icons.inbox_outlined, Icons.inbox),

  /// 搜索（P-11）。
  search('nav.search', 'nav.tab.search', Icons.search, Icons.search),

  /// 导入与同步（P-02 平台总览入口）。
  import('nav.import', 'nav.import', Icons.sync, Icons.sync),

  /// 设置（P-20 账号与凭证；安卓「我的」）。
  settings(
    'nav.settings',
    'nav.tab.mine',
    Icons.settings_outlined,
    Icons.settings,
  );

  const ShellDestination(
    this.labelKey,
    this.tabKey,
    this.icon,
    this.selectedIcon,
  );

  /// PC 侧栏标签 key。
  final String labelKey;

  /// 安卓底部 tab 标签 key。
  final String tabKey;

  /// 未选中图标。
  final IconData icon;

  /// 选中图标。
  final IconData selectedIcon;
}

/// 应用外壳。
class AppShell extends StatefulWidget {
  /// 创建外壳。
  ///
  /// [syncBridge] 与 [importSource] 是测试注入点：生产分别用 B站同步桥和
  /// 桌面书签源；不传时走真实实现。[showGuideOnEmpty] 为 true 时，空库且
  /// 首次启动先显示 P-01 引导。
  const AppShell({
    super.key,
    required this.graph,
    this.syncBridge,
    this.importSource,
    this.showGuideOnEmpty = true,
    this.initialDestination = ShellDestination.inbox,
  });

  /// 装配图。
  final AppGraph graph;

  /// 同步桥（空时用 [BilibiliSyncBridge]）。
  final ShellSyncBridge? syncBridge;

  /// 书签导入来源（空时用桌面默认实现）。
  final ImportSource? importSource;

  /// 空库首次启动是否显示引导页。
  final bool showGuideOnEmpty;

  /// 启动后的默认目的地。
  final ShellDestination initialDestination;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  /// PC 三栏断点（宽度 ≥ 该值时侧栏常驻、详情在右栏）。
  static const double _wideBreakpoint = 960;

  /// 右栏详情宽度。
  static const double _detailPanelWidth = 440;

  final OnboardCopy _onboardCopy = OnboardCopy(appCopyBundle);
  final LoginCopy _loginCopy = LoginCopy(appCopyBundle);
  final SearchHistory _searchHistory = InMemorySearchHistory();
  final FeedbackBannerController _banners = FeedbackBannerController();

  /// 请求 P-09 打开「编辑标签」弹窗的计数（T 快捷键 → 右栏/抽屉详情）。
  final ValueNotifier<int> _tagEditRequests = ValueNotifier<int>(0);

  /// 请求 P-09 重载当前条目的计数（#83：P-08 列表加标签后右栏详情立即刷新）。
  final ValueNotifier<int> _detailReloadRequests = ValueNotifier<int>(0);

  /// 请求 P-11 聚焦搜索框的计数（Ctrl+K → 已在搜索页时再聚焦一次）。
  final ValueNotifier<int> _searchFocusRequests = ValueNotifier<int>(0);

  late final ShellSyncBridge _bridge;
  late ShellDestination _destination;

  bool _booted = false;
  bool _guideVisible = false;

  /// 同步是否在跑：P-02 的「立即同步」在跑时换成「同步中」并禁止重复触发。
  bool _syncing = false;
  bool _guideSkipped = false;
  List<String> _orderedItemIds = const <String>[];
  String? _selectedItemId;
  Future<List<OnboardAccount>>? _accounts;
  bool _importedBookmarks = false;

  /// 平台能否被系统浏览器打开（安卓 v0.1 还没接 url_launcher，返回 false，
  /// 页面据此隐藏「打开原平台」入口，不假装可用）。
  bool get _canOpenExternal =>
      !kIsWeb &&
      (io.Platform.isWindows || io.Platform.isMacOS || io.Platform.isLinux);

  @override
  void initState() {
    super.initState();
    _destination = widget.initialDestination;
    _bridge = widget.syncBridge ?? BilibiliSyncBridge(graph: widget.graph);
    _bootstrap();
  }

  @override
  void dispose() {
    _banners.dispose();
    _tagEditRequests.dispose();
    _detailReloadRequests.dispose();
    _searchFocusRequests.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    final ItemPage page = await widget.graph.items.query(
      const ItemQuery(limit: 500),
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _booted = true;
      _orderedItemIds = page.items
          .map((Item item) => item.id)
          .toList(growable: false);
      _guideVisible =
          widget.showGuideOnEmpty && !_guideSkipped && _orderedItemIds.isEmpty;
    });
  }

  Future<void> _refreshItemIds() async {
    final ItemPage page = await widget.graph.items.query(
      const ItemQuery(limit: 500),
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _orderedItemIds = page.items
          .map((Item item) => item.id)
          .toList(growable: false);
      if (_selectedItemId != null &&
          !_orderedItemIds.contains(_selectedItemId)) {
        _selectedItemId = null;
      }
    });
  }

  String _text(String key) => appCopyText(key);

  // ---------------------------------------------------------------- 布局

  @override
  Widget build(BuildContext context) {
    if (!_booted) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_guideVisible) {
      // P-01 引导页自身不带 Scaffold；由外壳补上，否则页面没有 Material
      // 背景、文字会继承 MaterialApp 的红色兜底样式（黄下划线）。
      return Scaffold(body: _guide());
    }
    final bool wide = MediaQuery.sizeOf(context).width >= _wideBreakpoint;
    final Widget content = Column(
      children: <Widget>[
        P24GlobalFeedbackLayer(
          copy: _loginCopy,
          controller: _banners,
          onRelogin: _reloginExpired,
        ),
        Expanded(child: _body(wide)),
      ],
    );
    final Scaffold shell = Scaffold(
      body: SafeArea(
        child: wide
            ? Row(
                children: <Widget>[
                  _sidebar(),
                  const VerticalDivider(width: 1),
                  Expanded(child: content),
                ],
              )
            : content,
      ),
      bottomNavigationBar: wide ? null : _bottomBar(),
    );
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyJ): () => _moveSelection(1),
        const SingleActivator(LogicalKeyboardKey.keyK): () =>
            _moveSelection(-1),
        const SingleActivator(LogicalKeyboardKey.enter): _openSelectedDetail,
        const SingleActivator(LogicalKeyboardKey.keyO): _openSelectedOnPlatform,
        const SingleActivator(LogicalKeyboardKey.keyT): _requestEditTags,
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            _focusSearch,
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true):
            _focusSearch,
      },
      child: Focus(autofocus: true, child: shell),
    );
  }

  Widget _guide() {
    return P01GuidePage(
      copy: _onboardCopy,
      libraryItemCount: _orderedItemIds.length,
      firstRunDone: false,
      bookmark: _bookmarkCard(),
      onConnect: () {
        setState(() {
          _guideSkipped = true;
          _guideVisible = false;
        });
        _openOverview();
      },
      onImportBookmarks: () {
        setState(() {
          _guideSkipped = true;
          _guideVisible = false;
        });
        _pushImport();
      },
      onSkip: () {
        setState(() {
          _guideVisible = false;
          _guideSkipped = true;
        });
      },
    );
  }

  OnboardBookmarkCard _bookmarkCard() => OnboardBookmarkCard(
    state: _importedBookmarks
        ? OnboardBookmarkState.imported
        : OnboardBookmarkState.none,
    itemCount: _orderedItemIds.length,
  );

  Widget _sidebar() {
    final CmpPalette palette = cmpPaletteOf(context);
    return Container(
      width: 208,
      color: palette.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: 12),
          for (final ShellDestination destination in ShellDestination.values)
            _SidebarItem(
              destination: destination,
              selected: _destination == destination,
              onTap: () => _goTo(destination),
            ),
        ],
      ),
    );
  }

  Widget _bottomBar() {
    return NavigationBar(
      selectedIndex: _destination.index,
      onDestinationSelected: (int index) =>
          _goTo(ShellDestination.values[index]),
      destinations: <Widget>[
        for (final ShellDestination destination in ShellDestination.values)
          NavigationDestination(
            icon: Icon(destination.icon),
            selectedIcon: Icon(destination.selectedIcon),
            label: _text(destination.tabKey),
          ),
      ],
    );
  }

  void _goTo(ShellDestination destination) {
    setState(() {
      _destination = destination;
      if (destination != ShellDestination.inbox) {
        _selectedItemId = null;
      }
    });
  }

  Widget _body(bool wide) {
    switch (_destination) {
      case ShellDestination.inbox:
        final Widget list = P08InboxPage(deps: _deps);
        if (!wide || _selectedItemId == null) {
          return list;
        }
        return Row(
          children: <Widget>[
            Expanded(child: list),
            const VerticalDivider(width: 1),
            SizedBox(width: _detailPanelWidth, child: _detailPanel()),
          ],
        );
      case ShellDestination.search:
        return P11SearchPage(
          deps: _deps,
          autofocusSearch: true,
          focusRequests: _searchFocusRequests,
        );
      case ShellDestination.import:
        return _overviewBody();
      case ShellDestination.settings:
        return _accountsBody();
    }
  }

  Widget _detailPanel() {
    return Column(
      children: <Widget>[
        Align(
          alignment: Alignment.centerRight,
          child: IconButton(
            tooltip: _text('btn.close'),
            onPressed: () => setState(() => _selectedItemId = null),
            icon: const Icon(Icons.close),
          ),
        ),
        Expanded(
          child: P09ItemDetailPage(
            deps: _deps,
            itemId: _selectedItemId!,
            editTagsRequests: _tagEditRequests,
            reloadRequests: _detailReloadRequests,
          ),
        ),
      ],
    );
  }

  /// 外壳级依赖对象只建一次：页面按对象身份判断是否要重载，每帧新建会让
  /// 列表反复重查。
  late final CollectDeps _deps = _buildDeps();

  CollectDeps _buildDeps() => CollectDeps(
    graph: widget.graph,
    searchHistory: _searchHistory,
    writeCapablePlatforms: widget.graph.writeExecutors.keys.toSet(),
    onOpenDetail: _openDetail,
    onGoConnect: () => _goTo(ShellDestination.import),
    onGoImportBookmarks: _pushImport,
    onGoSync: () => _goTo(ShellDestination.import),
    onCopyLink: _copyLink,
    onOpenItemUrl: _canOpenExternal ? _openItemUrl : null,
    // 平台搜索页需要按标题拼 URL，v0.1 不猜；先不给替代入口，页面隐藏该项。
    onOpenItemSearchUrl: null,
    onTagsChanged: _onTagsChanged,
    onAddToCollection: _openAddToCollection,
  );

  /// 多选「加入集合」：打开集合选择器，写入在弹层里完成（#96）。
  ///
  /// 选择器只吃两个仓储接口 + contentKey（假仓储可直接注入，见
  /// test/pages/collect/p08_add_to_collection_test.dart），这里把装配图里的
  /// 集合仓储与条目仓储递进去。取消返回 null，页面不提示。
  Future<AddToCollectionResult?> _openAddToCollection(Set<String> contentKeys) {
    return AddToCollectionSheet(
      copy: const CollectCopy.standard(),
      collections: widget.graph.collections,
      items: widget.graph.items,
      contentKeys: contentKeys,
    ).show(context);
  }

  Widget _overviewBody() {
    _accounts ??= _loadAccounts();
    return FutureBuilder<List<OnboardAccount>>(
      future: _accounts,
      builder:
          (BuildContext context, AsyncSnapshot<List<OnboardAccount>> snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return P02PlatformOverviewPage(
              copy: _onboardCopy,
              accounts: snapshot.data!,
              bookmark: _bookmarkCard(),
              onOpenPlatform: _openPlatform,
              onRelogin: _openPlatform,
              syncing: _syncing,
              onSyncNow: _startSyncFlow,
              onOpenBookmark: _pushImport,
            );
          },
    );
  }

  Widget _accountsBody() {
    _accounts ??= _loadAccounts();
    return FutureBuilder<List<OnboardAccount>>(
      future: _accounts,
      builder:
          (BuildContext context, AsyncSnapshot<List<OnboardAccount>> snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return P20AccountsPage(
              copy: _onboardCopy,
              accounts: snapshot.data!,
              onAddAccount: () => _goTo(ShellDestination.import),
              onRelogin: _openPlatform,
            );
          },
    );
  }

  Future<List<OnboardAccount>> _loadAccounts() async {
    final List<OnboardAccount> declared = <OnboardAccount>[
      for (final Platform platform in const <Platform>[
        Platform.bilibili,
        Platform.zhihu,
        Platform.tieba,
        Platform.xiaohongshu,
        Platform.xiaoheihe,
      ])
        OnboardAccount(
          platform: platform,
          status: OnboardAccountStatus.disconnected,
          credentialKeyName: '${platform.wire}.cookie',
        ),
    ];
    final List<OnboardAccount> resolved = await OnboardAccountDirectory(
      widget.graph,
    ).resolve(declared);
    // #69 走查登记：只有已接入/已过期账号才填凭证键名，与 P-20 的展示门控
    // 一致；未接入平台留空，避免「状态未接入却展示凭证键名」的矛盾。
    return <OnboardAccount>[
      for (final OnboardAccount account in resolved)
        account.status == OnboardAccountStatus.connected ||
                account.status == OnboardAccountStatus.expired
            ? account
            : _withoutCredentialKey(account),
    ];
  }

  OnboardAccount _withoutCredentialKey(OnboardAccount account) =>
      OnboardAccount(
        platform: account.platform,
        status: account.status,
        displayName: account.displayName,
        avatarUrl: account.avatarUrl,
        lastSyncAt: account.lastSyncAt,
        writeAllowed: account.writeAllowed,
        sourceItemCount: account.sourceItemCount,
      );

  // ------------------------------------------------------------ 跨页跳转

  void _openDetail(String itemId) {
    final bool wide = MediaQuery.sizeOf(context).width >= _wideBreakpoint;
    if (wide) {
      setState(() => _selectedItemId = itemId);
      return;
    }
    _showDetailDrawer(itemId);
  }

  Future<void> _showDetailDrawer(
    String itemId, {
    bool requestEditTags = false,
  }) async {
    bool editScheduled = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        if (requestEditTags && !editScheduled) {
          // 抽屉页挂载后再请求编辑标签，避免监听还没注册就错过这次请求。
          editScheduled = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              _tagEditRequests.value++;
            }
          });
        }
        return P09ItemDetailPage(
          deps: _deps,
          itemId: itemId,
          asDrawer: true,
          editTagsRequests: _tagEditRequests,
          reloadRequests: _detailReloadRequests,
        );
      },
    );
    await _refreshItemIds();
  }

  void _openOverview() {
    _goTo(ShellDestination.import);
    _refreshAccounts();
  }

  void _refreshAccounts() {
    setState(() {
      _accounts = _loadAccounts();
    });
  }

  Future<void> _pushImport() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => _ImportRoute(deps: _importDeps()),
      ),
    );
    await _refreshItemIds();
    _refreshAccounts();
  }

  ImportDeps _importDeps() => ImportDeps(
    graph: widget.graph,
    source: widget.importSource ?? const DesktopBookmarkSource(),
    onPreviewReady: _pushPreview,
    onResultReady: _pushImportResult,
    onViewBookmarks: () => _popToShell(ShellDestination.inbox),
    onImportAgain: () => _popToShell(ShellDestination.import),
    onCancel: () => Navigator.of(context).maybePop(),
  );

  void _pushPreview(BookmarkParseResult parsed) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            _PreviewRoute(deps: _importDeps(), parsed: parsed),
      ),
    );
  }

  void _pushImportResult(ImportOutcome outcome) {
    _importedBookmarks = true;
    _accounts = null;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            _ResultPageRoute(deps: _importDeps(), outcome: outcome),
      ),
    );
  }

  void _popToShell(ShellDestination destination) {
    _goTo(destination);
    Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
    _refreshItemIds();
    _refreshAccounts();
  }

  Future<void> _openPlatform(OnboardAccount account) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            _LoginRoute(copy: _loginCopy, platform: account.platform),
      ),
    );
    _refreshAccounts();
  }

  void _reloginExpired() {
    _openOverview();
  }

  // ------------------------------------------------------------- 同步流程

  Future<void> _startSyncFlow() async {
    if (_syncing) {
      // P-02 的按钮在同步中不接受第二次触发（与 P-06 同源状态）。
      return;
    }
    setState(() => _syncing = true);
    final ShellFolderResult result = await _bridge.folders(Platform.bilibili);
    if (!mounted) {
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => _ScopeRoute(
          copy: _onboardCopy,
          folders: result.folders,
          foldersFailed: result.failed,
          onBack: () => Navigator.of(context).maybePop(),
          onRetry: () {
            Navigator.of(context).maybePop();
            _startSyncFlow();
          },
          onStart: (OnboardSyncSelection selection) {
            final OnboardSyncController? controller = _bridge.create(
              selection,
              result.folders,
            );
            if (controller == null) {
              return;
            }
            Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (BuildContext context) => _ProgressRoute(
                  copy: _onboardCopy,
                  controller: controller,
                  onDone: (OnboardSyncOutcome outcome) {
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute<void>(
                        builder: (BuildContext context) => _SyncResultRoute(
                          copy: _onboardCopy,
                          outcome: outcome,
                          onDone: () => _popToShell(ShellDestination.inbox),
                        ),
                      ),
                    );
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
    await _refreshItemIds();
    _refreshAccounts();
    if (mounted) {
      setState(() => _syncing = false);
    }
  }

  // ------------------------------------------------------------- 键盘导航

  bool get _typing =>
      FocusManager.instance.primaryFocus?.context?.widget is EditableText;

  Future<void> _moveSelection(int delta) async {
    if (_typing) {
      return;
    }
    if (_orderedItemIds.isEmpty) {
      await _refreshItemIds();
      if (_orderedItemIds.isEmpty) {
        return;
      }
    }
    int index = _selectedItemId == null
        ? -1
        : _orderedItemIds.indexOf(_selectedItemId!);
    index = (index + delta).clamp(0, _orderedItemIds.length - 1);
    final String itemId = _orderedItemIds[index];
    setState(() => _selectedItemId = itemId);
  }

  Future<void> _openSelectedDetail() async {
    if (_typing) {
      return;
    }
    if (_selectedItemId == null) {
      await _moveSelection(1);
      if (!mounted || _selectedItemId == null) {
        return;
      }
    }
    final bool wide = MediaQuery.sizeOf(context).width >= _wideBreakpoint;
    if (wide) {
      return;
    }
    await _showDetailDrawer(_selectedItemId!);
  }

  Future<void> _openSelectedOnPlatform() async {
    if (_typing || !_canOpenExternal || _selectedItemId == null) {
      return;
    }
    final Item? item = await widget.graph.items.getById(_selectedItemId!);
    if (item == null) {
      return;
    }
    final String target = item.jumpUrl.isEmpty ? item.url : item.jumpUrl;
    await _openItemUrl(item);
    if (target.isEmpty) {
      return;
    }
  }

  /// T：在当前条目详情里编辑标签（宽屏右栏已展示则直接弹窗；窄屏先开详情
  /// 抽屉再弹窗）。标签编辑弹窗只由 P-09 实现一份，外壳只发请求。
  Future<void> _requestEditTags() async {
    if (_typing) {
      return;
    }
    if (_selectedItemId == null) {
      await _moveSelection(1);
      if (!mounted || _selectedItemId == null) {
        return;
      }
    }
    final bool wide = MediaQuery.sizeOf(context).width >= _wideBreakpoint;
    if (wide) {
      // 详情页可能在这一帧才挂载，等首帧结束再发请求，确保监听已注册。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _tagEditRequests.value++;
        }
      });
      WidgetsBinding.instance.ensureVisualUpdate();
      return;
    }
    await _showDetailDrawer(_selectedItemId!, requestEditTags: true);
  }

  void _focusSearch() {
    if (_typing) {
      return;
    }
    _goTo(ShellDestination.search);
    // 首次进入时 P-11 由 autofocusSearch 聚焦；已在搜索页时靠这次请求再聚焦。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _searchFocusRequests.value++;
      }
    });
  }

  /// #83：P-08 多选加标签写库成功后，若当前详情正是被改的条目之一，
  /// 通知它原地重载（选中条目与滚动位置保留）。
  void _onTagsChanged(Set<String> itemIds) {
    final String? selected = _selectedItemId;
    if (selected != null && itemIds.contains(selected)) {
      _detailReloadRequests.value++;
    }
  }

  // ---------------------------------------------------------------- 动作

  Future<void> _copyLink(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
  }

  Future<void> _openItemUrl(Item item) async {
    final String target = item.jumpUrl.isEmpty ? item.url : item.jumpUrl;
    if (target.isEmpty) {
      return;
    }
    try {
      if (io.Platform.isWindows) {
        await io.Process.start('explorer.exe', <String>[target]);
      } else if (io.Platform.isMacOS) {
        await io.Process.start('open', <String>[target]);
      } else if (io.Platform.isLinux) {
        await io.Process.start('xdg-open', <String>[target]);
      }
    } on io.ProcessException {
      // 打开失败不弹窗打扰；页面已有复制链接兜底。
    }
  }
}

/// 侧栏一项。
class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final ShellDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? palette.surface2 : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                selected ? destination.selectedIcon : destination.icon,
                size: 20,
                color: selected ? palette.text : palette.muted,
              ),
              const SizedBox(width: 10),
              Text(
                appCopyText(destination.labelKey),
                style: TextStyle(
                  color: selected ? palette.text : palette.muted,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// P-03 扫码登录 / P-04 WebView 登录的路由包装。
class _LoginRoute extends StatelessWidget {
  const _LoginRoute({required this.copy, required this.platform});

  final LoginCopy copy;
  final Platform platform;

  @override
  Widget build(BuildContext context) {
    final bool webview =
        platform == Platform.xiaohongshu || platform == Platform.xiaoheihe;
    return Scaffold(
      body: SafeArea(
        child: webview
            ? P04WebviewLoginPage(
                copy: copy,
                platform: platform,
                url: platform == Platform.xiaohongshu
                    ? 'https://www.xiaohongshu.com/login'
                    : 'https://www.xiaoheihe.cn/',
                capability: defaultLoginWebviewCapability(),
                onClose: () => Navigator.of(context).maybePop(),
                onLoggedIn: () => Navigator.of(context).maybePop(),
              )
            : P03QrLoginPage(
                copy: copy,
                platform: platform,
                onCancel: () => Navigator.of(context).maybePop(),
                onSwitchLoginMode: () {},
                onLoggedIn: () => Navigator.of(context).maybePop(),
              ),
      ),
    );
  }
}

/// P-16 选择来源路由。
class _ImportRoute extends StatelessWidget {
  const _ImportRoute({required this.deps});

  final ImportDeps deps;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => Navigator.of(context).maybePop()),
      ),
      body: SafeArea(child: P16ImportPage(deps: deps)),
    );
  }
}

/// P-17 预览路由。
class _PreviewRoute extends StatelessWidget {
  const _PreviewRoute({required this.deps, required this.parsed});

  final ImportDeps deps;
  final BookmarkParseResult parsed;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => Navigator.of(context).maybePop()),
      ),
      body: SafeArea(
        child: P17PreviewPage(deps: deps, parsed: parsed),
      ),
    );
  }
}

/// P-18 导入结果路由。
class _ResultPageRoute extends StatelessWidget {
  const _ResultPageRoute({required this.deps, required this.outcome});

  final ImportDeps deps;
  final ImportOutcome outcome;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => Navigator.of(context).maybePop()),
      ),
      body: SafeArea(
        child: P18ResultPage(deps: deps, outcome: outcome),
      ),
    );
  }
}

/// P-05 同步范围路由。
class _ScopeRoute extends StatelessWidget {
  const _ScopeRoute({
    required this.copy,
    required this.folders,
    required this.foldersFailed,
    required this.onBack,
    required this.onRetry,
    required this.onStart,
  });

  final OnboardCopy copy;
  final List<SyncFolderView> folders;
  final bool foldersFailed;
  final VoidCallback onBack;
  final VoidCallback onRetry;
  final void Function(OnboardSyncSelection selection) onStart;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(leading: BackButton(onPressed: onBack)),
      body: SafeArea(
        child: P05SyncScopePage(
          copy: copy,
          folders: folders,
          likes: const <OnboardLikeScope>[],
          foldersFailed: foldersFailed,
          onRetryFolders: onRetry,
          onBackToPlatforms: onBack,
          onStart: onStart,
        ),
      ),
    );
  }
}

/// P-06 同步进度路由：进页即启动，跑完转 P-07。
class _ProgressRoute extends StatefulWidget {
  const _ProgressRoute({
    required this.copy,
    required this.controller,
    required this.onDone,
  });

  final OnboardCopy copy;
  final OnboardSyncController controller;
  final void Function(OnboardSyncOutcome outcome) onDone;

  @override
  State<_ProgressRoute> createState() => _ProgressRouteState();
}

class _ProgressRouteState extends State<_ProgressRoute> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
    if (!widget.controller.started) {
      // start() 由宿主触发，页面只做展示（见 #59 的控制器口径）。
      unawaited(widget.controller.start());
    }
  }

  void _onChanged() {
    if (!mounted) {
      return;
    }
    setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: P06SyncProgressPage(
          copy: widget.copy,
          controller: widget.controller,
          onFinished: widget.onDone,
          onCancel: () => Navigator.of(context).maybePop(),
          onRetryLater: () => Navigator.of(context).maybePop(),
        ),
      ),
    );
  }
}

/// P-07 同步结果路由。
class _SyncResultRoute extends StatelessWidget {
  const _SyncResultRoute({
    required this.copy,
    required this.outcome,
    required this.onDone,
  });

  final OnboardCopy copy;
  final OnboardSyncOutcome outcome;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: P07SyncResultPage(
          copy: copy,
          outcome: outcome,
          onGoInbox: onDone,
          onClose: onDone,
        ),
      ),
    );
  }
}
