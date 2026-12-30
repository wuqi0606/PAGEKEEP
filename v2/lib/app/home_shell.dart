import 'package:material_ui/material_ui.dart';
import 'package:bookmarkhub_android/app/app_container.dart';
import 'package:bookmarkhub_android/ui/theme/app_theme.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/widgets/cmp.dart';
import 'package:bookmarkhub_android/ui/strings.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_unit_strings.dart';
import 'package:bookmarkhub_android/features/inbox/collect_home_page.dart';
import 'package:bookmarkhub_android/features/settings/settings_page.dart';
import 'package:bookmarkhub_android/features/more/more_page.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_units_page.dart';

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
    required this.container,
    this.onLoggedOut,
    this.themeMode,
    this.onThemeModeChange,
  });

  /// 唯一组合根；各页面从同一容器取依赖。
  final AppContainer container;

  /// 退出登录后的回调（由启动分流决定回到登录页）。
  final VoidCallback? onLoggedOut;

  /// 当前主题档（跟随系统 / 浅色 / 深色）。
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
    final AppContainer c = widget.container;
    _pages = <Widget>[
      CollectHomePage(
        loadEntries: c.loadEntries,
        syncRepository: c.syncUnitRepository,
        linkAddRepository: c.linkAddRepository,
        searchEntries: c.searchEntries,
        zhihuContentSource: c.zhihuContentSource,
        xiaoheiheContentSource: c.xiaoheiheContentSource,
      ),
      SyncUnitsPage(
        repository: c.syncUnitRepository,
        refreshSignal: _syncUnitsTick,
      ),
      SettingsPage(
        deps: SettingsDeps(
          session: c.session,
          trashRepository: c.trashRepository,
          storageSettings: c.storageSettings,
          tagRepository: c.tagRepository,
          dataPrivacyController: c.dataPrivacyController,
          notificationSettings: c.notificationSettings,
          permissionGateway: c.permissionGateway,
          syncUnitRepository: c.syncUnitRepository,
        ),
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
