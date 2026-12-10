/// 小红书凭证：只承载 cookie 原文，绝不落盘、不回显。
///
/// 与知乎/贴吧凭证同构：
/// - 只从环境变量或仓库外文件读取（见 `poc/xiaohongshu-webview/run-cdp.mjs` 的
///   `XHS_COOKIE` 注入路径），本类不做持久化；
/// - [toString] 只输出长度，日志里不会出现 cookie 值；
/// - 缺少必需键（`web_session`）时 [isUsable] 为 false，适配器返回
///   `notLoggedIn` 而不是发请求。
class XhsCredentials {
  /// 创建凭证。
  XhsCredentials(this.cookie);

  /// 整段 cookie 原文。
  final String cookie;

  /// 至少要有 `web_session` 才算可用（arch 契约 xiaohongshu.login.credentialKeys）。
  ///
  /// 注意：有 web_session 不等于已确认登录——确认登录要靠页面内
  /// `window.__INITIAL_STATE__.user.loggedIn`（poc/records/04-xiaohongshu.md 第八节实测口径）。
  bool get isUsable => _valueOf('web_session').isNotEmpty;

  /// 取某个 cookie 键的值；没有返回空串。
  String valueOf(String key) => _valueOf(key);

  String _valueOf(String key) {
    final RegExp pattern = RegExp('(?:^|;\\s*)${RegExp.escape(key)}=([^;]*)');
    final RegExpMatch? match = pattern.firstMatch(cookie);
    return match?.group(1) ?? '';
  }

  @override
  String toString() => 'XhsCredentials(len=${cookie.length})';
}
