/// 知乎凭证：只承载 cookie 原文，绝不落盘、不回显。
library;

/// 知乎登录态凭证。
///
/// 约定：
/// - 只从环境变量或仓库外文件读取（见 `poc/scripts/zhihu.mjs`），本类不做持久化；
/// - [toString] 只输出长度，日志里不会出现 cookie 值；
/// - 缺少必需键时 [isUsable] 为 false，适配器返回 `notLoggedIn` 而不是发请求。
class ZhihuCredentials {
  /// 创建凭证。
  ZhihuCredentials(this.cookie);

  /// 整段 cookie 原文。
  final String cookie;

  /// 至少要有 z_c0 才算可用（知乎登录态主键）。
  bool get isUsable => _valueOf('z_c0').isNotEmpty;

  /// 取某个 cookie 键的值；没有返回空串。
  String valueOf(String key) => _valueOf(key);

  String _valueOf(String key) {
    final RegExp pattern = RegExp('(?:^|;\\s*)${RegExp.escape(key)}=([^;]*)');
    final RegExpMatch? match = pattern.firstMatch(cookie);
    return match?.group(1) ?? '';
  }

  @override
  String toString() => 'ZhihuCredentials(len=${cookie.length})';
}
