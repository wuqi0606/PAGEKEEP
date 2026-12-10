/// P-04 WebView 登录页：内嵌平台登录页 + 登录态探针 + 失败回退。
///
/// 依据 #53 第 3 节：加载（进度条 + 加载文案）→ 验证码手动完成 → 成功自动
/// 关闭 → 拦截失败回退（重新打开 / 手机端登录一次）；离线单独一态。
/// 平台要求安全验证时只提示、不自动点击、不绕过；PC 端按 D2 默认假设
/// 不支持接入，展示禁用角标与原因（[LoginWebviewCapability]）。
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
import '../../ui/widgets/cmp_webview_container.dart';
import 'copy.dart';
import 'login_session.dart';
import 'models.dart';
import 'platform_map.dart';
import 'webview_adapter.dart';

/// P-04 WebView 登录页。
class P04WebviewLoginPage extends StatefulWidget {
  /// 创建 WebView 登录页。
  ///
  /// [capability] 决定是否支持接入（PC 禁用）；[adapter] 支持时用于渲染真实
  /// 内嵌浏览器（测试注入假实现）；[sessionBus] 记录登录成功与关闭后的待续
  /// 会话；[interceptTimeout] 为页内探针未命中的超时（判拦截失败）。
  const P04WebviewLoginPage({
    super.key,
    required this.copy,
    required this.platform,
    required this.url,
    required this.capability,
    this.adapter,
    this.sessionBus,
    this.offline = false,
    this.onClose,
    this.onLoggedIn,
    this.onFallbackPhoneLogin,
    this.onRetry,
    this.interceptTimeout = const Duration(seconds: 8),
    this.successCloseDelay = const Duration(seconds: 2),
  });

  /// 文案源。
  final LoginCopy copy;

  /// 登录平台。
  final Platform platform;

  /// 平台登录页地址。
  final String url;

  /// WebView 能力判定。
  final LoginWebviewCapability capability;

  /// 内嵌浏览器适配器（能力支持时必传）。
  final LoginWebviewAdapter? adapter;

  /// 登录状态总线（登录成功/关闭保留会话）。
  final LoginSessionBus? sessionBus;

  /// 是否离线。
  final bool offline;

  /// 用户关闭页面。
  final VoidCallback? onClose;

  /// 登录成功（读账号后回平台卡片）。
  final VoidCallback? onLoggedIn;

  /// 拦截失败回退：先用手机端登录一次。
  final VoidCallback? onFallbackPhoneLogin;

  /// 重新打开/离线重试。
  final VoidCallback? onRetry;

  /// 页内未检测到登录态的超时（判拦截失败）。
  final Duration interceptTimeout;

  /// 登录成功后停留时长（读账号约 2 秒）。
  final Duration successCloseDelay;

  @override
  State<P04WebviewLoginPage> createState() => _P04WebviewLoginPageState();
}

class _P04WebviewLoginPageState extends State<P04WebviewLoginPage> {
  late WebviewLoginPhase _phase;
  late final LoginWebviewCallbacks _callbacks;
  Timer? _interceptTimer;
  Timer? _successTimer;
  double? _progress;
  int _reloadToken = 0;
  String _lastFailure = '';

  @override
  void initState() {
    super.initState();
    _callbacks = LoginWebviewCallbacks(
      onLoading: _onLoading,
      onProgress: _onProgress,
      onProbe: _onProbe,
      onLoadFailed: _onLoadFailed,
    );
    _initPhase();
  }

  @override
  void didUpdateWidget(P04WebviewLoginPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.offline &&
        !widget.offline &&
        _phase == WebviewLoginPhase.offline) {
      setState(() {
        _phase = WebviewLoginPhase.loading;
        _progress = null;
        _reloadToken++;
      });
      _startInterceptTimer();
    }
  }

  @override
  void dispose() {
    _interceptTimer?.cancel();
    _successTimer?.cancel();
    super.dispose();
  }

  void _initPhase() {
    if (!widget.capability.supported) {
      _phase = WebviewLoginPhase.unsupported;
      return;
    }
    if (widget.offline) {
      _phase = WebviewLoginPhase.offline;
      return;
    }
    _phase = WebviewLoginPhase.loading;
    _startInterceptTimer();
  }

  void _startInterceptTimer() {
    _interceptTimer?.cancel();
    _interceptTimer = Timer(widget.interceptTimeout, () {
      if (!mounted) {
        return;
      }
      if (_phase == WebviewLoginPhase.loading ||
          _phase == WebviewLoginPhase.ready) {
        _enterInterceptFailed('timeout');
      }
    });
  }

  void _onLoading() {
    if (!mounted) {
      return;
    }
    setState(() {
      _phase = WebviewLoginPhase.loading;
      _progress = null;
    });
  }

  void _onProgress(double progress) {
    if (!mounted) {
      return;
    }
    setState(() {
      _progress = progress.clamp(0, 1);
    });
  }

  void _onProbe(LoginProbeVerdict verdict) {
    if (!mounted) {
      return;
    }
    switch (verdict) {
      case LoginProbeVerdict.loggedIn:
        _interceptTimer?.cancel();
        setState(() {
          _phase = WebviewLoginPhase.success;
          _progress = 1;
        });
        widget.sessionBus?.markConnected(widget.platform);
        _scheduleSuccessClose();
      case LoginProbeVerdict.captcha:
        _interceptTimer?.cancel();
        setState(() {
          _phase = WebviewLoginPhase.captcha;
          _progress = 1;
        });
      case LoginProbeVerdict.unknown:
        setState(() {
          _phase = WebviewLoginPhase.ready;
          _progress = 1;
        });
    }
  }

  void _onLoadFailed(String reason) {
    if (!mounted) {
      return;
    }
    _enterInterceptFailed(reason);
  }

  void _enterInterceptFailed(String reason) {
    _interceptTimer?.cancel();
    setState(() {
      _phase = WebviewLoginPhase.interceptFailed;
      _lastFailure = reason;
    });
  }

  /// 最近一次拦截失败原因（诊断，不进界面）。
  String get lastFailure => _lastFailure;

  void _scheduleSuccessClose() {
    _successTimer?.cancel();
    _successTimer = Timer(widget.successCloseDelay, () {
      widget.onLoggedIn?.call();
      widget.onClose?.call();
    });
  }

  void _handleClose() {
    _interceptTimer?.cancel();
    _successTimer?.cancel();
    if (_phase == WebviewLoginPhase.success) {
      widget.onClose?.call();
      return;
    }
    widget.sessionBus?.keepSession(widget.platform, widget.url);
    if (mounted) {
      setState(() {
        _phase = WebviewLoginPhase.closed;
      });
    }
    widget.onClose?.call();
  }

  void _reopen() {
    _successTimer?.cancel();
    setState(() {
      _phase = widget.offline
          ? WebviewLoginPhase.offline
          : WebviewLoginPhase.loading;
      _progress = null;
      _reloadToken++;
    });
    if (!widget.offline) {
      _startInterceptTimer();
    }
    widget.onRetry?.call();
  }

  void _fallbackPhoneLogin() {
    widget.onFallbackPhoneLogin?.call();
  }

  Widget? _adapterView() {
    final LoginWebviewAdapter? adapter = widget.adapter;
    if (adapter == null || !widget.capability.supported) {
      return null;
    }
    return KeyedSubtree(
      key: ValueKey<int>(_reloadToken),
      child: ClipRect(
        child: SizedBox(
          height: 420,
          child: adapter.buildView(
            context: context,
            platform: widget.platform,
            url: Uri.parse(widget.url),
            callbacks: _callbacks,
          ),
        ),
      ),
    );
  }

  CmpWebviewState _containerState() {
    switch (_phase) {
      case WebviewLoginPhase.loading:
        return CmpWebviewState.loading;
      case WebviewLoginPhase.ready:
      case WebviewLoginPhase.captcha:
      case WebviewLoginPhase.success:
      case WebviewLoginPhase.closed:
        return CmpWebviewState.ready;
      case WebviewLoginPhase.interceptFailed:
        return CmpWebviewState.failed;
      case WebviewLoginPhase.offline:
        return CmpWebviewState.offline;
      case WebviewLoginPhase.unsupported:
        return CmpWebviewState.failed;
    }
  }

  @override
  Widget build(BuildContext context) {
    final LoginCopy copy = widget.copy;
    final CmpPalette palette = cmpPaletteOf(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                copy.text('status.webview_login'),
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
                key: const ValueKey<String>('p04-close'),
                icon: const Icon(Icons.close),
                color: palette.muted,
                onPressed: _handleClose,
              ),
            ],
          ),
          ..._banners(),
          const SizedBox(height: AppSpacing.s3),
          _body(),
          const SizedBox(height: AppSpacing.s3),
          ..._notes(),
        ],
      ),
    );
  }

  List<Widget> _banners() {
    final LoginCopy copy = widget.copy;
    switch (_phase) {
      case WebviewLoginPhase.unsupported:
        return <Widget>[
          CmpBanner(
            tone: CmpBannerTone.warn,
            message: copy.text(widget.capability.reasonKey!),
            actionLabel: copy.text(widget.capability.badgeKey!),
            onAction: null,
          ),
        ];
      case WebviewLoginPhase.offline:
        return <Widget>[
          CmpBanner(
            tone: CmpBannerTone.warn,
            message: copy.text('offline.webview'),
          ),
        ];
      case WebviewLoginPhase.loading:
        return <Widget>[
          CmpBanner(
            tone: CmpBannerTone.info,
            message: copy.text('guide.webview_loading'),
          ),
        ];
      case WebviewLoginPhase.ready:
        return <Widget>[
          if (widget.platform == Platform.xiaohongshu)
            CmpBanner(
              tone: CmpBannerTone.info,
              message: copy.text('guide.xhs_note'),
            ),
        ];
      case WebviewLoginPhase.captcha:
        return <Widget>[
          CmpBanner(
            tone: CmpBannerTone.warn,
            message: copy.text('fail.captcha_manual'),
          ),
        ];
      case WebviewLoginPhase.success:
        return <Widget>[
          CmpBanner(
            tone: CmpBannerTone.success,
            message: copy.text('status.login_success'),
          ),
        ];
      case WebviewLoginPhase.interceptFailed:
        return <Widget>[
          CmpBanner(
            tone: CmpBannerTone.error,
            message: copy.text('fail.intercept'),
          ),
        ];
      case WebviewLoginPhase.closed:
        return <Widget>[
          CmpBanner(
            tone: CmpBannerTone.info,
            message: copy.text('guide.webview_keep_session'),
          ),
        ];
    }
  }

  Widget _body() {
    final LoginCopy copy = widget.copy;
    if (_phase == WebviewLoginPhase.unsupported) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          CmpNote(text: copy.text(widget.capability.pendingNoteKey!)),
          const SizedBox(height: AppSpacing.s2),
          CmpButton(label: copy.text('btn.reopen'), onPressed: null),
        ],
      );
    }
    if (_phase == WebviewLoginPhase.offline) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          CmpWebviewContainer(
            state: CmpWebviewState.offline,
            loadingLabel: copy.text('guide.webview_loading'),
            offlineLabel: copy.text('offline.webview'),
          ),
          const SizedBox(height: AppSpacing.s2),
          CmpButton(
            label: copy.text('btn.retry'),
            variant: CmpButtonVariant.primary,
            onPressed: _reopen,
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        CmpWebviewContainer(
          state: _containerState(),
          loadingLabel: copy.text('guide.webview_loading'),
          progressValue: _phase == WebviewLoginPhase.loading ? _progress : null,
          failedLabel: copy.text('fail.intercept'),
          retryLabel: copy.text('btn.reopen'),
          onRetry: _reopen,
          child: _adapterView(),
        ),
        if (_phase == WebviewLoginPhase.interceptFailed)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.s3),
            child: Wrap(
              spacing: AppSpacing.s2,
              runSpacing: AppSpacing.s2,
              children: <Widget>[
                CmpButton(
                  key: const ValueKey<String>('p04-reopen'),
                  label: copy.text('btn.reopen'),
                  variant: CmpButtonVariant.primary,
                  onPressed: _reopen,
                ),
                CmpButton(
                  key: const ValueKey<String>('p04-phone-login'),
                  label: copy.text('btn.phone_login'),
                  variant: CmpButtonVariant.ghost,
                  onPressed: _fallbackPhoneLogin,
                ),
              ],
            ),
          ),
      ],
    );
  }

  List<Widget> _notes() {
    final LoginCopy copy = widget.copy;
    final List<Widget> notes = <Widget>[
      CmpNote(text: copy.text('guide.intercept_note')),
    ];
    switch (_phase) {
      case WebviewLoginPhase.captcha:
        notes.add(CmpNote(text: copy.text('guide.captcha_no_bypass')));
      case WebviewLoginPhase.success:
        notes.add(CmpNote(text: copy.text('guide.webview_success_note')));
      case WebviewLoginPhase.closed:
        notes.add(CmpNote(text: copy.text('guide.webview_keep_session')));
      case WebviewLoginPhase.ready:
      case WebviewLoginPhase.loading:
      case WebviewLoginPhase.interceptFailed:
      case WebviewLoginPhase.offline:
      case WebviewLoginPhase.unsupported:
        break;
    }
    return notes;
  }
}
