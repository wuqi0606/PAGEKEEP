/// 登录页内探针：只读页面 URL、标题与 Cookie 名，判定登录态/验证码/未知。
///
/// 依据 #53 3.2「拦截口径」与 #35 P-04：
/// - 登录成功只认页内登录态（Cookie 注入 16 条成功），不认按钮点没点到；
/// - 验证码/滑块交用户在页内手动完成，不自动点击、不绕过；
/// - 收藏列表接口名未确认，界面不承诺「已接通收藏」。
///
/// 探针只使用 Cookie 名（不采集值），日志与界面都不落凭证原文。
library;

import '../../core/core.dart';
import 'models.dart';

/// 登录页内探针。
class LoginProbe {
  const LoginProbe._();

  /// 各平台代表登录态的 Cookie 名（小写比较；来自 #11 实测与平台公开口径）。
  static const Map<Platform, List<String>> authCookieNames =
      <Platform, List<String>>{
        Platform.bilibili: <String>['sessdata', 'bili_jct'],
        Platform.zhihu: <String>['z_c0', 'd_c0'],
        Platform.tieba: <String>['bduss'],
        Platform.xiaohongshu: <String>['web_session', 'a1'],
        Platform.xiaoheihe: <String>['mkey', 'heybox_id'],
      };

  /// 验证码/风控页标记（URL 或页面标题命中即视为需要人工验证）。
  static const List<String> captchaMarkers = <String>[
    'captcha',
    'verify',
    'challenge',
    '安全验证',
    '验证码',
    '滑块',
  ];

  /// 判定页内状态。
  ///
  /// [cookieNames] 只取名字，不取 Cookie 值；[url] 与 [pageTitle] 用于识别
  /// 验证码页。命中登录态 Cookie 即返回 [LoginProbeVerdict.loggedIn]。
  static LoginProbeVerdict inspect({
    required Platform platform,
    required Iterable<String> cookieNames,
    String? url,
    String? pageTitle,
  }) {
    final String page = '${url ?? ''} ${pageTitle ?? ''}'.toLowerCase();
    if (captchaMarkers.any(page.contains)) {
      return LoginProbeVerdict.captcha;
    }
    final Set<String> names = cookieNames
        .map((String name) => name.toLowerCase())
        .toSet();
    final List<String> wanted = authCookieNames[platform] ?? const <String>[];
    if (wanted.any(names.contains)) {
      return LoginProbeVerdict.loggedIn;
    }
    return LoginProbeVerdict.unknown;
  }

  /// 拦截失败判定：页面已加载、没检测到登录态、也不是验证码页，
  /// 超过 [threshold] 仍未读到登录态 → 按「拦截未命中」处理（页面可能改版）。
  static bool shouldReportInterceptFailure({
    required LoginProbeVerdict verdict,
    required bool pageLoaded,
    required Duration waited,
    Duration threshold = const Duration(seconds: 8),
  }) {
    return pageLoaded &&
        verdict == LoginProbeVerdict.unknown &&
        waited >= threshold;
  }
}
