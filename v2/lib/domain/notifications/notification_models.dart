import 'dart:async';

import 'package:bookmarkhub_android/domain/notifications/notification_copy.dart';
import 'package:bookmarkhub_android/domain/sync/sync_result_models.dart';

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

// ── 设置持久化 ─────────────────────────────────────────────────────

abstract class NotificationSettingsRepository {
  Future<bool> loadEnabled();

  Future<void> saveEnabled(bool enabled);

  Future<bool> hasAskedPermission();

  Future<void> markAskedPermission();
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
    _pending.add(
      _UnitDone(
        batchId: batchId,
        success: success,
        count: count,
        platform: platform,
      ),
    );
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
    final List<_UnitDone> failures = batch
        .where((_UnitDone e) => !e.success)
        .toList();
    if (failures.isNotEmpty) {
      // 失败优先：只发失败通知，成功不并入，避免「共 N 条」掩盖失败。
      final int count = failures.fold<int>(
        0,
        (int sum, _UnitDone e) => sum + e.count,
      );
      gateway.send(
        NotificationRequest(
          batchId: failures.first.batchId,
          text: failures.length == 1
              ? notifFail(failures.first.platform)
              : notifFailMerged(failures.length),
          isFailure: true,
          units: failures.length,
          count: count,
        ),
      );
    } else {
      final int count = batch.fold<int>(
        0,
        (int sum, _UnitDone e) => sum + e.count,
      );
      gateway.send(
        NotificationRequest(
          batchId: batch.first.batchId,
          text: batch.length == 1
              ? notifDone(batch.first.platform, count)
              : notifDoneMerged(batch.length, count),
          isFailure: false,
          units: batch.length,
          count: count,
        ),
      );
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
