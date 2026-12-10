/// 知乎适配器的领域模型（收藏夹、登录态、限流策略）。
library;

/// 知乎收藏夹。
class ZhihuFolder {
  /// 创建收藏夹。
  const ZhihuFolder({
    required this.id,
    required this.title,
    required this.isPublic,
  });

  /// 收藏夹 ID（数字，按字符串保存，避免不同平台整型宽度差异）。
  final String id;

  /// 收藏夹标题。
  final String title;

  /// 是否公开。
  final bool isPublic;
}

/// 登录态结果。
class LoginState {
  /// 创建登录态。
  const LoginState({required this.loggedIn, this.accountMasked});

  /// 是否已登录。
  final bool loggedIn;

  /// 账号标识（已脱敏，只保留哈希后缀），未登录为 null。
  final String? accountMasked;
}

/// 限流参数（与 arch/adapter-contract.json 的 rateLimit 对齐）。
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

  /// 是否实测（知乎为 false）。
  final bool verified;
}
