import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'adapters.dart';
import 'api.dart';
import 'data_privacy.dart';
import 'http_transport.dart';
import 'item_detail.dart';
import 'link_add.dart';
import 'models.dart';
import 'notifications.dart';
import 'search.dart';
import 'settings_storage.dart';
import 'storage.dart';
import 'sync_units.dart';
import 'tag_management.dart';
import 'trash.dart';
import 'ui/theme/tokens.dart';
// 带前缀导入：本文件只要 `unit_content.dart` 里 `unit.my_folders` 那一条登记值，
// 不重复声明（同一个键只留一条声明路径）。用前缀是因为两边都有 `btnRetry`，
// 无前缀导入会让本文件里的 `btnRetry` 变成歧义引用。
import 'unit_content.dart' as unit_content;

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
const String failAuthExpiredPcAndroid =
    '{platform}的登录状态已过期：电脑端请重新粘贴一次 Cookie，安卓端请重新登录一次。';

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
  });

  final AccountStorage storage;
  final ApiClient client;

  /// 收藏箱数据加载器；测试可注入，默认真实拉取。
  final Future<List<FavEntry>> Function()? loadEntries;

  /// 数据层检索（#221）；为空则退回对已加载列表做内存过滤。
  final Future<SearchOutcome> Function(String keyword)? searchEntries;

  /// 按行主键改条目标题（#232）；为空则详情页不显示改标题入口。
  final Future<int> Function(String rowId, String newTitle)? renameItemTitle;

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

  @override
  void initState() {
    super.initState();
    _pages = <Widget>[
      CollectHomePage(
        client: widget.client,
        loadEntries: widget.loadEntries,
        linkAddRepository: widget.linkAddRepository,
        searchEntries: widget.searchEntries,
        renameItemTitle: widget.renameItemTitle,
      ),
      SyncUnitsPage(client: widget.client, repository: widget.syncRepository),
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
      ),
      const MorePage(),
    ];
  }

  void _selectTab(int index) => setState(() => _tab = index);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool wide = constraints.maxWidth >= 600;
        return Scaffold(
          body: Row(
            children: <Widget>[
              if (wide)
                FocusableActionDetector(
                  onShowFocusHighlight: (bool show) =>
                      setState(() => _railFocused = show),
                  child: _FocusRing(
                    focused: _railFocused,
                    ringKey: const ValueKey<String>('rail-focus-ring'),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    child: NavigationRail(
                      extended: true,
                      minExtendedWidth: 240,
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
              : FocusableActionDetector(
                  onShowFocusHighlight: (bool show) =>
                      setState(() => _barFocused = show),
                  child: _FocusRing(
                    focused: _barFocused,
                    ringKey: const ValueKey<String>('bar-focus-ring'),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    child: NavigationBar(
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
        );
      },
    );
  }
}

/// 收藏箱主屏：搜索栏 + 卡片/表格切换 + 同步横幅 + 条目列表。
class CollectHomePage extends StatefulWidget {
  const CollectHomePage({
    super.key,
    required this.client,
    this.loadEntries,
    this.linkAddRepository,
    this.searchEntries,
    this.renameItemTitle,
  });

  final ApiClient client;

  /// 测试可注入的数据加载器；默认走 [ApiClient.favoriteEntries]。
  final Future<List<FavEntry>> Function()? loadEntries;

  /// 手动添加链接的存储（#199）；为空则不显示「添加链接」入口。
  final LinkAddRepository? linkAddRepository;

  /// 数据层检索（#221）；为空则退回对已加载列表做内存过滤。
  final Future<SearchOutcome> Function(String keyword)? searchEntries;

  /// 按行主键改条目标题（#232）。返回受影响行数；为空则不显示改标题入口。
  ///
  /// 传进来的必须是 `ItemRepository.updateItemTitle` 这类**返回真实行数**的
  /// 实现——调用方据 `affected == 1` 判成败，命中 0 行**不算成功**。
  final Future<int> Function(String rowId, String newTitle)? renameItemTitle;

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
  bool _loading = true;
  Object? _loadError;
  String _keyword = '';
  bool _cardView = true;
  String? _selectedId;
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
        _loading = false;
        _syncFailed = false;
        _lastSyncAt = DateTime.now();
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error;
        _syncFailed = true;
      });
    }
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
        builder: (BuildContext context) => EntryDetailPage(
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
          ),
          // 改标题的落点（#232）：**返回是否真的写成功**，由详情页判成败。
          // 收藏箱这边只要刷新列表——重新从库里读（`_reload`），
          // **不从内存对象改**，所以标记的去留天然以库为准。
          onRenameTitle: (String newTitle) async {
            final Future<int> Function(String, String)? save =
                widget.renameItemTitle;
            if (save == null) return false;
            final int affected = await save(entry.rowId, newTitle);
            if (affected != 1) return false;
            if (mounted) await _reload();
            return true;
          },
        ),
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

  List<FavEntry> get _visibleEntries =>
      _entries.where((FavEntry entry) => entry.matches(_keyword)).toList();

  String _formatTime(DateTime? time) {
    if (time == null) return '时间未知';
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.year}-${two(time.month)}-${two(time.day)} '
        '${two(time.hour)}:${two(time.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(navInbox)),
      body: Column(
        children: <Widget>[
          _buildActionArea(context),
          _buildSearchBar(context),
          _buildSearchNotice(context),
          _buildViewToggle(context),
          _buildSyncBanner(context),
          const SizedBox(height: AppSpacing.s3),
          Expanded(child: _buildListArea(context)),
        ],
      ),
    );
  }

  /// 「添加链接」入口（#199）：小红书/小黑盒/贴吧本轮没有自动同步，这是它们唯一的进库路径。
  Widget _buildActionArea(BuildContext context) {
    if (widget.linkAddRepository == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.s4, AppSpacing.s3, AppSpacing.s4, AppSpacing.s0),
      child: Align(
        alignment: Alignment.centerRight,
        child: FilledButton.icon(
          key: const ValueKey<String>('add-link-button'),
          onPressed: _openAddLink,
          icon: const Icon(Icons.add_link),
          label: const Text(linkAddTitle),
        ),
      ),
    );
  }

  Widget _buildSearchBar(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.s4, AppSpacing.s3, AppSpacing.s4, AppSpacing.s2),
      child: TextField(
        controller: _search,
        decoration: InputDecoration(
          hintText: searchPlaceholder,
          prefixIcon: const Icon(Icons.search),
          filled: true,
          fillColor: scheme.surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          suffixIcon: _keyword.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close),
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
      ),
    );
  }

  /// 检索提示条（#221）：**只在真被截断时出现**，未截断时界面上没有这一行。
  ///
  /// 按墨渊 seq 3 的口径，提示**「能关或自动消失」，不许一直挂着**：
  /// 右侧有一个关闭按钮，点掉后本条搜索不再显示提示；点搜索框的「清除」
  /// 也会一并清掉（见 [_buildSearchBar] 的 onPressed）。
  Widget _buildSearchNotice(BuildContext context) {
    if (_searchNotices.isEmpty) return const SizedBox.shrink();
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey<String>('search-limit-notice'),
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(
          AppSpacing.s4, AppSpacing.s0, AppSpacing.s4, AppSpacing.s2),
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.s2, AppSpacing.s1, AppSpacing.s1, AppSpacing.s1),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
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
                        color: scheme.onSurfaceVariant),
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
            onPressed: () => setState(() => _searchNotices = <String>[]),
          ),
        ],
      ),
    );
  }

  Widget _buildViewToggle(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),
      child: SegmentedButton<bool>(
        segments: const <ButtonSegment<bool>>[
          ButtonSegment<bool>(
            value: true,
            label: Text(btnViewCard),
            icon: Icon(Icons.grid_view),
          ),
          ButtonSegment<bool>(
            value: false,
            label: Text(btnViewTable),
            icon: Icon(Icons.table_rows),
          ),
        ],
        selected: <bool>{_cardView},
        onSelectionChanged: (Set<bool> selection) =>
            _switchView(selection.first),
      ),
    );
  }

  Widget _buildSyncBanner(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool failed = _syncFailed && !_syncing;
    final Color background = _syncing
        ? scheme.primaryContainer
        : failed
            ? scheme.errorContainer
            : scheme.secondaryContainer;
    final Color foreground = _syncing
        ? scheme.onPrimaryContainer
        : failed
            ? scheme.onErrorContainer
            : scheme.onSecondaryContainer;
    final String text = _syncing
        ? '正在同步…'
        : failed
            ? '上次同步失败，点击重试'
            : _lastSyncAt == null
                ? '还没有同步过，点击开始同步'
                : emptySyncLast.replaceAll(
                    '{lastSyncAt}', _formatTime(_lastSyncAt));
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.s4, AppSpacing.s2, AppSpacing.s4, AppSpacing.s0),
      child: Material(
        key: const ValueKey<String>('sync-banner'),
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          onTap: _syncing ? null : _sync,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: <Widget>[
                Icon(
                  _syncing
                      ? Icons.sync
                      : failed
                          ? Icons.error_outline
                          : Icons.cloud_done,
                  size: 18,
                  color: foreground,
                ),
                const SizedBox(width: AppSpacing.s2),
                Expanded(
                  child: Text(
                    text,
                    style: TextStyle(
                        color: foreground, fontSize: AppTextSize.bodySm),
                  ),
                ),
              ],
            ),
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
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Text(failLoadRetry),
            const SizedBox(height: AppSpacing.s3),
            FilledButton(onPressed: _reload, child: const Text(btnRetry)),
          ],
        ),
      );
    }
    if (_entries.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.inbox_outlined, size: 48),
            const SizedBox(height: AppSpacing.s3),
            const Text(emptyInboxV2Title),
            const SizedBox(height: AppSpacing.s2),
            const Text(emptyFoldersDesc),
            const SizedBox(height: AppSpacing.s3),
            FilledButton(onPressed: _sync, child: const Text(btnSyncNow)),
          ],
        ),
      );
    }
    final List<FavEntry> entries = _visibleEntries;
    if (entries.isEmpty) {
      return const Center(child: Text(emptySearchTitle));
    }
    return _cardView ? _buildCardList(entries) : _buildTableList(entries);
  }

  Widget _buildCardList(List<FavEntry> entries) {
    return ListView.builder(
      key: const ValueKey<String>('entry-card-list'),
      controller: _cardScroll,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),
      itemCount: entries.length,
      itemBuilder: (BuildContext context, int index) =>
          _buildEntryCard(context, entries[index]),
    );
  }

  Widget _buildEntryCard(BuildContext context, FavEntry entry) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool selected = entry.id == _selectedId;
    return Opacity(
      opacity: entry.available ? 1 : 0.7,
      child: Container(
        key: ValueKey<String>('entry-card-${entry.id}'),
        margin: const EdgeInsets.only(bottom: AppSpacing.s2),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          onTap: () => setState(() => _selectedId = entry.id),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s3),
            child: Row(
              children: <Widget>[
                _buildThumbnail(context, entry.coverUrl),
                const SizedBox(width: AppSpacing.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        entry.title.isEmpty
                            ? itemPlaceholderTitle
                            : entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      // 标题段可省略，**标记段不参与省略**（#231 §2.2）：
                      // 标题被省略也不能把标记吃掉。
                      if (entry.titleMissing)
                        Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.s1),
                          child: Text(
                            '· $linkAddPendingTitle',
                            style: TextStyle(
                              fontSize: AppTextSize.sm,
                              fontWeight: FontWeight.w500,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      const SizedBox(height: AppSpacing.s1),
                      Text(
                        '${entry.platform} · '
                        '${itemRowFolder.replaceAll('{sourceFolderName}', entry.sourceFolderName.isEmpty ? '未分类' : entry.sourceFolderName)}'
                        '${_formatTime(entry.collectedAt)}',
                        style: TextStyle(
                          fontSize: AppTextSize.sm,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  Icon(Icons.check_circle, size: 20, color: scheme.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildThumbnail(BuildContext context, String? coverUrl) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Widget placeholder = Container(
      width: 64,
      height: 48,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Icon(Icons.image, size: 20, color: scheme.onSurfaceVariant),
    );
    if (coverUrl == null || coverUrl.isEmpty) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Image.network(
        coverUrl,
        width: 64,
        height: 48,
        fit: BoxFit.cover,
        errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
            placeholder,
      ),
    );
  }

  Widget _buildTableList(List<FavEntry> entries) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return ListView.builder(
      key: const ValueKey<String>('entry-table-list'),
      controller: _tableScroll,
      itemCount: entries.length + 1,
      itemBuilder: (BuildContext context, int index) {
        if (index == 0) {
          return Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),
            color: scheme.surfaceContainerHighest,
            child: const Row(
              children: <Widget>[
                Expanded(flex: 4, child: Text(guideColumnTitle)),
                Expanded(flex: 1, child: Text(guideFieldPlatform)),
                Expanded(flex: 2, child: Text(detailFieldFolder)),
                Expanded(flex: 2, child: Text(guideFieldTime)),
              ],
            ),
          );
        }
        final FavEntry entry = entries[index - 1];
        final bool selected = entry.id == _selectedId;
        return InkWell(
          key: ValueKey<String>('entry-row-${entry.id}'),
          onTap: () => setState(() => _selectedId = entry.id),
          child: Container(
            height: 72,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),
            decoration: BoxDecoration(
              color: selected ? scheme.primaryContainer : null,
              border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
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
                        ),
                      ),
                      // 标题段可省略，**标记段不参与省略**（#231 §2.2）。
                      if (entry.titleMissing)
                        Padding(
                          padding: const EdgeInsets.only(left: AppSpacing.s1),
                          child: Text(
                            '· $linkAddPendingTitle',
                            style: TextStyle(
                              fontSize: AppTextSize.sm,
                              fontWeight: FontWeight.w500,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(flex: 1, child: Text(entry.platform)),
                Expanded(
                  flex: 2,
                  child: Text(
                    entry.sourceFolderName.isEmpty
                        ? '未分类'
                        : entry.sourceFolderName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(_formatTime(entry.collectedAt)),
                ),
                if (selected)
                  Icon(Icons.check_circle, size: 18, color: scheme.primary),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ── 收藏夹 ─────────────────────────────────────────────────────────
class FoldersPage extends StatefulWidget {
  const FoldersPage({super.key, required this.client});

  final ApiClient client;

  @override
  State<FoldersPage> createState() => _FoldersPageState();
}

class _FoldersPageState extends State<FoldersPage> {
  late final Future<List<Folder>> _future = widget.client.folders();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(unit_content.unitMyFolders)),
      body: FutureBuilder<List<Folder>>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<List<Folder>> snap) {
          if (snap.hasError) {
            return const Center(child: Text(failLoadPullRetry));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final List<Folder> folders = snap.data!;
          if (folders.isEmpty) {
            return const Center(child: Text(emptyFoldersTitle));
          }
          return ListView.builder(
            itemCount: folders.length,
            itemBuilder: (BuildContext context, int i) => ListTile(
              title: Text(folders[i].title),
              trailing: Text('${folders[i].mediaCount}'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => SyncUnitDetailPage(
                    folderId: folders[i].id, client: widget.client),
              )),
            ),
          );
        },
      ),
    );
  }
}

// ── 同步单元 ──────────────────────────────────────────────────────
// 页面与数据模型见 sync_units.dart。

class SyncUnitDetailPage extends StatelessWidget {
  const SyncUnitDetailPage(
      {super.key, required this.folderId, required this.client});

  final int folderId;
  final ApiClient client;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title:
              Text(unitFolderFallback.replaceAll('{folderId}', '$folderId'))),
      body: FutureBuilder<List<UnitVideo>>(
        future: client.videos(folderId: folderId),
        builder: (BuildContext context, AsyncSnapshot<List<UnitVideo>> snap) {
          if (snap.hasError) return const Center(child: Text(failLoad));
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final List<UnitVideo> videos = snap.data!;
          return ListView.builder(
            itemCount: videos.length,
            itemBuilder: (BuildContext context, int i) => ListTile(
              title: Text(videos[i].title,
                  maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(videos[i].upName),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) =>
                    VideoDetailPage(bvid: videos[i].bvid, client: client),
              )),
            ),
          );
        },
      ),
    );
  }
}

// ── 视频详情 ──────────────────────────────────────────────────────
class VideoDetailPage extends StatelessWidget {
  const VideoDetailPage({super.key, required this.bvid, required this.client});

  final String bvid;
  final ApiClient client;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(bvid)),
      body: const Center(child: Text(detailVideoPlaceholder)),
    );
  }
}

// ── 登录 ──────────────────────────────────────────────────────────

/// 业务口径 #138 §6 的四档失败文案（平台固定为 B 站）。
const String loginMessageNotLoggedIn = '还没登录B站，先完成登录再来同步吧。';
const String loginMessageExpired = 'B站的登录状态已过期：电脑端请重新粘贴一次 Cookie，安卓端请重新登录一次。';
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

  /// 告诉用户去哪复制 Cookie。
  final String hint;
}

/// 本轮已接采集适配器的两个平台。
const List<LoginPlatform> loginPlatforms = <LoginPlatform>[
  LoginPlatform(
    platform: platformBilibili,
    label: platformBilibiliLabel,
    requiredCookieKeys: <String>['SESSDATA'],
    hint: '打开 B 站 App → 我的 → 设置 → 账号资料 → 复制 Cookie',
  ),
  LoginPlatform(
    platform: platformZhihu,
    label: platformZhihuLabel,
    requiredCookieKeys: <String>['z_c0'],
    hint: '浏览器登录知乎 → F12 → 应用 → Cookie → 复制 z_c0',
  ),
];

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

/// 登录页：选平台 → 粘贴 Cookie → 校验 → 进外壳。校验中显示 loading 并防连点。
class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    required this.storage,
    required this.client,
    this.onLoggedIn,
    this.initialError,
    this.hadSavedCredential = false,
    this.transport,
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

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _controller = TextEditingController();
  bool _checking = false;
  bool _hadSuccess = false;
  String? _error;
  LoginPlatform _platform = loginPlatforms.first;

  @override
  void initState() {
    super.initState();
    _error = widget.initialError;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _hasInput => _controller.text.trim().isNotEmpty;

  /// 输入级校验：结构不对或缺必需字段时直接提示，不发请求。
  String? _formatError(String raw) {
    final List<String> parts = raw
        .split(';')
        .map((String part) => part.trim())
        .where((String part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return loginMessageFormat;
    final Map<String, String> fields = <String, String>{};
    for (final String part in parts) {
      final int eq = part.indexOf('=');
      if (eq <= 0 || eq == part.length - 1) return loginMessageFormat;
      fields[part.substring(0, eq).trim()] = part.substring(eq + 1).trim();
    }
    for (final String key in _platform.requiredCookieKeys) {
      final String? value = fields[key];
      if (value == null || value.isEmpty) {
        return loginMessageMissingKeyFor(key);
      }
    }
    return null;
  }

  /// 登录态校验：B站走已有客户端，知乎走知乎适配器。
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
    final ZhihuAdapter adapter = ZhihuAdapter(
      transport: widget.transport ?? const RealHttpTransport(),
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

  Future<void> _submit() async {
    if (_checking) return;
    final String raw = _controller.text.trim();
    if (raw.isEmpty) return;
    final String? formatError = _formatError(raw);
    if (formatError != null) {
      setState(() => _error = formatError);
      return;
    }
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
    return Row(
      children: loginPlatforms.map((LoginPlatform option) {
        return Padding(
          padding: const EdgeInsets.only(right: AppSpacing.s2),
          child: ChoiceChip(
            label: Text(option.label),
            selected: option.platform == _platform.platform,
            onSelected: _checking
                ? null
                : (bool selected) {
                    if (!selected) return;
                    setState(() {
                      _platform = option;
                      _error = null;
                    });
                  },
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
          title:
              Text(loginLoginPlatform.replaceAll('{label}', _platform.label))),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.s6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            _buildPlatformPicker(),
            const SizedBox(height: AppSpacing.s4),
            Text(_platform.hint),
            if (_error != null) ...<Widget>[
              const SizedBox(height: AppSpacing.s4),
              Container(
                padding: const EdgeInsets.all(AppSpacing.s3),
                decoration: BoxDecoration(
                  color: scheme.errorContainer,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: Text(
                  _error!,
                  style: TextStyle(color: scheme.onErrorContainer),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.s4),
            TextField(
              controller: _controller,
              enabled: !_checking,
              maxLines: 4,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: '粘贴 Cookie',
              ),
              onChanged: (String _) => setState(() {}),
            ),
            if (!_hasInput)
              const Padding(
                padding: EdgeInsets.only(top: AppSpacing.s2),
                child: Text(btnPasteCookieFirst,
                    style: TextStyle(fontSize: AppTextSize.sm)),
              ),
            const SizedBox(height: AppSpacing.s4),
            FilledButton(
              onPressed: (_checking || !_hasInput) ? null : _submit,
              child: _checking
                  ? const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: AppSpacing.s2),
                        Text(statusValidating),
                      ],
                    )
                  : const Text(btnLogin),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 设置组 ────────────────────────────────────────────────────────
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

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TagRepository _tagRepository =
      widget.tagRepository ?? InMemoryTagRepository();
  late final DataPrivacyController _dataPrivacyController =
      widget.dataPrivacyController ?? InMemoryDataPrivacyController();
  Future<void> _logout() async {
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
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(btnLogoutConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    // 只清登录凭证；本地收藏、标签与设置不动。
    await widget.storage.clear();
    widget.onLoggedOut?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(navSettings)),
      body: ListView(
        children: <Widget>[
          ListTile(title: const Text(navSyncUnitsManage), onTap: () {}),
          ListTile(
            title: const Text(navNotifications),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => NotificationSettingsPage(
                settings: widget.notificationSettings,
                permission: widget.permissionGateway,
              ),
            )),
          ),
          ListTile(title: const Text(setTheme), onTap: () {}),
          StorageCard(repository: widget.storageSettings),
          ListTile(
            title: const Text(navDataPrivacy),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => DataPrivacyPage(
                controller: _dataPrivacyController,
              ),
            )),
          ),
          ListTile(
            title: const Text(navNetworkDiag),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const NetworkDiagnosticPage(),
            )),
          ),
          ListTile(
            title: const Text(recycleTitle),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) =>
                  RecycleBinPage(repository: widget.trashRepository),
            )),
          ),
          ListTile(
            title: const Text(navTagsManage),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => TagManagementPage(repository: _tagRepository),
            )),
          ),
          ListTile(
            title: const Text(btnLogout),
            onTap: _logout,
          ),
          ListTile(
            title: const Text(navAbout),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const AboutPage(),
            )),
          ),
        ],
      ),
    );
  }
}

// ── 数据与隐私 ────────────────────────────────────────────────────
// 页面与备份服务见 data_privacy.dart。

// ── 网络与诊断 ────────────────────────────────────────────────────
class NetworkDiagnosticPage extends StatelessWidget {
  const NetworkDiagnosticPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(navNetworkDiag)),
      body: const Center(child: Text(diagPanelPlaceholder)),
    );
  }
}

// ── 回收站 ────────────────────────────────────────────────────────
// 页面与数据模型见 trash.dart。

// ── 其余占位屏 ────────────────────────────────────────────────────
class InboxPage extends StatelessWidget {
  const InboxPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: AppBar(title: const Text(navInboxPending)),
        body: const Center(child: Text(statusPlaceholder)));
  }
}

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: AppBar(title: const Text(navHistory)),
        body: const Center(child: Text(statusPlaceholder)));
  }
}

class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(navMore)),
      body: ListView(
        children: const <Widget>[
          ListTile(title: Text(navGuide)),
          ListTile(title: Text(navFaq)),
          ListTile(title: Text(btnCheckUpdate)),
        ],
      ),
    );
  }
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(navAbout)),
      body: const Center(child: Text('BookmarkHub V2.0.10')),
    );
  }
}
