import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'adapters.dart';
import 'content/zhihu_content.dart';
import 'features/reader/zhihu_reader_page.dart';
import 'features/reader/zhihu_reader_strings.dart';
import 'api.dart';
import 'data_privacy.dart';
import 'http_transport.dart';
import 'item_detail.dart';
import 'link_add.dart';
import 'login_webview.dart';
import 'models.dart';
import 'notifications.dart';
import 'search.dart';
import 'settings_storage.dart';
import 'storage.dart';
import 'sync_units.dart';
import 'tag_management.dart';
import 'trash.dart';
import 'ui/theme/app_theme.dart';
import 'ui/theme/tokens.dart';
import 'ui/widgets/cmp.dart';

// ── V2 20 屏骨架（占位版）──────────────────────────────────────────

/// `search.placeholder`：收藏箱搜索框占位提示（#243 登记）。
///
/// 七类搜索范围，按 #181 §2.1 的「用户看到的叫法」逐字写。**按名引用 #243
/// 登记的键，不自己拼字符串**——#221 留下后由本卡一并收口。
const String searchPlaceholder = '搜索标题、正文、作者、备注、标签、来源收藏夹或平台';
// 每屏保留：标题、主列表/空态、入口按钮。第二轮起逐屏填真实组件。

// ── 本文件用到的文案键（#241 收口：界面上的中文一律按名引用，不写内联字面量）──
//
// 只放「本文件自己声明、别处没有」的那些。凡 `link_add.dart` / `tag_management.dart`
// / `trash.dart` / `sync_units.dart` / `data_privacy.dart` / `notifications.dart`
// 已经声明过同 key 同文案的常量，直接引用那一份，不在这里再抄一遍
// ——同一个键只留一条声明路径。

/// `nav.inbox`：应用标题、收藏箱页标题、启动页字样。
const String navInbox = '收藏箱';

/// 应用英文名（侧栏主标、关于页使用）。
const String appName = 'BookmarkHub';

/// 侧栏品牌副标。
const String brandTagline = '收藏聚合工具';

/// 收藏箱宽屏右栏未选中时的空态。
const String inboxSelectTitle = '条目详情';
const String inboxSelectDesc = '从左侧选择一条收藏查看详情';

/// 收藏箱页头副标：已加载条数。
String inboxCountText(int count) => '共 $count 条收藏';

/// 收藏箱平台筛选的「全部」项。
///
/// `nav.chip.all`：沿用文案库既有键，避免再登记一条同义文案。
const String platformFilterAll = '全部';

/// 收藏箱筛选后的数量：命中条数 / 全部条数。
String inboxFilteredCountText(int visible, int total) =>
    '$visible / $total 条收藏';

/// 平台筛选 key：优先用内部标识，旧数据没有标识时退回展示名。
String platformFilterKey(FavEntry entry) =>
    entry.platformKey.isNotEmpty ? entry.platformKey : entry.platform;

/// `nav.settings`：设置页标题与侧栏入口。
const String navSettings = '设置';

/// `nav.more`：侧栏与「更多」页入口。
const String navMore = '更多';

/// `btn.clear_input`：搜索框清除按钮的提示。
const String btnClearInput = '清除';

/// `btn.dismiss_hint`：检索提示条的关闭按钮。
const String btnDismissHint = '关闭提示';

/// `btn.view_card`：卡片视图分段。
const String btnViewCard = '卡片';

/// `btn.view_table`：表格视图分段。
const String btnViewTable = '表格';

/// `empty.inbox_v2.title`：收藏箱空态标题。
const String emptyInboxV2Title = '还没有收藏';

/// `empty.folders.desc`：收藏箱空态说明。
const String emptyFoldersDesc = '去同步单元添加收藏夹，把各平台的收藏汇总到这里。';

/// `btn.sync_now`：收藏箱空态的主按钮。
const String btnSyncNow = '立即同步';

/// `empty.search.title`：筛选后无结果。
const String emptySearchTitle = '没有找到匹配的条目';

/// `guide.column_title`：表格视图表头「标题」。
const String guideColumnTitle = '标题';

/// `guide.field_platform`：表格视图表头「平台」。
const String guideFieldPlatform = '平台';

/// `detail.field_folder`：表格视图表头「来源夹」。
const String detailFieldFolder = '来源夹';

/// `guide.field_time`：表格视图表头「收藏时间」。
const String guideFieldTime = '收藏时间';

/// `fail.load_pull_retry`：收藏夹页加载失败。
const String failLoadPullRetry = '加载失败，下拉重试';

/// `empty.folders.title`：收藏夹页空态。
const String emptyFoldersTitle = '还没有收藏夹';

/// `fail.load`：播放页加载失败。
const String failLoad = '加载失败';

/// `detail.video_placeholder`：视频详情占位。
const String detailVideoPlaceholder = '视频详情（播放直链，占位）';

/// `platform.bilibili`：登录平台显示名。
const String platformBilibiliLabel = 'B站';

/// `platform.zhihu`：登录平台显示名。
const String platformZhihuLabel = '知乎';

/// `platform.xiaoheihe`：登录平台显示名。
const String platformXiaoheiheLabel = '小黑盒';

/// `btn.paste_cookie_first`：未输入时的提示。
const String btnPasteCookieFirst = '先粘贴 Cookie';

/// `status.validating`：登录态校验中。
const String statusValidating = '正在校验…';

/// `btn.login`：登录主按钮。
const String btnLogin = '登录';

/// `set.theme`：设置页入口。
const String setTheme = '主题';

/// `nav.sync_units_manage`：设置页入口。
const String navSyncUnitsManage = '同步单元管理';

/// `settings.add_platform_login`：设置页登录其他平台入口。
const String settingsAddPlatformLogin = '登录其他平台';

/// `nav.network_diag`：设置页入口与诊断页标题。
const String navNetworkDiag = '网络与诊断';

/// `btn.logout`：设置页入口。
const String btnLogout = '退出登录';

/// `nav.about`：设置页入口与关于页标题。
const String navAbout = '关于';

/// `diag.panel_placeholder`：诊断面板占位。
const String diagPanelPlaceholder = '诊断面板（占位：连接测试/域名/延迟）';

/// `nav.inbox_pending`：待整理页标题。
const String navInboxPending = '待整理';

/// `status.placeholder`：占位页正文。
const String statusPlaceholder = '占位';

/// `nav.history`：历史页标题。
const String navHistory = '历史';

/// `nav.guide`：更多页入口。
const String navGuide = '使用指南';

/// `nav.faq`：更多页入口。
const String navFaq = '常见问题';

/// `btn.check_update`：更多页入口。
const String btnCheckUpdate = '检查更新';

// ── #252：带占位符的文案常量（值逐字等于 copy/ui-strings.json 的登记文案）──

/// `empty.sync_last`：上次同步时间。
const String emptySyncLast = '上次同步：{lastSyncAt}';

/// `item.row_folder`：列表行副标题里的来源夹段。
const String itemRowFolder = '{sourceFolderName} · ';

/// `fail.not_logged_in_sync`：还没登录就同步。
const String failNotLoggedInSync = '还没登录{platform}，先完成登录再来同步吧。';

/// `fail.auth_expired_pc_android`：登录过期（PC 与安卓两端）。
const String failAuthExpiredPcAndroid = '{platform}的登录状态已过期，请重新登录一次。';

/// `fail.rate_limited_30min_long`：平台限流（长版）。
const String failRateLimited30minLong = '{platform}暂时限制了访问，请过 30 分钟再试，别连着重试。';

/// `login.login_platform`：登录页标题。
const String loginLoginPlatform = '登录 {label}';

/// `unit.folder_fallback`：视频详情页标题（收藏夹 ID）。
const String unitFolderFallback = '收藏夹 {folderId}';

/// 首页导航项：标签与图标只在这里定义一次，左侧栏与底部栏共用。
class _NavItem {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const List<_NavItem> _navItems = <_NavItem>[
  _NavItem(label: navInbox, icon: Icons.inbox, selectedIcon: Icons.inbox),
  _NavItem(label: navSyncUnits, icon: Icons.repeat, selectedIcon: Icons.repeat),
  _NavItem(
      label: navSettings, icon: Icons.settings, selectedIcon: Icons.settings),
  _NavItem(
      label: navMore, icon: Icons.more_horiz, selectedIcon: Icons.more_horiz),
];

/// 首页外壳：宽度 ≥600dp 用左侧栏，<600dp 用底部栏，两套共用同一份导航项。
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.storage,
    required this.client,
    this.loadEntries,
    this.syncRepository,
    this.trashRepository,
    this.storageSettings,
    this.notificationSettings,
    this.permissionGateway,
    this.tagRepository,
    this.dataPrivacyController,
    this.onLoggedOut,
    this.linkAddRepository,
    this.searchEntries,
    this.renameItemTitle,
    this.zhihuContentSource,
    this.themeMode,
    this.onThemeModeChange,
  });

  final AccountStorage storage;
  final ApiClient client;

  /// 收藏箱数据加载器；测试可注入，默认真实拉取。
  final Future<List<FavEntry>> Function()? loadEntries;

  /// 数据层检索（#221）；为空则退回对已加载列表做内存过滤。
  final Future<SearchOutcome> Function(String keyword)? searchEntries;

  /// 按行主键改条目标题（#232）；为空则详情页不显示改标题入口。
  final Future<int> Function(String rowId, String newTitle)? renameItemTitle;

  /// 知乎正文内容源（按需抓取 + 离线缓存）；为空时知乎阅读页只显示摘要。
  final ZhihuContentSource? zhihuContentSource;

  /// 同步单元仓库；测试可注入，默认内存态实现。
  final SyncUnitRepository? syncRepository;

  /// 回收站仓库；测试可注入，默认内存态实现。
  final TrashRepository? trashRepository;

  /// 存储设置仓库；测试可注入，默认内存态实现。
  final StorageSettingsRepository? storageSettings;

  /// 通知设置与权限；测试可注入，默认内存实现。
  final NotificationSettingsRepository? notificationSettings;
  final NotificationPermissionGateway? permissionGateway;

  /// 标签仓库；测试可注入，默认内存实现。
  final TagRepository? tagRepository;

  /// 手动添加链接的存储（#199）。
  final LinkAddRepository? linkAddRepository;

  /// 数据与隐私控制器；测试可注入。
  final DataPrivacyController? dataPrivacyController;

  /// 退出登录后的回调（由启动分流决定回到登录页）。
  final VoidCallback? onLoggedOut;

  /// 当前主题档（跟随系统 / 浅色 / 深色），由 [AppRoot] 注入。
  final ThemeMode? themeMode;

  /// 设置页切换主题时的回调。
  final ValueChanged<ThemeMode>? onThemeModeChange;

  @override
  State<HomePage> createState() => _HomePageState();
}

/// focus 环：2px 外环 + 2px 偏移（规格 §4.2）。
///
/// 偏移的实现方式：外环画在一个容器上，子控件内缩 `ringOffset`，
/// 环与内容之间就空出 `ringOffset`。
///
/// **不聚焦时直接返回子控件**——零布局影响。否则常态下多一层 Padding，
/// `NavigationRail` 的宽度会从 240 变成 236，`home_shell_test` 会红。
///
/// **`ringKey` 落在最外层 `Container` 上**（不是本组件本身）：
/// 验收测试用 `tester.widget<Container>(find.byKey(...))` 取环，
/// key 若挂在本组件上会类型转换失败。
class _FocusRing extends StatelessWidget {
  const _FocusRing({
    required this.focused,
    required this.ringKey,
    required this.borderRadius,
    required this.child,
  });

  final bool focused;
  final Key ringKey;
  final BorderRadius borderRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!focused) return child;
    return Container(
      key: ringKey,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        border: Border.all(
          color: Theme.of(context).focusColor,
          width: AppFocus.ringWidth,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppFocus.ringOffset),
        child: child,
      ),
    );
  }
}

class _HomePageState extends State<HomePage> {
  int _tab = 0;

  /// 左栏 / 底部栏是否处于键盘聚焦态（规格 §4.2 的 focus 环）。
  bool _railFocused = false;
  bool _barFocused = false;

  // 页面只建一次：切宽度、切 tab 都复用同一批子树，不重建整棵树。
  late final List<Widget> _pages;
  final GlobalKey _pagesKey = GlobalKey(debugLabel: 'home-pages');
  final ValueNotifier<int> _syncUnitsTick = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _pages = <Widget>[
      CollectHomePage(
        client: widget.client,
        loadEntries: widget.loadEntries,
        syncRepository: widget.syncRepository,
        linkAddRepository: widget.linkAddRepository,
        searchEntries: widget.searchEntries,
        renameItemTitle: widget.renameItemTitle,
        zhihuContentSource: widget.zhihuContentSource,
      ),
      SyncUnitsPage(
        client: widget.client,
        repository: widget.syncRepository,
        refreshSignal: _syncUnitsTick,
      ),
      SettingsPage(
        storage: widget.storage,
        client: widget.client,
        trashRepository: widget.trashRepository ?? InMemoryTrashRepository(),
        storageSettings:
            widget.storageSettings ?? InMemoryStorageSettingsRepository(),
        notificationSettings: widget.notificationSettings ??
            InMemoryNotificationSettingsRepository(),
        permissionGateway: widget.permissionGateway ??
            const NoopNotificationPermissionGateway(),
        tagRepository: widget.tagRepository,
        dataPrivacyController: widget.dataPrivacyController,
        onLoggedOut: widget.onLoggedOut,
        themeMode: widget.themeMode,
        onThemeModeChange: widget.onThemeModeChange,
        onOpenSyncUnits: () => _selectTab(1),
      ),
      const MorePage(),
    ];
  }

  void _selectTab(int index) {
    if (index == 1) _syncUnitsTick.value++;
    setState(() => _tab = index);
  }

  @override
  void dispose() {
    _syncUnitsTick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool wide = constraints.maxWidth >= kCmpRailBreakpoint;
        return Scaffold(
          body: Row(
            children: <Widget>[
              if (wide)
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: p.surface,
                    border: Border(right: BorderSide(color: p.line)),
                  ),
                  child: FocusableActionDetector(
                    onShowFocusHighlight: (bool show) =>
                        setState(() => _railFocused = show),
                    child: _FocusRing(
                      focused: _railFocused,
                      ringKey: const ValueKey<String>('rail-focus-ring'),
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      child: NavigationRail(
                        extended: true,
                        minExtendedWidth: 240,
                        groupAlignment: -1,
                        backgroundColor: p.surface,
                        leading: const _RailBrand(),
                        selectedIndex: _tab,
                        onDestinationSelected: _selectTab,
                        destinations: _navItems
                            .map((_NavItem item) => NavigationRailDestination(
                                  icon: Icon(item.icon),
                                  selectedIcon: Icon(item.selectedIcon),
                                  label: Text(item.label),
                                ))
                            .toList(),
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: IndexedStack(
                  key: _pagesKey,
                  index: _tab,
                  children: _pages,
                ),
              ),
            ],
          ),
          bottomNavigationBar: wide
              ? null
              : DecoratedBox(
                  decoration: BoxDecoration(
                    color: p.surface,
                    border: Border(top: BorderSide(color: p.line)),
                  ),
                  child: FocusableActionDetector(
                    onShowFocusHighlight: (bool show) =>
                        setState(() => _barFocused = show),
                    child: _FocusRing(
                      focused: _barFocused,
                      ringKey: const ValueKey<String>('bar-focus-ring'),
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      child: NavigationBar(
                        backgroundColor: p.surface,
                        selectedIndex: _tab,
                        onDestinationSelected: _selectTab,
                        destinations: _navItems
                            .map((_NavItem item) => NavigationDestination(
                                  icon: Icon(item.icon),
                                  selectedIcon: Icon(item.selectedIcon),
                                  label: item.label,
                                ))
                            .toList(),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}

/// 左侧栏品牌区：红色书签标 + 「收藏箱」+ 英文副标。
class _RailBrand extends StatelessWidget {
  const _RailBrand();

  @override
  Widget build(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 22),
      child: SizedBox(
        width: 204,
        child: Row(
          children: <Widget>[
            const CmpLogoMark(size: 30),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    appName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppTextSize.body,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.1,
                      color: p.text,
                    ),
                  ),
                  Text(
                    brandTagline,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: AppTextSize.xs, color: p.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 收藏箱主屏：搜索栏 + 卡片/表格切换 + 同步横幅 + 条目列表。
class CollectHomePage extends StatefulWidget {
  const CollectHomePage({
    super.key,
    required this.client,
    this.loadEntries,
    this.syncRepository,
    this.linkAddRepository,
    this.searchEntries,
    this.renameItemTitle,
    this.zhihuContentSource,
  });

  final ApiClient client;

  /// 测试可注入的数据加载器；默认走 [ApiClient.favoriteEntries]。
  final Future<List<FavEntry>> Function()? loadEntries;

  /// 同步单元仓库；用于详情页展示真实同步单元，不传则详情页不显示单元信息。
  final SyncUnitRepository? syncRepository;

  /// 手动添加链接的存储（#199）；为空则不显示「添加链接」入口。
  final LinkAddRepository? linkAddRepository;

  /// 数据层检索（#221）；为空则退回对已加载列表做内存过滤。
  final Future<SearchOutcome> Function(String keyword)? searchEntries;

  /// 按行主键改条目标题（#232）。返回受影响行数；为空则不显示改标题入口。
  ///
  /// 传进来的必须是 `ItemRepository.updateItemTitle` 这类**返回真实行数**的
  /// 实现——调用方据 `affected == 1` 判成败，命中 0 行**不算成功**。
  final Future<int> Function(String rowId, String newTitle)? renameItemTitle;

  /// 知乎正文内容源（按需抓取 + 离线缓存）；为空时知乎阅读页只显示摘要。
  final ZhihuContentSource? zhihuContentSource;

  @override
  State<CollectHomePage> createState() => _CollectHomePageState();
}

class _CollectHomePageState extends State<CollectHomePage> {
  late final Future<List<FavEntry>> Function() _load =
      widget.loadEntries ?? widget.client.favoriteEntries;

  final TextEditingController _search = TextEditingController();
  final ScrollController _cardScroll = ScrollController();
  final ScrollController _tableScroll = ScrollController();

  List<FavEntry> _entries = <FavEntry>[];
  List<SyncUnit> _syncUnits = <SyncUnit>[];
  bool _loading = true;
  Object? _loadError;
  String _keyword = '';
  String _platformFilter = '';
  bool _cardView = true;
  String? _selectedKey;
  bool _syncing = false;
  bool _syncFailed = false;
  DateTime? _lastSyncAt;
  double _cardOffset = 0;
  double _tableOffset = 0;

  /// 数据层检索的结果提示（#221）：**只在真被截断时才有**，不是常驻提示。
  List<String> _searchNotices = <String>[];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _search.dispose();
    _cardScroll.dispose();
    _tableScroll.dispose();
    super.dispose();
  }

  /// 按关键词检索（#221）：走数据层；没注入检索器时退回内存过滤。
  Future<void> _searchBy(String keyword) async {
    final String key = keyword.trim();
    if (key.isEmpty) {
      setState(() {
        _keyword = '';
        _searchNotices = <String>[];
      });
      return;
    }
    final Future<SearchOutcome> Function(String)? search = widget.searchEntries;
    if (search == null) {
      setState(() {
        _keyword = key;
        _searchNotices = <String>[];
      });
      return;
    }
    try {
      final SearchOutcome outcome = await search(key);
      if (!mounted) return;
      setState(() {
        _entries = outcome.entries;
        _keyword = key;
        _searchNotices = outcome.notices;
        _loading = false;
        _loadError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _keyword = key;
        _searchNotices = <String>[];
      });
    }
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final List<FavEntry> entries = await _load();
      if (!mounted) return;
      setState(() {
        _entries = entries;
        if (_platformFilter.isNotEmpty &&
            !entries.any(
                (FavEntry entry) => platformFilterKey(entry) == _platformFilter)) {
          _platformFilter = '';
        }
        _loading = false;
        _syncFailed = false;
        _lastSyncAt = DateTime.now();
      });
      unawaited(_loadSyncUnits());
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error;
        _syncFailed = true;
      });
    }
  }

  Future<void> _loadSyncUnits() async {
    final SyncUnitRepository? repository = widget.syncRepository;
    if (repository == null) return;
    try {
      final List<SyncUnit> units = await repository.loadUnits();
      if (!mounted) return;
      setState(() => _syncUnits = units);
    } catch (_) {
      // 同步单元读取失败不影响收藏箱主体展示。
    }
  }

  List<DetailSyncUnit> _detailSyncUnitsFor(FavEntry entry) {
    final String platformKey = platformFilterKey(entry);
    return _syncUnits
        .where((SyncUnit unit) {
          final bool samePlatform = entry.platformKey.isNotEmpty
              ? unit.platform.name == entry.platformKey
              : unit.platform.label == entry.platform ||
                  platformKey == entry.platform;
          if (!samePlatform) return false;
          if (entry.sourceFolderId.isNotEmpty) {
            return unit.folderId == entry.sourceFolderId;
          }
          if (entry.sourceFolderName.isNotEmpty) {
            return unit.folderName == entry.sourceFolderName;
          }
          return true;
        })
        .map((SyncUnit unit) => DetailSyncUnit(
              name: unit.name,
              lastSync: unit.rowSubtitle,
              failed: unit.status == SyncUnitStatus.failed,
            ))
        .toList();
  }

  Future<void> _sync() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      final List<FavEntry> entries = await _load();
      if (!mounted) return;
      setState(() {
        _entries = entries;
        _syncing = false;
        _syncFailed = false;
        _lastSyncAt = DateTime.now();
      });
      unawaited(_loadSyncUnits());
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _syncing = false;
        _syncFailed = true;
      });
    }
  }

  /// 「添加链接」：手动把平台收藏收进来（#199）。
  Future<void> _openAddLink() async {
    final LinkAddRepository? repository = widget.linkAddRepository;
    if (repository == null) return;
    final FavEntry? added = await showDialog<FavEntry>(
      context: context,
      builder: (BuildContext context) => AddLinkDialog(
        service: LinkAddService(repository),
        onOpenExisting: _openExistingEntry,
      ),
    );
    if (added == null || !mounted) return;
    await _reload();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(linkAddDone.replaceAll('{title}', added.title))),
    );
  }

  /// 打开一条已有条目的详情页（去重命中时「去看看」的落点）。
  void _openExistingEntry(FavEntry? entry) {
    if (entry == null || !mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => _detailPage(entry),
      ),
    );
  }

  String _entryKey(FavEntry entry) => entry.rowId.isNotEmpty
      ? 'row:${entry.rowId}'
      : '${entry.platformKey}:${entry.id}:${entry.contentType}';

  /// 点击收藏箱条目：宽屏在右侧阅读区打开，再点同一条取消选中；
  /// 窄屏/中屏整页进入详情页。
  void _openEntry(FavEntry entry) {
    final String key = _entryKey(entry);
    final bool wide = MediaQuery.sizeOf(context).width >= kCmpWideBreakpoint;
    if (wide) {
      setState(() => _selectedKey = _selectedKey == key ? null : key);
      return;
    }
    setState(() => _selectedKey = key);
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => _detailPage(entry),
      ),
    );
  }

  void _clearSelection() {
    if (_selectedKey == null) return;
    setState(() => _selectedKey = null);
  }

  Widget _detailPage(FavEntry entry,
      {bool embedded = false, VoidCallback? onClose}) {
    final String pageKey = _entryKey(entry);
    if (entry.platformKey == 'zhihu' || entry.platform == '知乎') {
      return ZhihuReaderPage(
        key: ValueKey<String>('zhihu-reader-$pageKey'),
        entry: entry,
        contentSource: widget.zhihuContentSource,
        embedded: embedded,
        onClose: embedded ? onClose : null,
        onRenameTitle: (String newTitle) async {
          final Future<int> Function(String, String)? save =
              widget.renameItemTitle;
          if (save == null) return false;
          final int affected = await save(entry.rowId, newTitle);
          if (affected != 1) return false;
          if (mounted) await _reload();
          return true;
        },
      );
    }
    final Widget detail = EntryDetailPage(
      key: ValueKey<String>('entry-detail-$pageKey'),
      embedded: embedded,
      entry: EntryDetail(
        title: entry.title,
        platform: entry.platform,
        // 标记从 FavEntry 传下去（#231 §5.2 第二根线）；rowId 供改标题定位到库行。
        titleMissing: entry.titleMissing,
        rowId: entry.rowId,
        author: entry.authorName,
        summary: entry.summary,
        coverUrl: entry.coverUrl,
        collectedAt: entry.collectedAt,
        timeUnknown: entry.collectedAt == null,
        sourceFolder: entry.sourceFolderName,
        syncUnits: _detailSyncUnitsFor(entry),
      ),
      // 改标题的落点（#232）：**返回是否真的写成功**，由详情页判成败。
      // 收藏箱这边只要刷新列表——重新从库里读（`_reload`），
      // **不从内存对象改**，所以标记的去留天然以库为准。
      onRenameTitle: (String newTitle) async {
        final Future<int> Function(String, String)? save = widget.renameItemTitle;
        if (save == null) return false;
        final int affected = await save(entry.rowId, newTitle);
        if (affected != 1) return false;
        if (mounted) await _reload();
        return true;
      },
    );
    if (!embedded || onClose == null) return detail;
    final CmpPalette p = cmpPaletteOf(context);
    return ColoredBox(
      color: p.surface,
      child: Column(
        children: <Widget>[
          Container(
            height: 54,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: p.line)),
            ),
            child: Row(
              children: <Widget>[
                Icon(Icons.bookmark_rounded, size: 18, color: p.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    entry.title.isEmpty ? itemPlaceholderTitle : entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppTextSize.body,
                      fontWeight: FontWeight.w600,
                      color: p.text,
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey<String>('reader-close-button'),
                  tooltip: zhihuReaderCloseTooltip,
                  onPressed: onClose,
                  icon: Icon(Icons.close_rounded, size: 20, color: p.text),
                ),
              ],
            ),
          ),
          Expanded(child: detail),
        ],
      ),
    );
  }

  void _switchView(bool card) {
    if (card == _cardView) return;
    _cardOffset = _cardScroll.hasClients ? _cardScroll.offset : _cardOffset;
    _tableOffset = _tableScroll.hasClients ? _tableScroll.offset : _tableOffset;
    setState(() => _cardView = card);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ScrollController controller = card ? _cardScroll : _tableScroll;
      final double target = card ? _cardOffset : _tableOffset;
      if (controller.hasClients && controller.offset != target) {
        controller.jumpTo(target);
      }
    });
  }

  List<FavEntry> get _visibleEntries => _entries
      .where((FavEntry entry) =>
          (_platformFilter.isEmpty ||
              platformFilterKey(entry) == _platformFilter) &&
          entry.matches(_keyword))
      .toList();

  /// 收藏箱页头/列表头部显示的数量：筛选时显示「命中 / 全部」。
  String? get _countText {
    if (_loading || _loadError != null || _entries.isEmpty) return null;
    final int visible = _visibleEntries.length;
    if (_platformFilter.isEmpty && _keyword.isEmpty) {
      return inboxCountText(_entries.length);
    }
    return inboxFilteredCountText(visible, _entries.length);
  }

  void _selectPlatform(String key) {
    if (_platformFilter == key) return;
    setState(() {
      _platformFilter = key;
      final FavEntry? selected = _selectedEntry;
      if (selected != null &&
          key.isNotEmpty &&
          platformFilterKey(selected) != key) {
        _selectedKey = null;
      }
    });
  }

  String _platformLabelOf(String key) {
    for (final FavEntry entry in _entries) {
      if (platformFilterKey(entry) == key) {
        return entry.platform;
      }
    }
    return platformLabels[key] ?? key;
  }

  Widget _buildPlatformFilter(BuildContext context) {
    if (_entries.isEmpty) return const SizedBox.shrink();
    final CmpPalette p = cmpPaletteOf(context);
    final Map<String, int> counts = <String, int>{};
    for (final FavEntry entry in _entries) {
      final String key = platformFilterKey(entry);
      counts[key] = (counts[key] ?? 0) + 1;
    }
    final List<String> keys = counts.keys.toList()
      ..sort((String a, String b) {
        const List<String> order = <String>[
          'bilibili',
          'zhihu',
          'xiaoheihe',
          'xiaohongshu',
          'tieba',
          'browser',
        ];
        final int ai = order.indexOf(a);
        final int bi = order.indexOf(b);
        if (ai >= 0 && bi >= 0) return ai.compareTo(bi);
        if (ai >= 0) return -1;
        if (bi >= 0) return 1;
        return a.compareTo(b);
      });
    Widget chip({
      required String key,
      required String label,
      required int count,
      required bool selected,
    }) {
      return Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(
          key: ValueKey<String>('platform-filter-$key'),
          label: Text('$label $count'),
          selected: selected,
          onSelected: (_) => _selectPlatform(key == 'all' ? '' : key),
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          labelStyle: TextStyle(
            fontSize: AppTextSize.sm,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? p.primary : p.muted,
          ),
          selectedColor: p.primarySoft,
          backgroundColor: p.surface2,
          side: BorderSide(color: selected ? p.primary : p.line),
        ),
      );
    }

    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: <Widget>[
          chip(
            key: 'all',
            label: platformFilterAll,
            count: _entries.length,
            selected: _platformFilter.isEmpty,
          ),
          for (final String key in keys)
            chip(
              key: key,
              label: _platformLabelOf(key),
              count: counts[key] ?? 0,
              selected: _platformFilter == key,
            ),
        ],
      ),
    );
  }

  String _formatTime(DateTime? time) {
    if (time == null) return '时间未知';
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.year}-${two(time.month)}-${two(time.day)} '
        '${two(time.hour)}:${two(time.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool wide = constraints.maxWidth >= kCmpWideBreakpoint;
            final bool narrow = constraints.maxWidth < kCmpRailBreakpoint;
            final FavEntry? selected = _selectedEntry;
            if (wide) {
              return _buildWideWorkspace(context, constraints, selected);
            }
            return CmpPageBody(
              padding: EdgeInsets.fromLTRB(
                narrow ? AppSpacing.s4 : AppSpacing.s6,
                narrow ? AppSpacing.s3 : AppSpacing.s5,
                narrow ? AppSpacing.s4 : AppSpacing.s6,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  CmpPageHeader(
                    title: navInbox,
                    subtitle: _countText,
                    actions: <Widget>[
                      if (!_loading && _loadError == null)
                        _buildSyncBanner(context),
                    ],
                  ),
                  if (narrow) ...<Widget>[
                    _buildSearchBar(context),
                    const SizedBox(height: AppSpacing.s2),
                    _buildPlatformFilter(context),
                    const SizedBox(height: AppSpacing.s2),
                    Row(
                      children: <Widget>[
                        _buildViewToggle(context),
                        const Spacer(),
                        if (widget.linkAddRepository != null)
                          _buildAddButton(context, compact: true),
                      ],
                    ),
                  ] else ...<Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 360),
                            child: _buildSearchBar(context),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s2),
                        _buildViewToggle(context),
                        if (widget.linkAddRepository != null) ...<Widget>[
                          const SizedBox(width: AppSpacing.s2),
                          _buildAddButton(context, compact: false),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s2),
                    _buildPlatformFilter(context),
                  ],
                  if (_searchNotices.isNotEmpty) ...<Widget>[
                    const SizedBox(height: AppSpacing.s2),
                    _buildSearchNotice(context),
                  ],
                  const SizedBox(height: AppSpacing.s3),
                  Expanded(child: _buildListArea(context)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// 宽屏阅读工作区：左侧收藏列表（窄栏） + 右侧阅读区（主舞台）。
  Widget _buildWideWorkspace(
    BuildContext context,
    BoxConstraints constraints,
    FavEntry? selected,
  ) {
    final CmpPalette p = cmpPaletteOf(context);
    final double listWidth =
        (constraints.maxWidth * 0.32).clamp(320.0, 400.0).toDouble();
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.s5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: listWidth,
            child: Container(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(AppRadius.xxl),
                border: Border.all(color: p.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                navInbox,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 20,
                                  height: 1.25,
                                  fontWeight: FontWeight.w700,
                                  color: p.text,
                                ),
                              ),
                              if (_countText != null) ...<Widget>[
                                const SizedBox(height: 2),
                                Text(
                                  _countText!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: AppTextSize.sm,
                                    color: p.muted,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (!_loading && _loadError == null) ...<Widget>[
                          const SizedBox(width: AppSpacing.s2),
                          Flexible(child: _buildSyncBanner(context)),
                        ],
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: _buildSearchBar(context),
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: _buildPlatformFilter(context),
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: Row(
                      children: <Widget>[
                        _buildViewToggle(context),
                        const Spacer(),
                        if (widget.linkAddRepository != null)
                          _buildAddButton(context, compact: true),
                      ],
                    ),
                  ),
                  if (_searchNotices.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                      child: _buildSearchNotice(context),
                    ),
                  Divider(height: 1, color: p.line),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                      child: _buildListArea(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.s4),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(AppRadius.xxl),
                border: Border.all(color: p.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: selected == null
                  ? const CmpEmptyState(
                      icon: Icons.menu_book_rounded,
                      title: inboxSelectTitle,
                      description: inboxSelectDesc,
                    )
                  : _detailPage(
                      selected,
                      embedded: true,
                      onClose: _clearSelection,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  FavEntry? get _selectedEntry {
    final String? key = _selectedKey;
    if (key == null) return null;
    for (final FavEntry entry in _entries) {
      if (_entryKey(entry) == key) return entry;
    }
    return null;
  }

  /// 「添加链接」入口（#199）：小红书/小黑盒/贴吧本轮没有自动同步，这是它们唯一的进库路径。
  Widget _buildAddButton(BuildContext context, {required bool compact}) {
    if (compact) {
      return IconButton.filledTonal(
        key: const ValueKey<String>('add-link-button'),
        tooltip: linkAddTitle,
        onPressed: _openAddLink,
        icon: const Icon(Icons.add_link, size: 20),
      );
    }
    return FilledButton.icon(
      key: const ValueKey<String>('add-link-button'),
      onPressed: _openAddLink,
      icon: const Icon(Icons.add_link, size: 18),
      label: const Text(linkAddTitle),
    );
  }

  Widget _buildSearchBar(BuildContext context) {
    return TextField(
      controller: _search,
      decoration: InputDecoration(
        hintText: searchPlaceholder,
        prefixIcon: const Icon(Icons.search, size: 20),
        suffixIcon: _keyword.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close, size: 18),
                tooltip: btnClearInput,
                onPressed: () {
                  _search.clear();
                  // 「清除」要连提示一起清掉：#221 墨渊 seq 3 要求提示
                  // 「能关或自动消失」。只清关键词不清提示时，提示会一直挂着。
                  setState(() {
                    _keyword = '';
                    _searchNotices = <String>[];
                  });
                },
              ),
      ),
      onChanged: (String value) => _searchBy(value),
    );
  }

  /// 检索提示条（#221）：**只在真被截断时出现**，未截断时界面上没有这一行。
  ///
  /// 按墨渊 seq 3 的口径，提示**「能关或自动消失」，不许一直挂着**：
  /// 右侧有一个关闭按钮，点掉后本条搜索不再显示提示；点搜索框的「清除」
  /// 也会一并清掉（见 [_buildSearchBar] 的 onPressed）。
  Widget _buildSearchNotice(BuildContext context) {
    if (_searchNotices.isEmpty) return const SizedBox.shrink();
    final CmpPalette p = cmpPaletteOf(context);
    return Container(
      key: const ValueKey<String>('search-limit-notice'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.s3, AppSpacing.s2, 4, AppSpacing.s2),
      decoration: BoxDecoration(
        color: p.warnSoft,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: p.warn.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Icon(Icons.info_outline, size: 16, color: p.warn),
          const SizedBox(width: AppSpacing.s2),
          // 两个截断事实可能同时成立，**两条都给**。
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final String notice in _searchNotices)
                  Text(
                    notice,
                    style: TextStyle(
                        fontSize: AppTextSize.sm,
                        height: 1.5,
                        color: p.warn),
                  ),
              ],
            ),
          ),
          IconButton(
            key: const ValueKey<String>('search-notice-close'),
            iconSize: 16,
            visualDensity: VisualDensity.compact,
            tooltip: btnDismissHint,
            icon: const Icon(Icons.close),
            color: p.warn,
            onPressed: () => setState(() => _searchNotices = <String>[]),
          ),
        ],
      ),
    );
  }

  Widget _buildViewToggle(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    return SegmentedButton<bool>(
      showSelectedIcon: false,
      style: ButtonStyle(
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        side: WidgetStatePropertyAll<BorderSide>(BorderSide(color: p.line)),
        backgroundColor: WidgetStateProperty.resolveWith(
            (Set<WidgetState> states) =>
                states.contains(WidgetState.selected) ? p.primarySoft : p.surface),
        foregroundColor: WidgetStateProperty.resolveWith(
            (Set<WidgetState> states) =>
                states.contains(WidgetState.selected) ? p.primary : p.muted),
        textStyle: const WidgetStatePropertyAll<TextStyle>(
            TextStyle(fontSize: AppTextSize.sm, fontWeight: FontWeight.w600)),
      ),
      segments: const <ButtonSegment<bool>>[
        ButtonSegment<bool>(
          value: true,
          label: Text(btnViewCard),
          icon: Icon(Icons.grid_view_rounded, size: 16),
        ),
        ButtonSegment<bool>(
          value: false,
          label: Text(btnViewTable),
          icon: Icon(Icons.view_list_rounded, size: 16),
        ),
      ],
      selected: <bool>{_cardView},
      onSelectionChanged: (Set<bool> selection) => _switchView(selection.first),
    );
  }

  /// 同步状态胶囊：未同步 / 同步中 / 失败 / 上次同步时间，点击触发同步（key 保持 `sync-banner`）。
  Widget _buildSyncBanner(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    final bool failed = _syncFailed && !_syncing;
    final CmpTone tone = _syncing
        ? CmpTone.info
        : failed
            ? CmpTone.danger
            : (_lastSyncAt == null ? CmpTone.neutral : CmpTone.success);
    final ({Color fg, Color bg}) c = cmpToneColors(p, tone);
    final String text = _syncing
        ? '正在同步…'
        : failed
            ? '上次同步失败，点击重试'
            : _lastSyncAt == null
                ? '还没有同步过，点击开始同步'
                : emptySyncLast.replaceAll(
                    '{lastSyncAt}', _formatTime(_lastSyncAt));
    return Material(
      key: const ValueKey<String>('sync-banner'),
      color: c.bg,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        onTap: _syncing ? null : _sync,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: c.fg.withValues(alpha: 0.16)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                _syncing
                    ? Icons.sync
                    : failed
                        ? Icons.error_outline
                        : _lastSyncAt == null
                            ? Icons.cloud_outlined
                            : Icons.cloud_done_outlined,
                size: 15,
                color: c.fg,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: c.fg,
                    fontSize: AppTextSize.xs,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildListArea(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadError != null) {
      return CmpEmptyState(
        icon: Icons.cloud_off_rounded,
        title: failLoadRetry,
        primary: FilledButton(onPressed: _reload, child: const Text(btnRetry)),
      );
    }
    if (_entries.isEmpty) {
      return CmpEmptyState(
        icon: Icons.inbox_rounded,
        title: emptyInboxV2Title,
        description: emptyFoldersDesc,
        primary: FilledButton(onPressed: _sync, child: const Text(btnSyncNow)),
      );
    }
    final List<FavEntry> entries = _visibleEntries;
    if (entries.isEmpty) {
      return const CmpEmptyState(
        icon: Icons.search_off_rounded,
        title: emptySearchTitle,
      );
    }
    return _cardView ? _buildCardList(entries) : _buildTableList(entries);
  }

  Widget _buildCardList(List<FavEntry> entries) {
    return ListView.builder(
      key: const ValueKey<String>('entry-card-list'),
      controller: _cardScroll,
      padding: const EdgeInsets.only(bottom: AppSpacing.s6),
      itemCount: entries.length,
      itemBuilder: (BuildContext context, int index) =>
          _buildEntryCard(context, entries[index]),
    );
  }

  Widget _buildEntryCard(BuildContext context, FavEntry entry) {
    final CmpPalette p = cmpPaletteOf(context);
    final bool selected = _entryKey(entry) == _selectedKey;
    final BorderRadius radius = BorderRadius.circular(AppRadius.xxl);
    return Opacity(
      opacity: entry.available ? 1 : 0.72,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.s2),
        child: Material(
          key: ValueKey<String>('entry-card-${entry.id}'),
          color: selected
              ? Color.alphaBlend(p.primarySoft.withValues(alpha: 0.65), p.surface)
              : p.surface,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            borderRadius: radius,
            onTap: () => _openEntry(entry),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(
                  color: selected ? p.primary : p.line,
                  width: selected ? 1.5 : 1,
                ),
              ),
              padding: const EdgeInsets.all(10),
              child: Row(
                children: <Widget>[
                  _buildThumbnail(context, entry.coverUrl),
                  const SizedBox(width: AppSpacing.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                entry.title.isEmpty
                                    ? itemPlaceholderTitle
                                    : entry.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: AppTextSize.body,
                                  height: 1.4,
                                  fontWeight: FontWeight.w600,
                                  color: p.text,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${entry.platform} · '
                          '${itemRowFolder.replaceAll('{sourceFolderName}', entry.sourceFolderName.isEmpty ? '未分类' : entry.sourceFolderName)}'
                          '${_formatTime(entry.collectedAt)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: AppTextSize.sm,
                            color: p.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (selected)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Icon(Icons.check_circle,
                          size: 18, color: p.primary),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildThumbnail(BuildContext context, String? coverUrl) {
    final CmpPalette p = cmpPaletteOf(context);
    final Widget placeholder = Container(
      width: 96,
      height: 64,
      decoration: BoxDecoration(
        color: p.surface2,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Icon(Icons.image, size: 22, color: p.muted),
    );
    if (coverUrl == null || coverUrl.isEmpty) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.xl),
      child: Image.network(
        coverUrl,
        width: 96,
        height: 64,
        fit: BoxFit.cover,
        errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
            placeholder,
      ),
    );
  }

  Widget _buildTableList(List<FavEntry> entries) {
    final CmpPalette p = cmpPaletteOf(context);
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppRadius.xxl),
        border: Border.all(color: p.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListView.builder(
        key: const ValueKey<String>('entry-table-list'),
        controller: _tableScroll,
        itemCount: entries.length + 1,
        itemBuilder: (BuildContext context, int index) {
          if (index == 0) {
            return Container(
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),
              decoration: BoxDecoration(
                color: p.surface2,
                border: Border(bottom: BorderSide(color: p.line)),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                      flex: 4,
                      child: Text(guideColumnTitle,
                          style: TextStyle(
                              fontSize: AppTextSize.sm,
                              fontWeight: FontWeight.w600,
                              color: p.muted))),
                  Expanded(
                      flex: 1,
                      child: Text(guideFieldPlatform,
                          style: TextStyle(
                              fontSize: AppTextSize.sm,
                              fontWeight: FontWeight.w600,
                              color: p.muted))),
                  Expanded(
                      flex: 2,
                      child: Text(detailFieldFolder,
                          style: TextStyle(
                              fontSize: AppTextSize.sm,
                              fontWeight: FontWeight.w600,
                              color: p.muted))),
                  Expanded(
                      flex: 2,
                      child: Text(guideFieldTime,
                          style: TextStyle(
                              fontSize: AppTextSize.sm,
                              fontWeight: FontWeight.w600,
                              color: p.muted))),
                ],
              ),
            );
          }
          final FavEntry entry = entries[index - 1];
          final bool selected = _entryKey(entry) == _selectedKey;
          return Material(
            key: ValueKey<String>('entry-row-${entry.id}'),
            color: selected ? p.primarySoft.withValues(alpha: 0.65) : p.surface,
            child: InkWell(
              onTap: () => _openEntry(entry),
              child: Container(
                height: 64,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),
                decoration: BoxDecoration(
                  border: Border(
                    left: selected
                        ? BorderSide(color: p.primary, width: 3)
                        : BorderSide.none,
                    bottom: index == entries.length
                        ? BorderSide.none
                        : BorderSide(color: p.line),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      flex: 4,
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              entry.title.isEmpty
                                  ? itemPlaceholderTitle
                                  : entry.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: AppTextSize.body,
                                fontWeight: FontWeight.w500,
                                color: p.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 1,
                      child: Text(
                        entry.platform,
                        style: TextStyle(
                            fontSize: AppTextSize.bodySm, color: p.muted),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        entry.sourceFolderName.isEmpty
                            ? '未分类'
                            : entry.sourceFolderName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: AppTextSize.bodySm, color: p.muted),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        _formatTime(entry.collectedAt),
                        style: TextStyle(
                            fontSize: AppTextSize.bodySm, color: p.muted),
                      ),
                    ),
                    if (selected)
                      Icon(Icons.check_circle, size: 16, color: p.primary),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ── 登录 ──────────────────────────────────────────────────────────

/// 业务口径 #138 §6 的四档失败文案（平台固定为 B 站）。
const String loginMessageNotLoggedIn = '还没登录B站，先完成登录再来同步吧。';
const String loginMessageExpired = 'B站的登录状态已过期，请重新登录一次。';
const String loginMessageRiskControl = 'B站暂时限制了访问，请过 30 分钟再试，别连着重试。';
const String loginMessageNetwork = '网络连接失败，请检查网络后再试。';
const String loginMessageFormat =
    'Cookie 格式不对：请粘贴完整的一行 Cookie（key=value; key=value）。';
const String loginMessageMissingSessdata =
    'Cookie 格式不对：缺少必需的 SESSDATA，请重新复制完整 Cookie。';

/// #138 §6 的四档文案（按平台取值；B 站的取值与上面的常量逐字相同）。
String loginMessageNotLoggedInFor(String platform) =>
    failNotLoggedInSync.replaceAll('{platform}', platform);

String loginMessageExpiredFor(String platform) =>
    failAuthExpiredPcAndroid.replaceAll('{platform}', platform);

String loginMessageRiskControlFor(String platform) =>
    failRateLimited30minLong.replaceAll('{platform}', platform);

String loginMessageNetworkFor(String platform) => '网络连接失败，请检查网络后再试。';

/// 缺少必需 Cookie 字段时的提示（字段名按平台取）。
String loginMessageMissingKeyFor(String key) =>
    'Cookie 格式不对：缺少必需的 $key，请重新复制完整 Cookie。';

/// 登录页可选的平台：每个平台自己的必需 Cookie 字段（#138 §4.3 / §4.4）。
class LoginPlatform {
  const LoginPlatform({
    required this.platform,
    required this.label,
    required this.requiredCookieKeys,
    required this.hint,
  });

  final String platform;
  final String label;
  final List<String> requiredCookieKeys;

  /// 登录方式提示。
  final String hint;
}

/// 本轮已接采集适配器的两个平台。
const List<LoginPlatform> loginPlatforms = <LoginPlatform>[
  LoginPlatform(
    platform: platformBilibili,
    label: platformBilibiliLabel,
    requiredCookieKeys: <String>['SESSDATA'],
    hint: loginWebHintText,
  ),
  LoginPlatform(
    platform: platformZhihu,
    label: platformZhihuLabel,
    requiredCookieKeys: <String>['z_c0'],
    hint: loginWebHintText,
  ),
  LoginPlatform(
    platform: platformXiaoheihe,
    label: platformXiaoheiheLabel,
    requiredCookieKeys: <String>['heybox_id'],
    hint: loginWebHintText,
  ),
];

/// 登录页主按钮：打开应用内登录页。
const String loginOpenWebView = '打开登录页面';

/// 打开登录页期间的提示。
const String loginWebOpeningText = '正在打开登录页面…';

/// 登录页底部说明（凭证只留在本机）。
const String loginPrivacyNote = '登录在应用内页面完成，凭证只保存在本机。';

/// 通过应用内页面完成登录并返回 Cookie 头的函数；测试可注入假实现。
typedef LoginWebLoginOpener = Future<String?> Function(
  BuildContext context,
  LoginPlatform platform,
);

/// 启动页：冷启动读凭证、探活期间显示，避免长时间空白。
class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CircularProgressIndicator(),
            SizedBox(height: AppSpacing.s4),
            Text(navInbox),
          ],
        ),
      ),
    );
  }
}

/// 登录页：选平台 → 应用内登录页完成登录 → 校验凭证 → 进外壳。
class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    required this.storage,
    required this.client,
    this.onLoggedIn,
    this.initialError,
    this.hadSavedCredential = false,
    this.transport,
    this.webLoginOpener,
  });

  final AccountStorage storage;
  final ApiClient client;
  final VoidCallback? onLoggedIn;

  /// 启动分流带上来的失败提示（已过期 / 被风控 / 网络失败）。
  final String? initialError;

  /// 启动时是否存在保存过的凭证：为 true 时「未登录」响应按「已过期」提示。
  final bool hadSavedCredential;

  /// 知乎登录态校验用的取数实现；测试可注入假实现。
  final HttpTransport? transport;

  /// 应用内登录页入口；默认打开内嵌 WebView，测试可注入假实现。
  final LoginWebLoginOpener? webLoginOpener;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool _checking = false;
  bool _opening = false;
  bool _hadSuccess = false;
  String? _error;
  LoginPlatform _platform = loginPlatforms.first;

  @override
  void initState() {
    super.initState();
    _error = widget.initialError;
  }

  /// 登录态校验：B站走已有客户端，知乎与小黑盒走各自适配器。
  Future<LoginStatus> _probe(String cookie) async {
    if (_platform.platform == platformBilibili) {
      final ProbeResult result = await widget.client.probe();
      switch (result.kind) {
        case ProbeKind.valid:
          return LoginStatus.valid;
        case ProbeKind.notLoggedIn:
          return LoginStatus.notLoggedIn;
        case ProbeKind.riskControl:
          return LoginStatus.riskControl;
        case ProbeKind.networkError:
          return LoginStatus.networkError;
      }
    }
    final HttpTransport transport =
        widget.transport ?? const RealHttpTransport();
    if (_platform.platform == platformXiaoheihe) {
      return XiaoheiheAdapter(transport: transport, cookie: cookie)
          .checkLogin();
    }
    final ZhihuAdapter adapter = ZhihuAdapter(
      transport: transport,
      cookie: cookie,
    );
    return adapter.checkLogin();
  }

  /// 凭证写进应用自己的凭证存储（按平台分区）。
  Future<void> _saveCredential(String cookie) async {
    if (_platform.platform == platformBilibili) {
      await widget.storage
          .save(SavedAccount(cookie: cookie, displayName: '已登录'));
      return;
    }
    await widget.storage.saveCookie(_platform.platform, cookie);
    await widget.storage.saveDisplayName(_platform.platform, '已登录');
  }

  Future<void> _startWebLogin() async {
    if (_checking || _opening) return;
    final LoginPlatform target = _platform;
    setState(() {
      _opening = true;
      _error = null;
    });
    String? cookie;
    try {
      cookie = widget.webLoginOpener != null
          ? await widget.webLoginOpener!(context, target)
          : await openLoginWebView(
              context,
              platform: target.platform,
              label: target.label,
            );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _opening = false;
        _error = loginWebFailedText;
      });
      return;
    }
    if (!mounted) return;
    setState(() => _opening = false);
    final String raw = cookie?.trim() ?? '';
    if (raw.isEmpty) return;
    await _submit(raw);
  }

  Future<void> _submit(String raw) async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _error = null;
    });
    // B 站客户端后续拉收藏夹要带着这个 Cookie。
    if (_platform.platform == platformBilibili) {
      widget.client.setCookie(raw);
    }
    final LoginStatus status = await _probe(raw);
    if (!mounted) return;
    if (status == LoginStatus.valid) {
      _hadSuccess = true;
      await _saveCredential(raw);
      await clearLoginWebViewCookies();
      if (!mounted) return;
      setState(() => _checking = false);
      widget.onLoggedIn?.call();
      return;
    }
    setState(() {
      _checking = false;
      _error = _failureMessage(status);
    });
  }

  String _failureMessage(LoginStatus status) {
    final String label = _platform.label;
    switch (status) {
      case LoginStatus.notLoggedIn:
        return (_hadSuccess || widget.hadSavedCredential)
            ? loginMessageExpiredFor(label)
            : loginMessageNotLoggedInFor(label);
      case LoginStatus.riskControl:
        return loginMessageRiskControlFor(label);
      case LoginStatus.networkError:
        return loginMessageNetworkFor(label);
      case LoginStatus.valid:
        return '';
    }
  }

  Widget _buildPlatformPicker() {
    return Wrap(
      spacing: AppSpacing.s2,
      runSpacing: AppSpacing.s2,
      children: loginPlatforms.map((LoginPlatform option) {
        return ChoiceChip(
          label: Text(option.label),
          selected: option.platform == _platform.platform,
          onSelected: (_checking || _opening)
              ? null
              : (bool selected) {
                  if (!selected) return;
                  setState(() {
                    _platform = option;
                    _error = null;
                  });
                },
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    final bool busy = _checking || _opening;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.s5),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: CmpLogoMark(size: 44),
                  ),
                  const SizedBox(height: AppSpacing.s3),
                  Text(
                    appName,
                    style: TextStyle(
                      fontSize: AppTextSize.title,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      color: p.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    loginLoginPlatform
                        .replaceAll('{label}', _platform.label),
                    style: TextStyle(
                      fontSize: AppTextSize.bodySm,
                      color: p.muted,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s5),
                  CmpSurface(
                    padding: const EdgeInsets.all(AppSpacing.s4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _buildPlatformPicker(),
                        const SizedBox(height: AppSpacing.s3),
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.s3),
                          decoration: BoxDecoration(
                            color: p.surface2,
                            borderRadius: BorderRadius.circular(AppRadius.xl),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Icon(Icons.lightbulb_outline_rounded,
                                  size: 16, color: p.muted),
                              const SizedBox(width: AppSpacing.s2),
                              Expanded(
                                child: Text(
                                  _platform.hint,
                                  style: TextStyle(
                                    fontSize: AppTextSize.sm,
                                    height: 1.5,
                                    color: p.muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_error != null) ...<Widget>[
                          const SizedBox(height: AppSpacing.s3),
                          CmpBanner(
                            message: _error!,
                            tone: CmpTone.danger,
                            icon: Icons.error_outline,
                          ),
                        ],
                        const SizedBox(height: AppSpacing.s4),
                        SizedBox(
                          height: 48,
                          child: FilledButton(
                            key: const ValueKey<String>('login-web-button'),
                            onPressed: busy ? null : _startWebLogin,
                            child: busy
                                ? Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.s2),
                                      Text(
                                        _checking
                                            ? statusValidating
                                            : loginWebOpeningText,
                                      ),
                                    ],
                                  )
                                : const Text(loginOpenWebView),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s3),
                        Text(
                          loginPrivacyNote,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: AppTextSize.xs,
                            color: p.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── 设置组 ────────────────────────────────────────────────────────
const String settingsGroupGeneral = '通用';
const String settingsGroupContent = '内容与同步';
const String settingsGroupData = '数据与存储';
const String settingsGroupOther = '其他';
const String themeModeSystemLabel = '跟随系统';
const String themeModeLightLabel = '浅色';
const String themeModeDarkLabel = '深色';
const String aboutVersionLine = '版本 2.0.10（工程批）';
const String guideBody = '1. 到「同步单元」新建单元，选择平台与收藏夹。\n'
    '2. 回到「收藏箱」，点同步状态或下拉等待同步完成。\n'
    '3. 点击任意条目查看详情；标题不准可点「重命名」。\n'
    '4. 其他平台用「添加链接」手动收进收藏箱。';
const String faqBody = '问：为什么有些平台不能自动同步？\n'
    '答：本轮只接入了 B 站与知乎的登录态；其余平台用「添加链接」手动收藏。\n\n'
    '问：删除的收藏还能找回吗？\n'
    '答：会先进入回收站，保留 30 天，可在「设置 → 回收站」恢复。\n\n'
    '问：退出登录会删掉本地收藏吗？\n'
    '答：不会，只清除本机登录凭证。';
const String updateLatestToast = '当前已是最新版本（V2.0.10）';

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.storage,
    required this.client,
    required this.trashRepository,
    required this.storageSettings,
    required this.notificationSettings,
    required this.permissionGateway,
    this.tagRepository,
    this.dataPrivacyController,
    this.onLoggedOut,
    this.themeMode,
    this.onThemeModeChange,
    this.onOpenSyncUnits,
  });

  final AccountStorage storage;
  final ApiClient client;
  final TrashRepository trashRepository;
  final StorageSettingsRepository storageSettings;
  final NotificationSettingsRepository notificationSettings;
  final NotificationPermissionGateway permissionGateway;
  final TagRepository? tagRepository;
  final DataPrivacyController? dataPrivacyController;
  final VoidCallback? onLoggedOut;

  /// 当前主题档；为空按跟随系统展示。
  final ThemeMode? themeMode;
  final ValueChanged<ThemeMode>? onThemeModeChange;

  /// 点击「同步单元管理」：外壳内切到同步单元 tab；为空则整页进入。
  final VoidCallback? onOpenSyncUnits;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TagRepository _tagRepository =
      widget.tagRepository ?? InMemoryTagRepository();
  late final DataPrivacyController _dataPrivacyController =
      widget.dataPrivacyController ?? InMemoryDataPrivacyController();

  void _push(Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  Future<void> _logout() async {
    final CmpPalette p = cmpPaletteOf(context);
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text(dialogLogoutTitle),
        content: Text(dialogLogoutBody('B站')),
        actions: <Widget>[
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(dialogLogoutCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: p.danger),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(btnLogoutConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    // 只清登录凭证；本地收藏、标签与设置不动。
    await widget.storage.clearAll();
    await clearLoginWebViewCookies();
    widget.onLoggedOut?.call();
  }

  Widget _buildThemeRow(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    final ThemeMode current = widget.themeMode ?? ThemeMode.system;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4, vertical: 12),
      child: Row(
        children: <Widget>[
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: p.surface2,
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: Icon(Icons.palette_outlined, size: 18, color: p.muted),
          ),
          const SizedBox(width: AppSpacing.s3),
          Text(
            setTheme,
            style: TextStyle(
              fontSize: AppTextSize.body,
              fontWeight: FontWeight.w500,
              color: p.text,
            ),
          ),
          const Spacer(),
          SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            style: ButtonStyle(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              side: WidgetStatePropertyAll<BorderSide>(BorderSide(color: p.line)),
              backgroundColor: WidgetStateProperty.resolveWith(
                  (Set<WidgetState> states) => states
                          .contains(WidgetState.selected)
                      ? p.primarySoft
                      : p.surface),
              foregroundColor: WidgetStateProperty.resolveWith(
                  (Set<WidgetState> states) => states
                          .contains(WidgetState.selected)
                      ? p.primary
                      : p.muted),
              textStyle: const WidgetStatePropertyAll<TextStyle>(
                  TextStyle(fontSize: AppTextSize.xs, fontWeight: FontWeight.w600)),
            ),
            segments: const <ButtonSegment<ThemeMode>>[
              ButtonSegment<ThemeMode>(
                  value: ThemeMode.system, label: Text(themeModeSystemLabel)),
              ButtonSegment<ThemeMode>(
                  value: ThemeMode.light, label: Text(themeModeLightLabel)),
              ButtonSegment<ThemeMode>(
                  value: ThemeMode.dark, label: Text(themeModeDarkLabel)),
            ],
            selected: <ThemeMode>{current},
            onSelectionChanged: widget.onThemeModeChange == null
                ? null
                : (Set<ThemeMode> selection) =>
                    widget.onThemeModeChange!(selection.first),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CmpPageBody(
          child: ListView(
            padding: const EdgeInsets.only(bottom: AppSpacing.s6),
            children: <Widget>[
              const CmpPageHeader(title: navSettings),
              CmpSectionCard(
                title: settingsGroupGeneral,
                children: <Widget>[
                  _buildThemeRow(context),
                  CmpSettingRow(
                    icon: Icons.notifications_none_rounded,
                    title: navNotifications,
                    onTap: () => _push(NotificationSettingsPage(
                      settings: widget.notificationSettings,
                      permission: widget.permissionGateway,
                    )),
                  ),
                ],
              ),
              CmpSectionCard(
                title: settingsGroupContent,
                children: <Widget>[
                  CmpSettingRow(
                    icon: Icons.account_circle_outlined,
                    title: settingsAddPlatformLogin,
                    tone: CmpTone.success,
                    onTap: () => _push(LoginPage(
                      storage: widget.storage,
                      client: widget.client,
                      onLoggedIn: () => Navigator.of(context).pop(),
                    )),
                  ),
                  CmpSettingRow(
                    icon: Icons.sync_rounded,
                    title: navSyncUnitsManage,
                    tone: CmpTone.info,
                    onTap: () {
                      if (widget.onOpenSyncUnits != null) {
                        widget.onOpenSyncUnits!();
                      } else {
                        _push(SyncUnitsPage(client: widget.client));
                      }
                    },
                  ),
                  CmpSettingRow(
                    icon: Icons.sell_outlined,
                    title: navTagsManage,
                    tone: CmpTone.warn,
                    onTap: () => _push(TagManagementPage(
                      repository: _tagRepository,
                    )),
                  ),
                  CmpSettingRow(
                    icon: Icons.delete_outline_rounded,
                    title: recycleTitle,
                    tone: CmpTone.neutral,
                    onTap: () => _push(
                      RecycleBinPage(repository: widget.trashRepository),
                    ),
                  ),
                ],
              ),
              CmpSectionCard(
                title: settingsGroupData,
                children: <Widget>[
                  StorageCard(repository: widget.storageSettings),
                  CmpSettingRow(
                    icon: Icons.shield_outlined,
                    title: navDataPrivacy,
                    tone: CmpTone.success,
                    onTap: () => _push(
                      DataPrivacyPage(controller: _dataPrivacyController),
                    ),
                  ),
                ],
              ),
              CmpSectionCard(
                title: settingsGroupOther,
                children: <Widget>[
                  CmpSettingRow(
                    icon: Icons.network_check_rounded,
                    title: navNetworkDiag,
                    tone: CmpTone.info,
                    onTap: () => _push(const NetworkDiagnosticPage()),
                  ),
                  CmpSettingRow(
                    icon: Icons.info_outline_rounded,
                    title: navAbout,
                    tone: CmpTone.neutral,
                    onTap: () => _push(const AboutPage()),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s4),
              CmpSurface(
                child: CmpSettingRow(
                  icon: Icons.logout_rounded,
                  title: btnLogout,
                  danger: true,
                  onTap: _logout,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── 网络与诊断 ────────────────────────────────────────────────────
class NetworkDiagnosticPage extends StatelessWidget {
  const NetworkDiagnosticPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(navNetworkDiag)),
      body: CmpPageBody(
        child: ListView(
          children: const <Widget>[
            CmpEmptyState(
              icon: Icons.network_check_rounded,
              title: navNetworkDiag,
              description: diagPanelPlaceholder,
            ),
          ],
        ),
      ),
    );
  }
}

// ── 更多 ──────────────────────────────────────────────────────────
class _InfoPage extends StatelessWidget {
  const _InfoPage({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: CmpPageBody(
        child: ListView(
          children: <Widget>[
            CmpSurface(
              padding: const EdgeInsets.all(AppSpacing.s5),
              child: Text(
                body,
                style: TextStyle(
                  fontSize: AppTextSize.body,
                  height: 1.8,
                  color: p.text,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CmpPageBody(
          child: ListView(
            children: <Widget>[
              const CmpPageHeader(title: navMore),
              CmpSectionCard(
                title: navGuide,
                children: <Widget>[
                  CmpSettingRow(
                    icon: Icons.menu_book_outlined,
                    title: navGuide,
                    tone: CmpTone.primary,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            const _InfoPage(title: navGuide, body: guideBody),
                      ),
                    ),
                  ),
                  CmpSettingRow(
                    icon: Icons.help_outline_rounded,
                    title: navFaq,
                    tone: CmpTone.info,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            const _InfoPage(title: navFaq, body: faqBody),
                      ),
                    ),
                  ),
                  CmpSettingRow(
                    icon: Icons.system_update_alt_rounded,
                    title: btnCheckUpdate,
                    tone: CmpTone.success,
                    showChevron: false,
                    onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text(updateLatestToast)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    return Scaffold(
      appBar: AppBar(title: const Text(navAbout)),
      body: CmpPageBody(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const CmpLogoMark(size: 56),
              const SizedBox(height: AppSpacing.s3),
              Text(
                appName,
                style: TextStyle(
                  fontSize: AppTextSize.title,
                  fontWeight: FontWeight.w700,
                  color: p.text,
                ),
              ),
              const SizedBox(height: 4),
              const Text(aboutVersionLine,
                  style: TextStyle(fontSize: AppTextSize.bodySm)),
            ],
          ),
        ),
      ),
    );
  }
}

