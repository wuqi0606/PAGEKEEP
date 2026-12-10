/// P-03 扫码登录页：二维码 + 180 秒倒计时 + 七态切换。
///
/// 依据 #53 第 2 节：等待扫码（180 秒倒数）→ 剩余不足 30 秒提示 → 已扫待确认
/// → 登录成功/已过期/已取消/网络错误；离线单独一态。取消即返回、不写半截
/// 凭证；登录成功读账号后回调 [onLoggedIn]，由外壳关闭页面回平台卡片。
/// 文案全部来自 [LoginCopy]（key 见 copy/ui-strings.json）。
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/cmp_foundation.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/cmp_banner.dart';
import '../../ui/widgets/cmp_buttons.dart';
import '../../ui/widgets/cmp_note.dart';
import '../../ui/widgets/cmp_qr.dart';
import 'copy.dart';
import 'models.dart';
import 'platform_map.dart';
import 'qr_login_controller.dart';

/// P-03 扫码登录页。
class P03QrLoginPage extends StatefulWidget {
  /// 创建扫码登录页。
  ///
  /// [controller] 注入后由调用方管理生命周期（测试与外壳共用状态机）；
  /// 不传时页面自建并在销毁时释放。[offline] 为离线态；[onLoggedIn] 在登录
  /// 成功后经 [successCloseDelay] 触发；[onCancel] 在用户取消时触发。
  const P03QrLoginPage({
    super.key,
    required this.copy,
    required this.platform,
    this.offline = false,
    this.controller,
    this.onCancel,
    this.onSwitchLoginMode,
    this.onLoggedIn,
    this.onRetry,
    this.successCloseDelay = const Duration(seconds: 2),
  });

  /// 文案源。
  final LoginCopy copy;

  /// 登录平台。
  final Platform platform;

  /// 是否离线（无网络，无法生成二维码）。
  final bool offline;

  /// 注入的状态机（null 时页面自建）。
  final QrLoginController? controller;

  /// 用户取消（关闭页面，不保存凭证）。
  final VoidCallback? onCancel;

  /// 切换登录方式（扫码 ↔ 短信验证码，未验证只展示说明）。
  final VoidCallback? onSwitchLoginMode;

  /// 登录成功（读账号后回平台卡片）。
  final VoidCallback? onLoggedIn;

  /// 网络错误/离线后的重试。
  final VoidCallback? onRetry;

  /// 登录成功后停留时长（读账号约 2 秒）。
  final Duration successCloseDelay;

  @override
  State<P03QrLoginPage> createState() => _P03QrLoginPageState();
}

class _P03QrLoginPageState extends State<P03QrLoginPage> {
  late final QrLoginController _controller;
  late final bool _ownsController;
  bool _smsMode = false;
  Timer? _successTimer;
  bool _successScheduled = false;

  /// 二维码载荷（真实图形生成属二维码库/平台通道，本页用占位方块表示）。
  static const String _qrPayload = 'https://qr.chubby.local/p03';

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? QrLoginController(autoStart: true);
    _ownsController = widget.controller == null;
    _controller.addListener(_onControllerChanged);
    if (widget.offline) {
      _controller.setOffline(true);
    }
  }

  @override
  void didUpdateWidget(P03QrLoginPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.offline && !widget.offline) {
      _controller.setOffline(false);
    }
  }

  @override
  void dispose() {
    _successTimer?.cancel();
    _controller.removeListener(_onControllerChanged);
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  void _onControllerChanged() {
    if (_controller.phase == QrLoginPhase.success) {
      _scheduleSuccess();
    }
    if (mounted) {
      setState(() {});
    }
  }

  void _scheduleSuccess() {
    if (_successScheduled) {
      return;
    }
    _successScheduled = true;
    _successTimer = Timer(widget.successCloseDelay, () {
      widget.onLoggedIn?.call();
    });
  }

  void _cancel() {
    _controller.markCanceled();
    widget.onCancel?.call();
  }

  void _retry() {
    _successScheduled = false;
    _successTimer?.cancel();
    _controller.start();
    widget.onRetry?.call();
  }

  void _toggleSms() {
    setState(() {
      _smsMode = !_smsMode;
    });
    widget.onSwitchLoginMode?.call();
  }

  QrLoginPhase get _displayPhase =>
      widget.offline ? QrLoginPhase.offline : _controller.phase;

  String _statusLabel(QrLoginPhase phase) {
    final LoginCopy copy = widget.copy;
    switch (phase) {
      case QrLoginPhase.waiting:
        return copy.format('status.qr_waiting', <String, String>{
          'n': '${_controller.remainSec}',
        });
      case QrLoginPhase.expiring:
        return copy.format('status.qr_expiring', <String, String>{
          'n': '${_controller.remainSec}',
        });
      case QrLoginPhase.scanned:
        return copy.text('status.qr_scanned');
      case QrLoginPhase.expired:
        return copy.text('fail.qr_expired');
      case QrLoginPhase.success:
        return copy.text('status.login_success');
      case QrLoginPhase.canceled:
        return copy.text('status.login_canceled');
      case QrLoginPhase.networkError:
        return copy.text('fail.login_network');
      case QrLoginPhase.offline:
        return copy.text('offline.qr');
    }
  }

  bool _qrVisible(QrLoginPhase phase) =>
      phase == QrLoginPhase.waiting ||
      phase == QrLoginPhase.expiring ||
      phase == QrLoginPhase.scanned;

  @override
  Widget build(BuildContext context) {
    final LoginCopy copy = widget.copy;
    final QrLoginPhase phase = _displayPhase;
    final CmpPalette palette = cmpPaletteOf(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                copy.text('nav.login_qr'),
                style: TextStyle(
                  fontSize: AppTextSize.title,
                  fontWeight: FontWeight.w600,
                  color: palette.text,
                ),
              ),
              const SizedBox(width: AppSpacing.s2),
              Text(
                loginPlatformLabel(widget.platform),
                style: TextStyle(
                  fontSize: AppTextSize.bodySm,
                  color: palette.muted,
                ),
              ),
              const Spacer(),
              IconButton(
                key: const ValueKey<String>('p03-close'),
                icon: const Icon(Icons.close),
                color: palette.muted,
                onPressed: _cancel,
              ),
            ],
          ),
          if (phase == QrLoginPhase.offline)
            CmpBanner(
              tone: CmpBannerTone.warn,
              message: copy.text('offline.qr'),
            ),
          if (phase == QrLoginPhase.networkError)
            CmpBanner(
              tone: CmpBannerTone.error,
              message: copy.text('fail.login_network'),
              actionLabel: copy.text('btn.retry'),
              onAction: _retry,
            ),
          if (phase == QrLoginPhase.expired)
            CmpBanner(
              tone: CmpBannerTone.error,
              message: copy.text('fail.qr_expired'),
            ),
          if (phase == QrLoginPhase.success)
            CmpBanner(
              tone: CmpBannerTone.success,
              message: copy.text('status.login_success'),
            ),
          if (phase == QrLoginPhase.canceled)
            CmpBanner(
              tone: CmpBannerTone.info,
              message: copy.text('status.login_canceled'),
            ),
          const SizedBox(height: AppSpacing.s4),
          Center(
            child: CmpQrView(
              statusLabel: _statusLabel(phase),
              qrData: _qrVisible(phase) ? _qrPayload : null,
              expired: phase == QrLoginPhase.expired,
              expiredHint: copy.text('fail.qr_expired'),
              regenerateLabel: copy.text('btn.regenerate_qr'),
              onRegenerate: phase == QrLoginPhase.expired
                  ? _controller.regenerate
                  : null,
            ),
          ),
          const SizedBox(height: AppSpacing.s3),
          CmpNote(text: copy.text('guide.qr_hint')),
          if (_smsMode)
            CmpBanner(
              tone: CmpBannerTone.info,
              message: copy.text('status.login_sms_unverified'),
            ),
          if (_smsMode)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s2),
              child: CmpButton(label: copy.text('btn.retry'), onPressed: null),
            ),
          const SizedBox(height: AppSpacing.s4),
          Wrap(
            spacing: AppSpacing.s2,
            runSpacing: AppSpacing.s2,
            children: <Widget>[
              CmpButton(
                key: const ValueKey<String>('p03-switch-login'),
                label: copy.text('btn.switch_login'),
                variant: CmpButtonVariant.ghost,
                onPressed: _toggleSms,
              ),
              if (phase == QrLoginPhase.expired)
                CmpButton(
                  key: const ValueKey<String>('p03-regenerate'),
                  label: copy.text('btn.regenerate_qr'),
                  variant: CmpButtonVariant.primary,
                  onPressed: _controller.regenerate,
                ),
              if (phase == QrLoginPhase.networkError ||
                  phase == QrLoginPhase.offline)
                CmpButton(
                  key: const ValueKey<String>('p03-retry'),
                  label: copy.text('btn.retry'),
                  variant: CmpButtonVariant.primary,
                  onPressed: _retry,
                ),
            ],
          ),
          if (phase == QrLoginPhase.expired)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s2),
              child: CmpNote(text: copy.text('guide.qr_regen_note')),
            ),
          const SizedBox(height: AppSpacing.s2),
          CmpNote(text: copy.text('guide.qr_confirm_note')),
        ],
      ),
    );
  }
}
