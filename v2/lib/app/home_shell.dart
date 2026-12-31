import 'package:fluent_ui/fluent_ui.dart';

import 'package:bookmarkhub_android/app/app_container.dart';
import 'package:bookmarkhub_android/domain/auth/account_session.dart';
import 'package:bookmarkhub_android/features/account/account_panel.dart';
import 'package:bookmarkhub_android/features/account/external_profile_launcher.dart';
import 'package:bookmarkhub_android/features/auth/login_page.dart';
import 'package:bookmarkhub_android/features/inbox/collect_home_page.dart';
import 'package:bookmarkhub_android/features/more/more_page.dart';
import 'package:bookmarkhub_android/features/settings/settings_page.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_unit_strings.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_units_page.dart';
import 'package:bookmarkhub_android/ui/strings.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/v2_strings.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_common.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_icons.dart';

/// 首页导航项：顶部导航（Windows / 宽屏）与底部导航（Android / 窄屏）共用。
class _NavItem {
  const _NavItem({required this.label, required this.icon});

  final String label;
  final IconData icon;
}

const List<_NavItem> _navItems = <_NavItem>[
  _NavItem(label: navInbox, icon: V2Icons.bookmarks),
  _NavItem(label: navSyncUnits, icon: V2Icons.sync),
  _NavItem(label: navSettings, icon: V2Icons.settings),
  _NavItem(label: navMore, icon: V2Icons.moreVertical),
];

/// 首页外壳：宽屏顶部导航，窄屏底部导航；两套共用同一份导航项与页面栈。
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.container,
    this.onLoggedOut,
    this.themeMode,
    this.onThemeModeChange,
    this.accentColor,
    this.onAccentColorChange,
  });

  /// 唯一组合根；各页面从同一容器取依赖。
  final AppContainer container;

  /// 退出登录后的回调（由启动分流决定回到登录页）。
  final VoidCallback? onLoggedOut;

  /// 当前主题档（跟随系统 / 浅色 / 深色）。
  final ThemeMode? themeMode;

  /// 设置页切换主题时的回调。
  final ValueChanged<ThemeMode>? onThemeModeChange;

  /// 当前主题色。
  final V2AccentColor? accentColor;

  /// 设置页切换主题色时的回调。
  final ValueChanged<V2AccentColor>? onAccentColorChange;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tab = 0;

  // 页面只建一次：切宽度、切 tab 都复用同一批子树，不重建整棵树。
  late final List<Widget> _pages;
  final GlobalKey _pagesKey = GlobalKey(debugLabel: 'home-pages');
  final ValueNotifier<int> _syncUnitsTick = ValueNotifier<int>(0);
  final ValueNotifier<int> _inboxRefreshTick = ValueNotifier<int>(0);
  List<SavedPlatformAccount> _accounts = const <SavedPlatformAccount>[];
  late int _totalPlatforms;

  @override
  void initState() {
    super.initState();
    final AppContainer c = widget.container;
    _totalPlatforms = c.registry.platforms.length;
    _loadAccounts();
    _pages = <Widget>[
      CollectHomePage(
        loadEntries: c.loadEntries,
        syncRepository: c.syncUnitRepository,
        linkAddRepository: c.linkAddRepository,
        searchEntries: c.searchEntries,
        zhihuContentSource: c.zhihuContentSource,
        xiaoheiheContentSource: c.xiaoheiheContentSource,
        xiaohongshuContentSource: c.xiaohongshuContentSource,
        refreshSignal: _inboxRefreshTick,
      ),
      SyncUnitsPage(
        repository: c.syncUnitRepository,
        refreshSignal: _syncUnitsTick,
      ),
      const SizedBox.shrink(),
      MorePage(onOpenAccounts: _openAccountPanel),
    ];
  }

  Widget _buildSettingsPage() {
    final AppContainer c = widget.container;
    return SettingsPage(
      deps: SettingsDeps(
        session: c.session,
        trashRepository: c.trashRepository,
        storageSettings: c.storageSettings,
        tagRepository: c.tagRepository,
        dataPrivacyController: c.dataPrivacyController,
        notificationSettings: c.notificationSettings,
        permissionGateway: c.permissionGateway,
      ),
      onLoggedOut: widget.onLoggedOut,
      themeMode: widget.themeMode,
      onThemeModeChange: widget.onThemeModeChange,
      accentColor: widget.accentColor,
      onAccentColorChange: widget.onAccentColorChange,
      onAccountsChanged: _loadAccounts,
    );
  }

  Future<void> _loadAccounts() async {
    List<SavedPlatformAccount> accounts;
    try {
      accounts = await widget.container.session.savedAccounts();
    } catch (_) {
      accounts = const <SavedPlatformAccount>[];
    }
    if (!mounted) return;
    setState(() => _accounts = accounts);
  }

  void _selectTab(int index) {
    if (index == 1) _syncUnitsTick.value++;
    if (_tab == index) return;
    setState(() => _tab = index);
  }

  Future<void> _openAccountPanel() async {
    await _loadAccounts();
    if (!mounted) return;
    await showAccountPanel(
      context,
      session: widget.container.session,
      accounts: _accounts,
      totalPlatforms: _totalPlatforms,
      onOpenProfile: _openProfile,
      onLoginOther: _openLoginOther,
      onAccountUpdated: (SavedPlatformAccount updated) {
        if (!mounted) return;
        setState(() {
          final List<SavedPlatformAccount> next = List<SavedPlatformAccount>.of(
            _accounts,
          );
          final int i = next.indexWhere(
            (SavedPlatformAccount a) => a.platform == updated.platform,
          );
          if (i >= 0) next[i] = updated;
          _accounts = next;
        });
      },
    );
  }

  Future<void> _openLoginOther() async {
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      FluentPageRoute<void>(
        builder: (BuildContext context) => LoginPage(
          session: widget.container.session,
          onLoggedIn: () {
            Navigator.of(context).pop();
            _loadAccounts();
            _syncUnitsTick.value++;
            _inboxRefreshTick.value++;
          },
        ),
      ),
    );
  }

  Future<void> _openProfile(SavedPlatformAccount account) async {
    final String? url = account.profileUrl;
    if (!mounted || url == null || url.trim().isEmpty) return;
    final bool opened = await openProfileInExternalBrowser(url);
    if (!opened && mounted) {
      showV2Toast(context, v2ProfileOpenFailed, tone: V2Tone.danger);
    }
  }

  @override
  void dispose() {
    _syncUnitsTick.dispose();
    _inboxRefreshTick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = List<Widget>.of(_pages);
    pages[2] = _buildSettingsPage();
    return ensureFluentTheme(
      context,
      _HomeShell(
        tab: _tab,
        pages: pages,
        pagesKey: _pagesKey,
        accounts: _accounts,
        onTabSelected: _selectTab,
        onOpenAccounts: _openAccountPanel,
      ),
    );
  }
}

class _HomeShell extends StatelessWidget {
  const _HomeShell({
    required this.tab,
    required this.pages,
    required this.pagesKey,
    required this.accounts,
    required this.onTabSelected,
    required this.onOpenAccounts,
  });

  final int tab;
  final List<Widget> pages;
  final GlobalKey pagesKey;
  final List<SavedPlatformAccount> accounts;
  final ValueChanged<int> onTabSelected;
  final VoidCallback onOpenAccounts;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // Windows 桌面与平板走顶部导航；手机竖屏走底部导航。
        final bool wide = constraints.maxWidth >= 900;
        final Widget stack = IndexedStack(
          key: pagesKey,
          index: tab,
          children: pages,
        );
        if (wide) {
          return V2Scaffold(
            key: const ValueKey<String>('home-shell-wide'),
            backgroundColor: p.bg,
            body: SafeArea(
              bottom: false,
              child: Column(
                children: <Widget>[
                  _TopNav(
                    tab: tab,
                    accounts: accounts,
                    onTabSelected: onTabSelected,
                    onOpenAccounts: onOpenAccounts,
                  ),
                  Expanded(child: stack),
                ],
              ),
            ),
          );
        }
        return V2Scaffold(
          key: const ValueKey<String>('home-shell-narrow'),
          backgroundColor: p.bg,
          body: SafeArea(bottom: false, child: stack),
          bottomNavigationBar: _BottomNav(
            tab: tab,
            onTabSelected: onTabSelected,
          ),
        );
      },
    );
  }
}

class _TopNav extends StatelessWidget {
  const _TopNav({
    required this.tab,
    required this.accounts,
    required this.onTabSelected,
    required this.onOpenAccounts,
  });

  final int tab;
  final List<SavedPlatformAccount> accounts;
  final ValueChanged<int> onTabSelected;
  final VoidCallback onOpenAccounts;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    return Container(
      key: const ValueKey<String>('home-top-nav'),
      height: 66,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: p.bg,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Row(
        children: <Widget>[
          const V2Logo(size: 30),
          const SizedBox(width: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(
                appName,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  color: p.text,
                ),
              ),
              const SizedBox(width: 7),
              Text(
                appNameEn,
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                  color: p.muted,
                ),
              ),
            ],
          ),
          const SizedBox(width: 18),
          for (int i = 0; i < _navItems.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 2),
              child: _TopNavItem(
                item: _navItems[i],
                selected: tab == i,
                onTap: () => onTabSelected(i),
              ),
            ),
          const Spacer(),
          V2AccountChip(
            key: const ValueKey<String>('top-account'),
            accounts: accounts,
            onTap: onOpenAccounts,
          ),
        ],
      ),
    );
  }
}

class _TopNavItem extends StatefulWidget {
  const _TopNavItem({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_TopNavItem> createState() => _TopNavItemState();
}

class _TopNavItemState extends State<_TopNavItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    final Color fg = widget.selected
        ? p.primary
        : (_hover ? p.text : p.textSecondary);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        key: ValueKey<String>('nav-item-${widget.item.label}'),
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: widget.selected
                ? p.primarySoft
                : (_hover ? p.hover : p.hover.withValues(alpha: 0)),
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          alignment: Alignment.center,
          child: Text(
            widget.item.label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: widget.selected ? FontWeight.w600 : FontWeight.w500,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.tab, required this.onTabSelected});

  final int tab;
  final ValueChanged<int> onTabSelected;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    return Container(
      key: const ValueKey<String>('home-bottom-nav'),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: <Widget>[
              for (int i = 0; i < _navItems.length; i++)
                Expanded(
                  child: _BottomNavItem(
                    item: _navItems[i],
                    selected: tab == i,
                    onTap: () => onTabSelected(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: V2Pressable(
        key: ValueKey<String>('bottom-nav-${item.label}'),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 48,
              height: 28,
              decoration: BoxDecoration(
                color: selected
                    ? p.primarySoft
                    : p.primarySoft.withValues(alpha: 0),
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              alignment: Alignment.center,
              child: Icon(
                item.icon,
                size: 18,
                color: selected ? p.primary : p.muted,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              item.label,
              style: TextStyle(
                fontSize: 11,
                height: 1.2,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? p.primary : p.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
