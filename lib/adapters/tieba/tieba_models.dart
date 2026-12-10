/// 贴吧适配器的领域模型（我喜欢的吧、登录态、限流策略）。
library;

/// 「我喜欢的吧」列表里的一条。
class TiebaLikedForum {
  /// 创建一条。
  const TiebaLikedForum({
    required this.name,
    required this.forumId,
    this.userLevel,
    this.detailUrl,
  });

  /// 吧名（如「原神」）。
  final String name;

  /// 吧的数字 ID（fid）。HTML 页面解析不到时为 -1。
  final int forumId;

  /// 在本吧的等级。HTML 页面解析不到时为 null。
  final int? userLevel;

  /// 吧主页链接（规范化后的绝对地址）。
  final String? detailUrl;
}

/// 登录态结果。
class LoginState {
  /// 创建登录态。
  const LoginState({
    required this.loggedIn,
    this.accountMasked,
    this.tbsAvailable = false,
  });

  /// 是否已登录。判定口径见 [TiebaAdapter.checkLogin]。
  final bool loggedIn;

  /// 账号标识（已脱敏，只保留哈希后缀），未登录为 null。
  final String? accountMasked;

  /// 响应是否下发了 tbs（写操作需要）。
  ///
  /// 仅作信息展示：**「下发了 tbs」不代表已登录**（匿名请求也会下发），
  /// 登录判定只看 [loggedIn]，口径来自 poc/records/03-tieba.md 第一节与第八节。
  final bool tbsAvailable;
}

/// 限流参数（与 arch/adapter-contract.json 的 tieba.rateLimit 对齐）。
class RateLimitPolicy {
  /// 创建策略。
  const RateLimitPolicy({
    required this.batchSize,
    required this.intervalMs,
    required this.maxRetries,
    required this.source,
    required this.verified,
  });

  /// 单批条数。
  final int batchSize;

  /// 请求间隔（毫秒）。
  final int intervalMs;

  /// 最大重试次数。
  final int maxRetries;

  /// 参数出处。
  final String source;

  /// 是否实测（贴吧为 false，来自研究建议值）。
  final bool verified;
}
