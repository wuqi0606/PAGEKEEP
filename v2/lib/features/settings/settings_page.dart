import 'dart:async';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/features/auth/login_webview.dart';
import 'package:bookmarkhub_android/ui/strings.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_common.dart';
import 'package:bookmarkhub_android/features/auth/login_page.dart';
import 'package:bookmarkhub_android/features/more/more_page.dart';
import 'package:bookmarkhub_android/features/notifications/notification_settings_page.dart';
import 'package:bookmarkhub_android/features/notifications/notification_strings.dart';
import 'package:bookmarkhub_android/features/privacy/data_privacy_page.dart';
import 'package:bookmarkhub_android/features/privacy/privacy_strings.dart';
import 'package:bookmarkhub_android/features/settings/settings_controls.dart';
import 'package:bookmarkhub_android/features/settings/storage_card.dart';
import 'package:bookmarkhub_android/features/tags/tag_management_page.dart';
import 'package:bookmarkhub_android/features/tags/tag_strings.dart';
import 'package:bookmarkhub_android/features/trash/recycle_bin_page.dart';
import 'package:bookmarkhub_android/domain/auth/account_session.dart';
import 'package:bookmarkhub_android/domain/backup/data_privacy_controller.dart';
import 'package:bookmarkhub_android/domain/notifications/notification_models.dart';
import 'package:bookmarkhub_android/domain/settings/storage_settings.dart';
import 'package:bookmarkhub_android/domain/trash/trash_models.dart';
import 'package:bookmarkhub_android/features/tags/tag_models.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_icons.dart';

/// 设置页所需依赖（由组合根提供，功能层不反向依赖 app 层）。
class SettingsDeps {
  const SettingsDeps({
    required this.session,
    required this.trashRepository,
    required this.storageSettings,
    required this.tagRepository,
    required this.dataPrivacyController,
    required this.notificationSettings,
    required this.permissionGateway,
  });

  final AccountSession session;
  final TrashRepository trashRepository;
  final StorageSettingsRepository storageSettings;
  final TagRepository tagRepository;
  final DataPrivacyController dataPrivacyController;
  final NotificationSettingsRepository notificationSettings;
  final NotificationPermissionGateway permissionGateway;
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.deps,
    this.onLoggedOut,
    this.themeMode,
    this.onThemeModeChange,
    this.onAccountsChanged,
  });

  final SettingsDeps deps;
  final VoidCallback? onLoggedOut;
  final ThemeMode? themeMode;
  final ValueChanged<ThemeMode>? onThemeModeChange;
  final VoidCallback? onAccountsChanged;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  SettingsDeps get _d => widget.deps;

  void _push(Widget page) {
    Navigator.of(context).push(FluentPageRoute<void>(builder: (_) => page));
  }

  Future<void> _logout() async {
    final V2Palette p = V2Palette.of(context);
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => ContentDialog(
        constraints: const BoxConstraints(maxWidth: 440),
        style: v2DialogStyle(p),
        title: const Text(dialogLogoutTitle),
        content: Text(dialogLogoutBody('B站')),
        actions: <Widget>[
          Button(
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(dialogLogoutCancel),
          ),
          FilledButton(
            style: v2ButtonStyle(
              background: p.danger,
              foreground: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(btnLogoutConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    // 只清登录凭证；本地收藏、标签与设置不动。
    await _d.session.logout();
    await clearLoginWebViewCookies();
    widget.onLoggedOut?.call();
  }

  Widget _buildThemeRow(BuildContext context) {
    return V2SettingRow(
      icon: V2Icons.color,
      title: setTheme,
      trailing: _ThemeSegmented(
        current: widget.themeMode ?? ThemeMode.system,
        onChanged: widget.onThemeModeChange,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    final Widget general = SettingsGroup(
      title: settingsGroupGeneral,
      children: <Widget>[
        _buildThemeRow(context),
        const V2Divider(height: 1),
        V2SettingRow(
          icon: V2Icons.ringer,
          title: navNotifications,
          onTap: () => _push(
            NotificationSettingsPage(
              settings: _d.notificationSettings,
              permission: _d.permissionGateway,
            ),
          ),
        ),
      ],
    );
    final Widget content = SettingsGroup(
      title: settingsGroupContent,
      children: <Widget>[
        V2SettingRow(
          icon: V2Icons.contact,
          title: settingsAddPlatformLogin,
          color: p.success,
          onTap: () => _push(
            LoginPage(
              session: _d.session,
              onLoggedIn: () {
                Navigator.of(context).pop();
                widget.onAccountsChanged?.call();
              },
            ),
          ),
        ),
        const V2Divider(height: 1),
        V2SettingRow(
          icon: V2Icons.tag,
          title: navTagsManage,
          color: p.warning,
          onTap: () => _push(TagManagementPage(repository: _d.tagRepository)),
        ),
        const V2Divider(height: 1),
        V2SettingRow(
          icon: V2Icons.delete,
          title: recycleTitle,
          onTap: () => _push(RecycleBinPage(repository: _d.trashRepository)),
        ),
      ],
    );
    final Widget storage = SettingsGroup(
      title: settingsGroupData,
      children: <Widget>[
        StorageCard(repository: _d.storageSettings),
        const V2Divider(height: 1),
        V2SettingRow(
          icon: V2Icons.shield,
          title: navDataPrivacy,
          color: p.success,
          onTap: () => _push(
            DataPrivacyPage(controller: _d.dataPrivacyController),
          ),
        ),
      ],
    );
    final Widget other = SettingsGroup(
      title: settingsGroupOther,
      children: <Widget>[
        V2SettingRow(
          icon: V2Icons.wifi,
          title: navNetworkDiag,
          color: p.info,
          onTap: () => _push(const NetworkDiagnosticPage()),
        ),
        const V2Divider(height: 1),
        V2SettingRow(
          icon: V2Icons.info,
          title: navAbout,
          onTap: () => _push(const AboutPage()),
        ),
      ],
    );
    final Widget logout = SettingsGroup(
      title: '',
      children: <Widget>[
        V2SettingRow(
          icon: V2Icons.signOut,
          title: btnLogout,
          danger: true,
          onTap: _logout,
        ),
      ],
    );
    final EdgeInsets pad = EdgeInsets.fromLTRB(
      20,
      8,
      20,
      MediaQuery.sizeOf(context).width < 600 ? 88 : 32,
    );
    return ensureFluentTheme(
      context,
      V2Scaffold(
        backgroundColor: p.bg,
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: ListView(
                padding: pad,
                children: <Widget>[
                  const V2PageHeader(title: navSettings),
                  general,
                  const SizedBox(height: 20),
                  content,
                  const SizedBox(height: 20),
                  storage,
                  const SizedBox(height: 20),
                  other,
                  const SizedBox(height: 20),
                  logout,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 设置页分段选择器：外观与设置页卡片一致，替换默认 Fluent ToggleButton。
class _ThemeSegmented extends StatelessWidget {
  const _ThemeSegmented({required this.current, required this.onChanged});

  final ThemeMode current;
  final ValueChanged<ThemeMode>? onChanged;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    final List<(ThemeMode, String)> items = <(ThemeMode, String)>[
      (ThemeMode.system, themeModeSystemLabel),
      (ThemeMode.light, themeModeLightLabel),
      (ThemeMode.dark, themeModeDarkLabel),
    ];
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: p.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final (ThemeMode mode, String label) in items)
            _ThemeSegment(
              key: ValueKey<String>('theme-mode-${mode.name}'),
              label: label,
              selected: current == mode,
              onTap: onChanged == null ? null : () => onChanged!(mode),
            ),
        ],
      ),
    );
  }
}

class _ThemeSegment extends StatefulWidget {
  const _ThemeSegment({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  State<_ThemeSegment> createState() => _ThemeSegmentState();
}

class _ThemeSegmentState extends State<_ThemeSegment> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    final bool enabled = widget.onTap != null;
    final Color fg = widget.selected
        ? p.primary
        : enabled
        ? p.textSecondary
        : p.muted.withValues(alpha: 0.55);
    return MouseRegion(
      cursor: enabled
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: enabled ? (_) => setState(() => _hover = true) : null,
      onExit: enabled ? (_) => setState(() => _hover = false) : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: widget.selected
                ? p.surface
                : _hover
                ? p.hover
                : const Color(0x00000000),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color: widget.selected
                  ? p.border
                  : const Color(0x00000000),
            ),
          ),
          child: Text(
            widget.label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: widget.selected ? FontWeight.w700 : FontWeight.w500,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}
