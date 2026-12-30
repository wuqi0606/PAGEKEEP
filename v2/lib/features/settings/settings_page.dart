import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:bookmarkhub_android/api.dart';
import 'package:bookmarkhub_android/data_privacy.dart';
import 'package:bookmarkhub_android/login_webview.dart';
import 'package:bookmarkhub_android/notifications.dart';
import 'package:bookmarkhub_android/settings_storage.dart';
import 'package:bookmarkhub_android/storage.dart';
import 'package:bookmarkhub_android/sync_units.dart';
import 'package:bookmarkhub_android/tag_management.dart';
import 'package:bookmarkhub_android/trash.dart';
import 'package:bookmarkhub_android/ui/theme/app_theme.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/widgets/cmp.dart';
import 'package:bookmarkhub_android/ui/strings.dart';
import 'package:bookmarkhub_android/features/auth/login_page.dart';
import 'package:bookmarkhub_android/features/more/more_page.dart';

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
