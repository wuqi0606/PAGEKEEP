import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:bookmarkhub_android/db.dart';
import 'package:bookmarkhub_android/sync_result.dart';
import 'package:bookmarkhub_android/ui/theme/app_theme.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/widgets/cmp.dart';

// ── 文案（逐字照 #154）────────────────────────────────────────────

const String notifSection = '通知';
const String notifToggle = '同步完成时提醒';
const String notifDesc = '同步完成或失败时在系统里提醒，点开可看结果。';
const String notifPermissionOff = '通知权限已关闭';
const String btnOpenSystemSettings = '去系统设置开启';
const String notifFreqNote = '同一轮同步只提醒一次；两次提醒至少隔 5 分钟。';
const String toastNotifOn = '通知已开启';
const String toastNotifOff = '已关闭通知';
const String notifResultGone = '这次同步的结果已过期，已回到收藏箱';

/// `nav.notifications`：通知设置页标题。
const String navNotifications = '通知设置';

// ── #252：带占位符的文案常量（值逐字等于 copy/ui-strings.json 的登记文案）──

/// `notif.sync_done_platform`：单平台同步完成通知。
const String notifSyncDonePlatform = '同步完成 · {platform} 新增 {count} 条';

String notifDone(String platform, int count) => notifSyncDonePlatform
    .replaceAll('{platform}', platform)
    .replaceAll('{count}', '$count');

/// `notif.sync_done_units`：多单元同步完成通知。
const String notifSyncDoneUnits = '同步完成 · {units} 个单元 · 共 {count} 条';

String notifDoneMerged(int units, int count) => notifSyncDoneUnits
    .replaceAll('{units}', '$units')
    .replaceAll('{count}', '$count');

/// `notif.sync_fail_platform`：单平台同步失败通知。
const String notifSyncFailPlatform = '同步失败 · {platform}，点开查看原因';

String notifFail(String platform) =>
    notifSyncFailPlatform.replaceAll('{platform}', platform);

/// `notif.sync_fail_units`：多单元同步失败通知。
const String notifSyncFailUnits = '同步失败 · {units} 个单元，点开查看原因';

String notifFailMerged(int units) =>
    notifSyncFailUnits.replaceAll('{units}', '$units');

// ── 权限 ───────────────────────────────────────────────────────────

enum NotificationPermission { granted, denied, notDetermined }

abstract class NotificationPermissionGateway {
  Future<NotificationPermission> check();

  Future<NotificationPermission> request();
}

/// 默认实现：本机没有接系统通知插件时按「已授权」处理（见已知限制）。
class NoopNotificationPermissionGateway
    implements NotificationPermissionGateway {
  const NoopNotificationPermissionGateway();

  @override
  Future<NotificationPermission> check() async =>
      NotificationPermission.granted;

  @override
  Future<NotificationPermission> request() async =>
      NotificationPermission.granted;
}

class FakeNotificationPermissionGateway
    implements NotificationPermissionGateway {
  FakeNotificationPermissionGateway(this.permission, {this.requestResult});

  NotificationPermission permission;

  /// request() 返回的结果；为空时返回当前 permission。
  NotificationPermission? requestResult;
  int requestCount = 0;

  @override
  Future<NotificationPermission> check() async => permission;

  @override
  Future<NotificationPermission> request() async {
    requestCount++;
    final NotificationPermission result = requestResult ?? permission;
    permission = result;
    return result;
  }
}

// ── 设置持久化 ─────────────────────────────────────────────────────

abstract class NotificationSettingsRepository {
  Future<bool> loadEnabled();

  Future<void> saveEnabled(bool enabled);

  Future<bool> hasAskedPermission();

  Future<void> markAskedPermission();
}

class InMemoryNotificationSettingsRepository
    implements NotificationSettingsRepository {
  InMemoryNotificationSettingsRepository({this.enabled = false});

  bool enabled;
  bool asked = false;

  @override
  Future<bool> loadEnabled() async => enabled;

  @override
  Future<void> saveEnabled(bool value) async => enabled = value;

  @override
  Future<bool> hasAskedPermission() async => asked;

  @override
  Future<void> markAskedPermission() async => asked = true;
}

class KeyValueNotificationSettingsRepository
    implements NotificationSettingsRepository {
  KeyValueNotificationSettingsRepository(this.store);

  final KeyValueStore store;

  static const String _enabledKey = 'notif.enabled';
  static const String _askedKey = 'notif.permission_asked';

  @override
  Future<bool> loadEnabled() async => (await store.read(_enabledKey)) == '1';

  @override
  Future<void> saveEnabled(bool enabled) =>
      store.write(_enabledKey, enabled ? '1' : '0');

  @override
  Future<bool> hasAskedPermission() async =>
      (await store.read(_askedKey)) == '1';

  @override
  Future<void> markAskedPermission() => store.write(_askedKey, '1');
}

// ── 通知发送与合并限流 ─────────────────────────────────────────────

class NotificationRequest {
  const NotificationRequest({
    required this.batchId,
    required this.text,
    required this.isFailure,
    required this.units,
    required this.count,
  });

  final String batchId;
  final String text;
  final bool isFailure;
  final int units;
  final int count;
}

abstract class NotificationGateway {
  Future<void> send(NotificationRequest request);
}

class RecordingNotificationGateway implements NotificationGateway {
  final List<NotificationRequest> sent = <NotificationRequest>[];

  @override
  Future<void> send(NotificationRequest request) async => sent.add(request);
}

abstract class LimiterScheduler {
  DateTime now();

  void schedule(Duration delay, void Function() callback);
}

class RealLimiterScheduler implements LimiterScheduler {
  const RealLimiterScheduler();

  @override
  DateTime now() => DateTime.now();

  @override
  void schedule(Duration delay, void Function() callback) {
    Timer(delay, callback);
  }
}

/// 合并限流四个数：窗口 3 秒、一次最多 10 个单元、两次通知最小间隔 5 分钟、
/// 超窗累积补发；失败优先且绝不并入成功通知。
class MergeLimiter {
  MergeLimiter({required this.gateway, required this.scheduler});

  static const Duration mergeWindow = Duration(seconds: 3);
  static const Duration minInterval = Duration(minutes: 5);
  static const int maxUnitsPerNotification = 10;

  final NotificationGateway gateway;
  final LimiterScheduler scheduler;

  final List<_UnitDone> _pending = <_UnitDone>[];
  bool _windowScheduled = false;
  DateTime? _lastSentAt;

  /// 记录一个同步单元完成；多个单元在 3 秒窗口内到达会合并。
  void recordUnit({
    required String batchId,
    required bool success,
    required int count,
    String platform = 'B站',
  }) {
    _pending.add(_UnitDone(
      batchId: batchId,
      success: success,
      count: count,
      platform: platform,
    ));
    if (!_windowScheduled) {
      _windowScheduled = true;
      scheduler.schedule(mergeWindow, _flushWindow);
    }
  }

  void _flushWindow() {
    _windowScheduled = false;
    _flush();
  }

  void _flush() {
    if (_pending.isEmpty) return;
    final DateTime current = scheduler.now();
    if (_lastSentAt != null) {
      final Duration since = current.difference(_lastSentAt!);
      if (since < minInterval) {
        // 超窗累积：不丢事件，等到最小间隔边界再补发。
        scheduler.schedule(minInterval - since, _flush);
        return;
      }
    }
    final List<_UnitDone> batch = List<_UnitDone>.of(_pending);
    _pending.clear();
    final List<_UnitDone> failures =
        batch.where((_UnitDone e) => !e.success).toList();
    if (failures.isNotEmpty) {
      // 失败优先：只发失败通知，成功不并入，避免「共 N 条」掩盖失败。
      final int count =
          failures.fold<int>(0, (int sum, _UnitDone e) => sum + e.count);
      gateway.send(NotificationRequest(
        batchId: failures.first.batchId,
        text: failures.length == 1
            ? notifFail(failures.first.platform)
            : notifFailMerged(failures.length),
        isFailure: true,
        units: failures.length,
        count: count,
      ));
    } else {
      final int count =
          batch.fold<int>(0, (int sum, _UnitDone e) => sum + e.count);
      gateway.send(NotificationRequest(
        batchId: batch.first.batchId,
        text: batch.length == 1
            ? notifDone(batch.first.platform, count)
            : notifDoneMerged(batch.length, count),
        isFailure: false,
        units: batch.length,
        count: count,
      ));
    }
    _lastSentAt = current;
  }
}

class _UnitDone {
  const _UnitDone({
    required this.batchId,
    required this.success,
    required this.count,
    required this.platform,
  });

  final String batchId;
  final bool success;
  final int count;
  final String platform;
}

// ── 点击通知跳转 ───────────────────────────────────────────────────

enum AppLifecycle { foreground, background, terminated }

enum NotificationTapAction { pushResult, startAtResult, homeWithExpiredToast }

class NotificationRouter {
  NotificationRouter({required this.resultExists});

  final Future<bool> Function(String batchId) resultExists;

  Future<NotificationTapAction> onTap({
    required String batchId,
    required AppLifecycle lifecycle,
  }) async {
    if (!await resultExists(batchId)) {
      return NotificationTapAction.homeWithExpiredToast;
    }
    return lifecycle == AppLifecycle.terminated
        ? NotificationTapAction.startAtResult
        : NotificationTapAction.pushResult;
  }
}

// ── 首次同步成功后才申请权限 ───────────────────────────────────────

class NotificationPermissionCoordinator {
  NotificationPermissionCoordinator({
    required this.settings,
    required this.permission,
  });

  final NotificationSettingsRepository settings;
  final NotificationPermissionGateway permission;

  Future<void> onSyncFinished(SyncOutcomeTier tier) async {
    if (tier != SyncOutcomeTier.success) return;
    if (await settings.hasAskedPermission()) return;
    await settings.markAskedPermission();
    await permission.request();
  }
}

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
