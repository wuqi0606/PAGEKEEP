import 'dart:async';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/features/auth/login_webview.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/strings.dart';
import 'package:bookmarkhub_android/ui/v2_strings.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_common.dart';
import 'package:bookmarkhub_android/features/auth/login_page.dart';
import 'package:bookmarkhub_android/features/more/more_page.dart';
import 'package:bookmarkhub_android/features/notifications/notification_settings_page.dart';
import 'package:bookmarkhub_android/features/notifications/notification_strings.dart';
import 'package:bookmarkhub_android/features/privacy/data_privacy_page.dart';
import 'package:bookmarkhub_android/features/privacy/privacy_strings.dart';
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
    final V2Palette p = V2Palette.of(context);
    final ThemeMode current = widget.themeMode ?? ThemeMode.system;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: 12,
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: p.surfaceAlt,
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: Icon(V2Icons.color, size: 18, color: p.muted),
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
          Wrap(
            spacing: 6,
            children: <Widget>[
              for (final (ThemeMode mode, String label)
                  in <(ThemeMode, String)>[
                    (ThemeMode.system, themeModeSystemLabel),
                    (ThemeMode.light, themeModeLightLabel),
                    (ThemeMode.dark, themeModeDarkLabel),
                  ])
                ToggleButton(
                  key: ValueKey<String>('theme-mode-${mode.name}'),
                  checked: current == mode,
                  onChanged: widget.onThemeModeChange == null
                      ? null
                      : (_) => widget.onThemeModeChange!(mode),
                  child: Text(
                    label,
                    style: const TextStyle(fontSize: AppTextSize.xs),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    return ensureFluentTheme(
      context,
      V2Scaffold(
        backgroundColor: p.bg,
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1320),
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final bool wide = constraints.maxWidth >= 1000;
                  final Widget general = V2SectionCard(
                    title: settingsGroupGeneral,
                    padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
                    child: Column(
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
                    ),
                  );
                  final Widget content = V2SectionCard(
                    title: settingsGroupContent,
                    padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
                    child: Column(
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
                          onTap: () => _push(
                            TagManagementPage(repository: _d.tagRepository),
                          ),
                        ),
                        const V2Divider(height: 1),
                        V2SettingRow(
                          icon: V2Icons.delete,
                          title: recycleTitle,
                          onTap: () => _push(
                            RecycleBinPage(repository: _d.trashRepository),
                          ),
                        ),
                      ],
                    ),
                  );
                  final Widget storage = V2SectionCard(
                    title: settingsGroupData,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        StorageCard(repository: _d.storageSettings),
                        const V2Divider(height: 1),
                        V2SettingRow(
                          icon: V2Icons.shield,
                          title: navDataPrivacy,
                          color: p.success,
                          onTap: () => _push(
                            DataPrivacyPage(
                              controller: _d.dataPrivacyController,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                  final Widget other = V2SectionCard(
                    title: settingsGroupOther,
                    padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
                    child: Column(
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
                    ),
                  );
                  final Widget logout = V2Card(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: V2SettingRow(
                      icon: V2Icons.signOut,
                      title: btnLogout,
                      danger: true,
                      onTap: _logout,
                    ),
                  );
                  final EdgeInsets pad = EdgeInsets.fromLTRB(
                    20,
                    8,
                    20,
                    wide ? 24 : 88,
                  );
                  return ListView(
                    padding: pad,
                    children: <Widget>[
                      const V2PageHeader(
                        title: navSettings,
                        subtitle: settingsSubtitle,
                      ),
                      if (wide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Expanded(
                              flex: 11,
                              child: Column(
                                children: <Widget>[
                                  storage,
                                  const SizedBox(height: 14),
                                  general,
                                  const SizedBox(height: 14),
                                  content,
                                ],
                              ),
                            ),
                            const SizedBox(width: 18),
                            Expanded(
                              flex: 9,
                              child: Column(
                                children: <Widget>[
                                  other,
                                  const SizedBox(height: 14),
                                  logout,
                                ],
                              ),
                            ),
                          ],
                        )
                      else ...<Widget>[
                        storage,
                        const SizedBox(height: 14),
                        general,
                        const SizedBox(height: 14),
                        content,
                        const SizedBox(height: 14),
                        other,
                        const SizedBox(height: 14),
                        logout,
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
