import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:bookmarkhub_android/data/platform/adapters.dart';
import 'package:bookmarkhub_android/api.dart';
import 'package:bookmarkhub_android/core/http_transport.dart';
import 'package:bookmarkhub_android/login_webview.dart';
import 'package:bookmarkhub_android/storage.dart';
import 'package:bookmarkhub_android/ui/theme/app_theme.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/widgets/cmp.dart';
import 'package:bookmarkhub_android/ui/strings.dart';

/// 登录页可选的平台：每个平台自己的必需 Cookie 字段（#138 §4.3 / §4.4）。
class LoginPlatform {
  const LoginPlatform({
    required this.platform,
    required this.label,
    required this.requiredCookieKeys,
    required this.hint,
  });

  final String platform;
  final String label;
  final List<String> requiredCookieKeys;

  /// 登录方式提示。
  final String hint;
}

/// 本轮已接采集适配器的两个平台。
const List<LoginPlatform> loginPlatforms = <LoginPlatform>[
  LoginPlatform(
    platform: platformBilibili,
    label: platformBilibiliLabel,
    requiredCookieKeys: <String>['SESSDATA'],
    hint: loginWebHintText,
  ),
  LoginPlatform(
    platform: platformZhihu,
    label: platformZhihuLabel,
    requiredCookieKeys: <String>['z_c0'],
    hint: loginWebHintText,
  ),
  LoginPlatform(
    platform: platformXiaoheihe,
    label: platformXiaoheiheLabel,
    requiredCookieKeys: <String>['heybox_id'],
    hint: loginWebHintText,
  ),
];

/// 通过应用内页面完成登录并返回 Cookie 头的函数；测试可注入假实现。
typedef LoginWebLoginOpener = Future<String?> Function(
  BuildContext context,
  LoginPlatform platform,
);

/// 启动页：冷启动读凭证、探活期间显示，避免长时间空白。
class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CircularProgressIndicator(),
            SizedBox(height: AppSpacing.s4),
            Text(navInbox),
          ],
        ),
      ),
    );
  }
}

/// 登录页：选平台 → 应用内登录页完成登录 → 校验凭证 → 进外壳。
class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    required this.storage,
    required this.client,
    this.onLoggedIn,
    this.initialError,
    this.hadSavedCredential = false,
    this.transport,
    this.webLoginOpener,
  });

  final AccountStorage storage;
  final ApiClient client;
  final VoidCallback? onLoggedIn;

  /// 启动分流带上来的失败提示（已过期 / 被风控 / 网络失败）。
  final String? initialError;

  /// 启动时是否存在保存过的凭证：为 true 时「未登录」响应按「已过期」提示。
  final bool hadSavedCredential;

  /// 知乎登录态校验用的取数实现；测试可注入假实现。
  final HttpTransport? transport;

  /// 应用内登录页入口；默认打开内嵌 WebView，测试可注入假实现。
  final LoginWebLoginOpener? webLoginOpener;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool _checking = false;
  bool _opening = false;
  bool _hadSuccess = false;
  String? _error;
  LoginPlatform _platform = loginPlatforms.first;

  @override
  void initState() {
    super.initState();
    _error = widget.initialError;
  }

  /// 登录态校验：B站走已有客户端，知乎与小黑盒走各自适配器。
  Future<LoginStatus> _probe(String cookie) async {
    if (_platform.platform == platformBilibili) {
      final ProbeResult result = await widget.client.probe();
      switch (result.kind) {
        case ProbeKind.valid:
          return LoginStatus.valid;
        case ProbeKind.notLoggedIn:
          return LoginStatus.notLoggedIn;
        case ProbeKind.riskControl:
          return LoginStatus.riskControl;
        case ProbeKind.networkError:
          return LoginStatus.networkError;
      }
    }
    final HttpTransport transport =
        widget.transport ?? const RealHttpTransport();
    if (_platform.platform == platformXiaoheihe) {
      return XiaoheiheAdapter(transport: transport, cookie: cookie)
          .checkLogin();
    }
    final ZhihuAdapter adapter = ZhihuAdapter(
      transport: transport,
      cookie: cookie,
    );
    return adapter.checkLogin();
  }

  /// 凭证写进应用自己的凭证存储（按平台分区）。
  Future<void> _saveCredential(String cookie) async {
    if (_platform.platform == platformBilibili) {
      await widget.storage
          .save(SavedAccount(cookie: cookie, displayName: '已登录'));
      return;
    }
    await widget.storage.saveCookie(_platform.platform, cookie);
    await widget.storage.saveDisplayName(_platform.platform, '已登录');
  }

  Future<void> _startWebLogin() async {
    if (_checking || _opening) return;
    final LoginPlatform target = _platform;
    setState(() {
      _opening = true;
      _error = null;
    });
    String? cookie;
    try {
      cookie = widget.webLoginOpener != null
          ? await widget.webLoginOpener!(context, target)
          : await openLoginWebView(
              context,
              platform: target.platform,
              label: target.label,
            );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _opening = false;
        _error = loginWebFailedText;
      });
      return;
    }
    if (!mounted) return;
    setState(() => _opening = false);
    final String raw = cookie?.trim() ?? '';
    if (raw.isEmpty) return;
    await _submit(raw);
  }

  Future<void> _submit(String raw) async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _error = null;
    });
    // B 站客户端后续拉收藏夹要带着这个 Cookie。
    if (_platform.platform == platformBilibili) {
      widget.client.setCookie(raw);
    }
    final LoginStatus status = await _probe(raw);
    if (!mounted) return;
    if (status == LoginStatus.valid) {
      _hadSuccess = true;
      await _saveCredential(raw);
      await clearLoginWebViewCookies();
      if (!mounted) return;
      setState(() => _checking = false);
      widget.onLoggedIn?.call();
      return;
    }
    setState(() {
      _checking = false;
      _error = _failureMessage(status);
    });
  }

  String _failureMessage(LoginStatus status) {
    final String label = _platform.label;
    switch (status) {
      case LoginStatus.notLoggedIn:
        return (_hadSuccess || widget.hadSavedCredential)
            ? loginMessageExpiredFor(label)
            : loginMessageNotLoggedInFor(label);
      case LoginStatus.riskControl:
        return loginMessageRiskControlFor(label);
      case LoginStatus.networkError:
        return loginMessageNetworkFor(label);
      case LoginStatus.valid:
        return '';
    }
  }

  Widget _buildPlatformPicker() {
    return Wrap(
      spacing: AppSpacing.s2,
      runSpacing: AppSpacing.s2,
      children: loginPlatforms.map((LoginPlatform option) {
        return ChoiceChip(
          label: Text(option.label),
          selected: option.platform == _platform.platform,
          onSelected: (_checking || _opening)
              ? null
              : (bool selected) {
                  if (!selected) return;
                  setState(() {
                    _platform = option;
                    _error = null;
                  });
                },
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    final bool busy = _checking || _opening;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.s5),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: CmpLogoMark(size: 44),
                  ),
                  const SizedBox(height: AppSpacing.s3),
                  Text(
                    appName,
                    style: TextStyle(
                      fontSize: AppTextSize.title,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      color: p.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    loginLoginPlatform
                        .replaceAll('{label}', _platform.label),
                    style: TextStyle(
                      fontSize: AppTextSize.bodySm,
                      color: p.muted,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s5),
                  CmpSurface(
                    padding: const EdgeInsets.all(AppSpacing.s4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _buildPlatformPicker(),
                        const SizedBox(height: AppSpacing.s3),
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.s3),
                          decoration: BoxDecoration(
                            color: p.surface2,
                            borderRadius: BorderRadius.circular(AppRadius.xl),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Icon(Icons.lightbulb_outline_rounded,
                                  size: 16, color: p.muted),
                              const SizedBox(width: AppSpacing.s2),
                              Expanded(
                                child: Text(
                                  _platform.hint,
                                  style: TextStyle(
                                    fontSize: AppTextSize.sm,
                                    height: 1.5,
                                    color: p.muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_error != null) ...<Widget>[
                          const SizedBox(height: AppSpacing.s3),
                          CmpBanner(
                            message: _error!,
                            tone: CmpTone.danger,
                            icon: Icons.error_outline,
                          ),
                        ],
                        const SizedBox(height: AppSpacing.s4),
                        SizedBox(
                          height: 48,
                          child: FilledButton(
                            key: const ValueKey<String>('login-web-button'),
                            onPressed: busy ? null : _startWebLogin,
                            child: busy
                                ? Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.s2),
                                      Text(
                                        _checking
                                            ? statusValidating
                                            : loginWebOpeningText,
                                      ),
                                    ],
                                  )
                                : const Text(loginOpenWebView),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s3),
                        Text(
                          loginPrivacyNote,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: AppTextSize.xs,
                            color: p.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
