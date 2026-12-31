import 'dart:async';

import 'package:fluent_ui/fluent_ui.dart';

import 'package:bookmarkhub_android/domain/notifications/notification_models.dart';
import 'package:bookmarkhub_android/features/notifications/notification_strings.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_common.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_icons.dart';

// ── 通知设置页 ─────────────────────────────────────────────────────

class NotificationSettingsPage extends StatefulWidget {
  const NotificationSettingsPage({
    super.key,
    required this.settings,
    required this.permission,
    this.onOpenSystemSettings,
  });

  final NotificationSettingsRepository settings;
  final NotificationPermissionGateway permission;
  final VoidCallback? onOpenSystemSettings;

  @override
  State<NotificationSettingsPage> createState() =>
      _NotificationSettingsPageState();
}

class _NotificationSettingsPageState extends State<NotificationSettingsPage> {
  bool _enabled = false;
  bool _busy = false;
  NotificationPermission _permission = NotificationPermission.notDetermined;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final bool enabled = await widget.settings.loadEnabled();
    final NotificationPermission permission = await widget.permission.check();
    if (!mounted) return;
    setState(() {
      _enabled = enabled && permission == NotificationPermission.granted;
      _permission = permission;
    });
  }

  Future<void> _toggle(bool value) async {
    if (_busy) return;
    if (!value) {
      await widget.settings.saveEnabled(false);
      if (!mounted) return;
      setState(() => _enabled = false);
      showV2Toast(context, toastNotifOff);
      return;
    }
    setState(() => _busy = true);
    NotificationPermission permission = _permission;
    if (permission != NotificationPermission.granted) {
      permission = await widget.permission.request();
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _permission = permission;
    });
    if (permission == NotificationPermission.granted) {
      await widget.settings.saveEnabled(true);
      if (!mounted) return;
      setState(() => _enabled = true);
      showV2Toast(context, toastNotifOn);
    } else {
      setState(() => _enabled = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool denied = _permission == NotificationPermission.denied;
    final V2Palette p = V2Palette.of(context);
    return ensureFluentTheme(
      context,
      V2Scaffold(
        backgroundColor: p.bg,
        appBar: V2AppBar(
          backgroundColor: p.bg,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          title: const Text(navNotifications),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: <Widget>[
                V2Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      ListTile(
                        leading: Icon(
                          V2Icons.ringer,
                          size: 20,
                          color: p.primary,
                        ),
                        title: const Text(notifToggle),
                        subtitle: _busy
                            ? const ProgressBar(strokeWidth: 2)
                            : null,
                        trailing: ToggleSwitch(
                          checked: denied ? false : _enabled,
                          onChanged: denied || _busy ? null : _toggle,
                        ),
                      ),
                      if (!denied)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                          child: Text(
                            notifDesc,
                            style: TextStyle(
                              fontSize: AppTextSize.bodySm,
                              color: p.muted,
                            ),
                          ),
                        ),
                      if (denied)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  notifPermissionOff,
                                  style: TextStyle(
                                    fontSize: AppTextSize.bodySm,
                                    color: p.warning,
                                  ),
                                ),
                              ),
                              Button(
                                onPressed: widget.onOpenSystemSettings,
                                child: const Text(btnOpenSystemSettings),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.s3),
                const V2Banner(message: notifFreqNote, tone: V2Tone.info),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
