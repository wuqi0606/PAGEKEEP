import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:bookmarkhub_android/domain/notifications/notification_models.dart';
import 'package:bookmarkhub_android/features/notifications/notification_strings.dart';
import 'package:bookmarkhub_android/ui/theme/app_theme.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/widgets/cmp.dart';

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
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text(toastNotifOff)));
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
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text(toastNotifOn)));
    } else {
      setState(() => _enabled = false);
    }
  }

@override
  Widget build(BuildContext context) {
    final bool denied = _permission == NotificationPermission.denied;
    final CmpPalette p = cmpPaletteOf(context);
    return Scaffold(
      appBar: AppBar(title: const Text(navNotifications)),
      body: CmpPageBody(
        maxWidth: 720,
        child: ListView(
          children: <Widget>[
            CmpSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SwitchListTile(
                    secondary: Icon(Icons.notifications_active_outlined,
                        size: 20, color: p.muted),
                    title: const Text(notifToggle),
                    subtitle:
                        _busy ? const LinearProgressIndicator(minHeight: 2) : null,
                    value: denied ? false : _enabled,
                    onChanged: denied || _busy ? null : _toggle,
                  ),
                  if (!denied)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      child: Text(
                        notifDesc,
                        style: TextStyle(
                            fontSize: AppTextSize.bodySm, color: p.muted),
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
                                  fontSize: AppTextSize.bodySm, color: p.warn),
                            ),
                          ),
                          TextButton(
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
            const CmpBanner(message: notifFreqNote, tone: CmpTone.info),
          ],
        ),
      ),
    );
  }
}
