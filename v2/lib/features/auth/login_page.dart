import 'dart:async';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/domain/auth/account_session.dart';
import 'package:bookmarkhub_android/domain/platform/platform.dart';
import 'package:bookmarkhub_android/features/auth/login_webview.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_common.dart';
import 'package:bookmarkhub_android/ui/strings.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_icons.dart';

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

/// 本轮已接采集适配器的平台。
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
    platform: platformXiaohongshu,
    label: platformXiaohongshuLabel,
    requiredCookieKeys: <String>['web_session'],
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
typedef LoginWebLoginOpener =
    Future<String?> Function(BuildContext context, LoginPlatform platform);

/// 启动页：冷启动读凭证、探活期间显示，避免长时间空白。
class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const V2Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ProgressRing(),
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
    required this.session,
    this.onLoggedIn,
    this.initialError,
    this.hadSavedCredential = false,
    this.webLoginOpener,
  });

  /// 账号会话：登录探活与凭证保存的唯一入口（平台差异由平台注册表处理）。
  final AccountSession session;
  final VoidCallback? onLoggedIn;

  /// 启动分流带上来的失败提示（已过期 / 被风控 / 网络失败）。
  final String? initialError;

  /// 启动时是否存在保存过的凭证：为 true 时「未登录」响应按「已过期」提示。
  final bool hadSavedCredential;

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
    final LoginStatus status = await widget.session.submitLogin(
      _platform.platform,
      raw,
    );
    if (!mounted) return;
    if (status == LoginStatus.valid) {
      _hadSuccess = true;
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
        return ToggleButton(
          checked: option.platform == _platform.platform,
          onChanged: (_checking || _opening)
              ? null
              : (bool selected) {
                  if (!selected) return;
                  setState(() {
                    _platform = option;
                    _error = null;
                  });
                },
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (v2PlatformAsset(option.platform, option.label)
                  case final String asset) ...<Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Image.asset(
                    asset,
                    width: 16,
                    height: 16,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Text(option.label),
            ],
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    final bool busy = _checking || _opening;
    return ensureFluentTheme(
      context,
      V2Scaffold(
        backgroundColor: p.bg,
        appBar: Navigator.of(context).canPop()
            ? V2AppBar(
                backgroundColor: p.bg,
                title: const Text(settingsAddPlatformLogin),
              )
            : null,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Align(
                      alignment: Alignment.center,
                      child: V2Logo(size: 52),
                    ),
                    const SizedBox(height: AppSpacing.s4),
                    Text(
                      appName,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: p.text,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      loginLoginPlatform.replaceAll('{label}', _platform.label),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: AppTextSize.bodySm,
                        color: p.muted,
                      ),
                    ),
                    const SizedBox(height: 24),
                    V2Card(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _buildPlatformPicker(),
                          const SizedBox(height: AppSpacing.s3),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: p.surfaceAlt,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: p.border),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Icon(
                                  V2Icons.lightbulb,
                                  size: 16,
                                  color: p.muted,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _platform.hint,
                                    style: TextStyle(
                                      fontSize: AppTextSize.sm,
                                      height: 1.5,
                                      color: p.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_error != null) ...<Widget>[
                            const SizedBox(height: AppSpacing.s3),
                            V2Banner(
                              message: _error!,
                              tone: V2Tone.danger,
                              icon: V2Icons.errorBadge,
                            ),
                          ],
                          const SizedBox(height: AppSpacing.s4),
                          SizedBox(
                            height: 46,
                            child: FilledButton(
                              key: const ValueKey<String>('login-web-button'),
                              style: v2ButtonStyle(
                                background: p.primary,
                                foreground: const Color(0xFFFFFFFF),
                                radius: BorderRadius.circular(10),
                              ),
                              onPressed: busy ? null : _startWebLogin,
                              child: busy
                                  ? Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: ProgressRing(
                                            strokeWidth: 2,
                                            activeColor: Colors.white,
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
                          const SizedBox(height: 12),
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
      ),
    );
  }
}
