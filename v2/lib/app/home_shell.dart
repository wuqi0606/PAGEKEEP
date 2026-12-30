import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:bookmarkhub_android/domain/content/content_source.dart';
import 'package:bookmarkhub_android/api.dart';
import 'package:bookmarkhub_android/data_privacy.dart';
import 'package:bookmarkhub_android/link_add.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/notifications.dart';
import 'package:bookmarkhub_android/domain/search/search.dart';
import 'package:bookmarkhub_android/settings_storage.dart';
import 'package:bookmarkhub_android/storage.dart';
import 'package:bookmarkhub_android/sync_units.dart';
import 'package:bookmarkhub_android/tag_management.dart';
import 'package:bookmarkhub_android/trash.dart';
import 'package:bookmarkhub_android/ui/theme/app_theme.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/widgets/cmp.dart';
import 'package:bookmarkhub_android/ui/strings.dart';
import 'package:bookmarkhub_android/features/inbox/collect_home_page.dart';
import 'package:bookmarkhub_android/features/settings/settings_page.dart';
import 'package:bookmarkhub_android/features/more/more_page.dart';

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
    this.zhihuContentSource,
    this.xiaoheiheContentSource,
    this.themeMode,
    this.onThemeModeChange,
  });

  final AccountStorage storage;
  final ApiClient client;

  /// 收藏箱数据加载器；测试可注入，默认真实拉取。
  final Future<List<FavEntry>> Function()? loadEntries;

  /// 数据层检索（#221）；为空则退回对已加载列表做内存过滤。
  final Future<SearchOutcome> Function(String keyword)? searchEntries;

  /// 知乎正文内容源（按需抓取 + 离线缓存）；为空时知乎阅读页只显示摘要。
  final ContentSource? zhihuContentSource;

  /// 小黑盒正文内容源（按需抓取 + 离线缓存）；为空时小黑盒阅读页只显示摘要。
  final ContentSource? xiaoheiheContentSource;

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
        zhihuContentSource: widget.zhihuContentSource,
        xiaoheiheContentSource: widget.xiaoheiheContentSource,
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
