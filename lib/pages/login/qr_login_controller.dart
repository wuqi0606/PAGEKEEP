/// 扫码登录状态机（P-03）：180 秒倒计时、七态切换与停表规则。
///
/// 依据 #53 2.2「计时规则」：
/// - 有效期 180 秒（docs 4.2），每秒刷新；切后台不暂停，回来按真实剩余显示
///   （本控制器只认外部 tick 时间，页面按真实时钟驱动）；
/// - 过期后不延长原码，「重新生成」重新计时 180 秒；
/// - 成功、取消、网络错误都立即停表。
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' show ChangeNotifier;

import 'models.dart';

/// 扫码登录状态机。
class QrLoginController extends ChangeNotifier {
  /// 创建状态机。
  ///
  /// [validitySeconds] 默认 180（docs 4.2）；[expiringThresholdSeconds]
  /// 默认 30（剩余不足 30 秒切提示语气）；[autoStart] 为 true 时立即开始
  /// 计时并进入等待扫码。
  QrLoginController({
    this.validitySeconds = defaultValiditySeconds,
    this.expiringThresholdSeconds = defaultExpiringThresholdSeconds,
    this.tickInterval = const Duration(seconds: 1),
    bool autoStart = false,
  }) : _remainSec = validitySeconds {
    if (autoStart) {
      _startTicker();
    }
  }

  /// 二维码有效期（docs 4.2：180 秒）。
  static const int defaultValiditySeconds = 180;

  /// 剩余不足多少秒切提示语气（#53 2.1）。
  static const int defaultExpiringThresholdSeconds = 30;

  /// 有效期（秒）。
  final int validitySeconds;

  /// 提示语气阈值（秒）。
  final int expiringThresholdSeconds;

  /// 计时刷新间隔。
  final Duration tickInterval;

  Timer? _ticker;
  int _remainSec;
  QrLoginPhase _phase = QrLoginPhase.waiting;
  bool _disposed = false;

  /// 当前状态。
  QrLoginPhase get phase => _phase;

  /// 当前剩余秒数。
  int get remainSec => _remainSec;

  /// 是否在计时（等待扫码 / 剩余不足 30 秒 / 已扫待确认）。
  bool get counting =>
      _phase == QrLoginPhase.waiting ||
      _phase == QrLoginPhase.expiring ||
      _phase == QrLoginPhase.scanned;

  /// 进入等待扫码并重新计时 180 秒（首次进入、重试、重新生成共用）。
  void start() {
    _remainSec = validitySeconds;
    _stopTicker();
    _startTicker();
    _setPhase(QrLoginPhase.waiting);
  }

  /// 手动推进一秒（页面计时器与测试共用，便于确定性断言）。
  void tick() {
    if (!counting) {
      return;
    }
    if (_remainSec <= 0) {
      _expire();
      return;
    }
    _remainSec = math.max(0, _remainSec - 1);
    if (_remainSec == 0) {
      _expire();
      return;
    }
    if (_phase == QrLoginPhase.scanned) {
      // 已扫描后不再回到等待态，只更新剩余秒数。
      _notify();
      return;
    }
    _setPhase(
      _remainSec <= expiringThresholdSeconds
          ? QrLoginPhase.expiring
          : QrLoginPhase.waiting,
    );
  }

  /// 手机端扫到二维码。
  void markScanned() {
    if (!counting) {
      return;
    }
    _setPhase(QrLoginPhase.scanned);
  }

  /// 登录成功（停表）。
  void markSuccess() {
    _stopTicker();
    _setPhase(QrLoginPhase.success);
  }

  /// 用户取消（停表，不写半截凭证）。
  void markCanceled() {
    _stopTicker();
    _setPhase(QrLoginPhase.canceled);
  }

  /// 二维码请求失败（仍有网）。
  void markNetworkError() {
    _stopTicker();
    _setPhase(QrLoginPhase.networkError);
  }

  /// 离线/恢复联网切换：离线停表；恢复后重新进入等待扫码。
  void setOffline(bool offline) {
    if (offline) {
      _stopTicker();
      _setPhase(QrLoginPhase.offline);
    } else if (_phase == QrLoginPhase.offline) {
      start();
    }
  }

  /// 重新生成二维码（等待扫码 + 重新计时 180 秒）。
  void regenerate() {
    start();
  }

  void _expire() {
    _stopTicker();
    _setPhase(QrLoginPhase.expired);
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(tickInterval, (_) => tick());
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  void _setPhase(QrLoginPhase phase) {
    _phase = phase;
    _notify();
  }

  void _notify() {
    if (_disposed) {
      return;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _stopTicker();
    super.dispose();
  }
}
