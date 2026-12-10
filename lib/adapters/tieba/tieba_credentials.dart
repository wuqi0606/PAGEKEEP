/// 贴吧凭证：只承载 cookie 原文，绝不落盘、不回显。
///
/// 与知乎凭证（lib/adapters/zhihu/zhihu_credentials.dart）同构：
/// - 只从环境变量或仓库外文件读取（见 `poc/scripts/tieba.mjs`），本类不做持久化；
/// - [toString] 只输出长度，日志里不会出现 cookie 值；
/// - 缺少必需键（BDUSS）时 [isUsable] 为 false，适配器返回 `notLoggedIn` 而不是发请求。
class TiebaCredentials {
  /// 创建凭证。
  TiebaCredentials(this.cookie);

  /// 整段 cookie 原文。
  final String cookie;

  /// 至少要有 BDUSS 才算可用（贴吧登录态主键；STOKEN 是辅助键，不作为判定依据）。
  bool get isUsable => _valueOf('BDUSS').isNotEmpty;

  /// 取某个 cookie 键的值；没有返回空串。
  String valueOf(String key) => _valueOf(key);

  String _valueOf(String key) {
    final RegExp pattern = RegExp('(?:^|;\\s*)${RegExp.escape(key)}=([^;]*)');
    final RegExpMatch? match = pattern.firstMatch(cookie);
    return match?.group(1) ?? '';
  }

  @override
  String toString() => 'TiebaCredentials(len=${cookie.length})';
}
