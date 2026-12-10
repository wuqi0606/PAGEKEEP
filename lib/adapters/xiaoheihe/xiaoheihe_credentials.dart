/// 小黑盒凭证：只承载 cookie 原文，绝不落盘、不回显。
///
/// 与知乎/贴吧凭证同构：
/// - 只从环境变量或仓库外文件读取（见 `poc/scripts/xiaoheihe.mjs`），本类不做持久化；
/// - [toString] 只输出长度，日志里不会出现 cookie 值；
/// - 登录态判定需要 `heybox_id`（本人账号 ID，poc 第一节与 #11 实测口径）；
///   缺少时 [isUsable] 为 false。
class XhhCredentials {
  /// 创建凭证。
  XhhCredentials(this.cookie);

  /// 整段 cookie 原文。
  final String cookie;

  /// 取某个 cookie 键的值；没有返回空串。
  String valueOf(String key) => _valueOf(key);

  /// 本人账号 ID（heybox_id）；cookie 里没有时为空串。
  String get heyboxId => _valueOf('heybox_id');

  /// 至少要有 heybox_id 才能做「本人数据」判定（#11 实测口径）。
  bool get isUsable => heyboxId.isNotEmpty;

  String _valueOf(String key) {
    final RegExp pattern = RegExp('(?:^|;\\s*)${RegExp.escape(key)}=([^;]*)');
    final RegExpMatch? match = pattern.firstMatch(cookie);
    return match?.group(1) ?? '';
  }

  @override
  String toString() => 'XhhCredentials(len=${cookie.length})';
}
