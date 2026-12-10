/// 小黑盒适配器的领域模型（公开资料、动态条目、登录态、限流策略）。
library;

/// 公开用户资料（profile 接口 result.account_detail 的字段子集）。
class XhhProfile {
  /// 创建资料。
  const XhhProfile({
    required this.username,
    required this.userid,
    this.ipLocation,
    this.signature,
  });

  /// 昵称。
  final String username;

  /// 账号 ID。
  final int userid;

  /// IP 属地（如「IP: 湖北」）。
  final String? ipLocation;

  /// 签名。
  final String? signature;
}

/// 一条公开动态（moments 列表条目）。
///
/// 字段结构依据 arch 契约 normalize 段（title/create_at/linkid/share_url）；
/// 测试账号动态为空，条目级结构未在登录态实测（README 已标注）。
class XhhMoment {
  /// 创建条目。
  const XhhMoment({
    required this.linkId,
    required this.title,
    this.createAt,
    this.shareUrl,
    this.contentType,
  });

  /// 内容 ID。
  final String linkId;

  /// 标题。
  final String title;

  /// 创建时间（create_at，契约口径 exact）。
  final DateTime? createAt;

  /// 分享链接。
  final String? shareUrl;

  /// 内容类型。
  final String? contentType;
}

/// 登录态结果。
class LoginState {
  /// 创建登录态。
  const LoginState({required this.loggedIn, this.accountMasked});

  /// 是否已登录（判定口径见 XiaoheiheAdapter.checkLogin）。
  final bool loggedIn;

  /// 账号标识（已脱敏，只保留哈希后缀），未登录为 null。
  final String? accountMasked;
}

/// 限流参数（与 arch/adapter-contract.json 的 xiaoheihe.rateLimit 对齐）。
class RateLimitPolicy {
  /// 创建策略。
  const RateLimitPolicy({
    required this.batchSize,
    required this.intervalMs,
    required this.maxRetries,
    required this.backoff,
    required this.source,
    required this.verified,
  });

  /// 单批条数。
  final int batchSize;

  /// 请求间隔（毫秒）。
  final int intervalMs;

  /// 最大重试次数。
  final int maxRetries;

  /// 退避说明。
  final String backoff;

  /// 参数出处。
  final String source;

  /// 是否实测（false：单批 100 来自扩展实现 D4-A 级，间隔为统一建议值，未实测）。
  final bool verified;
}
