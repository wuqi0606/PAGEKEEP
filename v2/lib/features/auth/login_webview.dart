/// 应用内 WebView 登录：打开平台官方登录页，用户手动完成登录后读取 Cookie。
///
/// Windows 走 WebView2（flutter_inappwebview_windows），Android 走系统 WebView；
/// 页面只负责展示官方登录页并取凭证，不自动点击、不绕过验证码。
library;

import 'dart:async';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_common.dart';

import 'package:bookmarkhub_android/domain/platform/platform.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_icons.dart';

/// 登录页顶部加载提示。
const String loginWebLoadingText = '正在加载登录页面…';

/// 登录页底部说明。
const String loginWebHintText = '在页面内扫码或输入账号完成登录，成功后会自动返回。';

/// 登录页加载失败。
const String loginWebFailedText = '登录页面加载失败，请检查网络后重试。';

/// 登录页加载失败后的重试按钮。
const String loginWebRetryText = '重新加载';

/// 已检测到登录态、正在返回应用。
const String loginWebDetectedText = '已检测到登录，正在返回…';

/// 登录页关闭按钮提示。
const String loginWebCloseText = '关闭';

/// 小红书页面内登录态探针：优先读页面自身的 user.loggedIn 与 userInfo.userId；
/// SPA 登录后页面状态可能未重新注入，再读取左侧栏「我」的本人入口链接。
/// 不从正文里的任意用户链接推断，避免推荐作者被误判为当前账号。
const String _xiaohongshuPageLoginProbeScript = r'''
(function () {
  try {
    var href = String(location.href || '');
    if (/\/login/i.test(href)) return '';
    var s = window.__INITIAL_STATE__ || {};
    var u = s.user || {};
    var info = u.userInfo || u.user_info || {};
    var userId = String(info.userId || info.user_id || info.id || '');
    if (u.loggedIn !== false && userId) return userId;
    var a = document.querySelector('.side-bar a[href*="/user/profile/"]');
    if (a) {
      var m = String(a.getAttribute('href') || '').match(/\/user\/profile\/([0-9a-zA-Z]+)/);
      if (m) return m[1];
    }
    return '';
  } catch (e) {
    return '';
  }
})()
''';

/// 平台官方登录页地址。
const Map<String, String> loginWebUrls = <String, String>{
  platformBilibili: 'https://passport.bilibili.com/login',
  platformZhihu: 'https://www.zhihu.com/signin',
  platformXiaoheihe: 'https://login.xiaoheihe.cn/',
  platformXiaohongshu: 'https://www.xiaohongshu.com/login',
};

/// 读取 Cookie 时查询的域名（按平台）。
const Map<String, List<String>> loginWebCookieHosts = <String, List<String>>{
  platformBilibili: <String>[
    'https://www.bilibili.com',
    'https://passport.bilibili.com',
  ],
  platformZhihu: <String>['https://www.zhihu.com'],
  platformXiaoheihe: <String>[
    'https://www.xiaoheihe.cn',
    'https://login.xiaoheihe.cn',
    'https://api.xiaoheihe.cn',
  ],
  platformXiaohongshu: <String>[
    'https://www.xiaohongshu.com',
    'https://edith.xiaohongshu.com',
  ],
};

/// 判定登录成功所需的 Cookie 名（小写比较）。
const Map<String, List<String>> loginWebAuthCookies = <String, List<String>>{
  platformBilibili: <String>['sessdata'],
  platformZhihu: <String>['z_c0'],
  platformXiaoheihe: <String>['heybox_id', 'user_heybox_id'],
  platformXiaohongshu: <String>['web_session'],
};

/// 需要同时满足的 Cookie 组（组内任一命中即可，组间必须全部满足）。
///
/// 小黑盒登录成功会同时落下账号 ID 与登录令牌；只检测账号 ID 会在页面尚未完成
/// 跳转时过早截获。其它平台未登记时沿用 [loginWebAuthCookies] 的任一口径。
const Map<String, List<List<String>>> loginWebAuthCookieGroups =
    <String, List<List<String>>>{
      platformXiaoheihe: <List<String>>[
        <String>['heybox_id', 'user_heybox_id'],
        <String>['user_pkey', 'pkey', 'x_xhh_tokenid'],
      ],
      platformXiaohongshu: <List<String>>[
        <String>['web_session'],
        <String>['a1'],
      ],
    };

/// Cookie 列表 → `name=value; name=value` 请求头；同名保留最后一个。
String buildCookieHeader(Iterable<Cookie> cookies) {
  final Map<String, String> byName = <String, String>{};
  for (final Cookie cookie in cookies) {
    final String name = cookie.name;
    final String value = cookie.value == null ? '' : '${cookie.value}';
    if (name.isEmpty || value.isEmpty) continue;
    byName[name] = value;
  }
  return byName.entries
      .map((MapEntry<String, String> e) => '${e.key}=${e.value}')
      .join('; ');
}

/// 是否已经拿到该平台的登录态 Cookie（只读 Cookie 名，不看值）。
bool hasLoginAuthCookie(String platform, Iterable<Cookie> cookies) {
  final Set<String> names = cookies
      .map((Cookie cookie) => cookie.name.toLowerCase())
      .toSet();
  final List<List<String>>? groups = loginWebAuthCookieGroups[platform];
  if (groups != null) {
    return groups.every(
      (List<String> group) =>
          group.map((String name) => name.toLowerCase()).any(names.contains),
    );
  }
  final Set<String> wanted = (loginWebAuthCookies[platform] ?? const <String>[])
      .map((String name) => name.toLowerCase())
      .toSet();
  if (wanted.isEmpty) return false;
  return wanted.any(names.contains);
}

/// 清除应用内 WebView 的 Cookie（捕获成功后与退出登录时调用）。
///
/// 插件在测试环境没有实现时会抛异常，这里忽略，不影响业务测试。
Future<void> clearLoginWebViewCookies() async {
  try {
    await CookieManager.instance().deleteAllCookies();
  } catch (_) {
    // 没有 WebView 环境（单测/不支持的平台）时无需清理。
  }
}

/// 打开应用内登录页，返回捕获到的 Cookie 头；用户直接关闭时返回 null。
Future<String?> openLoginWebView(
  BuildContext context, {
  required String platform,
  required String label,
}) {
  return Navigator.of(context).push<String>(
    FluentPageRoute<String>(
      builder: (BuildContext context) =>
          LoginWebViewPage(platform: platform, label: label),
    ),
  );
}

/// 内嵌官方登录页的页面。
class LoginWebViewPage extends StatefulWidget {
  const LoginWebViewPage({
    super.key,
    required this.platform,
    required this.label,
  });

  final String platform;
  final String label;

  @override
  State<LoginWebViewPage> createState() => _LoginWebViewPageState();
}

class _LoginWebViewPageState extends State<LoginWebViewPage> {
  Timer? _poll;
  bool _loading = true;
  bool _failed = false;
  bool _capturing = false;
  bool _probing = false;
  int _reloadKey = 0;
  InAppWebViewController? _controller;

  @override
  void initState() {
    super.initState();
    _poll = Timer.periodic(
      const Duration(milliseconds: 800),
      (_) => _checkCookies(),
    );
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<List<Cookie>> _readCookies() async {
    final Map<String, Cookie> byName = <String, Cookie>{};
    final List<String> hosts =
        loginWebCookieHosts[widget.platform] ?? const <String>[];
    for (final String host in hosts) {
      try {
        final List<Cookie> list = await CookieManager.instance().getCookies(
          url: WebUri(host),
        );
        for (final Cookie cookie in list) {
          byName[cookie.name] = cookie;
        }
      } catch (_) {
        // 某个域名读不到时继续尝试下一个域名。
      }
    }
    return byName.values.toList();
  }

  /// 小红书页面自身确认已登录：避免把登录页跳转中生成的游客 Cookie 误判成登录成功。
  Future<bool> _isXiaohongshuPageLoggedIn() async {
    if (widget.platform != platformXiaohongshu) return true;
    final InAppWebViewController? controller = _controller;
    if (controller == null) return false;
    try {
      final Object? result = await controller.evaluateJavascript(
        source: _xiaohongshuPageLoginProbeScript,
      );
      final String text = '${result ?? ''}'
          .replaceAll('"', '')
          .trim()
          .toLowerCase();
      return text.isNotEmpty &&
          text != '0' &&
          text != 'false' &&
          text != 'null' &&
          text != 'undefined';
    } catch (_) {
      return false;
    }
  }

  Future<void> _checkCookies() async {
    if (_capturing || _probing || !mounted) return;
    _probing = true;
    try {
      final List<Cookie> cookies = await _readCookies();
      if (!mounted || _capturing) return;
      if (!hasLoginAuthCookie(widget.platform, cookies)) return;
      final String header = buildCookieHeader(cookies);
      if (header.isEmpty) return;
      if (!await _isXiaohongshuPageLoggedIn()) return;
      if (!mounted || _capturing) return;
      _capturing = true;
      _poll?.cancel();
      if (mounted) setState(() {});
      await clearLoginWebViewCookies();
      if (!mounted) return;
      Navigator.of(context).pop(header);
    } finally {
      _probing = false;
    }
  }

  void _reload() {
    setState(() {
      _failed = false;
      _loading = true;
      _reloadKey++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final String? url = loginWebUrls[widget.platform];
    return V2Scaffold(
      appBar: V2AppBar(
        title: Text(widget.label),
        leading: IconButton(
          icon: const Icon(V2Icons.cancel, semanticLabel: loginWebCloseText),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: Column(
        children: <Widget>[
          if (_capturing || _loading) const ProgressBar(strokeWidth: 2),
          if (_capturing)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s4,
                vertical: AppSpacing.s2,
              ),
              child: Text(
                loginWebDetectedText,
                style: TextStyle(
                  fontSize: AppTextSize.bodySm,
                  color: V2Palette.of(context).primary,
                ),
              ),
            ),
          Expanded(
            child: _failed || url == null
                ? V2EmptyState(
                    icon: V2Icons.localeLanguage,
                    title: loginWebFailedText,
                    primary: FilledButton(
                      onPressed: _reload,
                      child: const Text(loginWebRetryText),
                    ),
                  )
                : InAppWebView(
                    key: ValueKey<String>('login-webview-$_reloadKey'),
                    initialUrlRequest: URLRequest(url: WebUri(url)),
                    initialSettings: InAppWebViewSettings(
                      javaScriptEnabled: true,
                      mediaPlaybackRequiresUserGesture: true,
                    ),
                    onWebViewCreated: (InAppWebViewController controller) {
                      _controller = controller;
                    },
                    onLoadStart:
                        (InAppWebViewController controller, WebUri? uri) {
                          if (!mounted) return;
                          setState(() {
                            _loading = true;
                            _failed = false;
                          });
                        },
                    onLoadStop:
                        (InAppWebViewController controller, WebUri? uri) async {
                          if (!mounted) return;
                          setState(() => _loading = false);
                          await _checkCookies();
                        },
                    onUpdateVisitedHistory:
                        (
                          InAppWebViewController controller,
                          WebUri? uri,
                          bool? isReload,
                        ) {
                          _checkCookies();
                        },
                    onReceivedError:
                        (
                          InAppWebViewController controller,
                          WebResourceRequest request,
                          WebResourceError error,
                        ) {
                          if (!mounted) return;
                          if (request.isForMainFrame == true) {
                            setState(() {
                              _loading = false;
                              _failed = true;
                            });
                          }
                        },
                  ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s4,
              vertical: AppSpacing.s2,
            ),
            child: Text(
              loginWebHintText,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: AppTextSize.sm,
                color: V2Palette.of(context).muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
