/// 小红书适配器的领域模型（拦截报文条目、登录态、限流策略）。
library;

/// 拦截报文里解析出的一条笔记（与 poc 拦截器 pickNotes 的输出字段对齐）。
///
/// 这是「截获报文 → 统一结构」的中间层；转 [Item] 由适配器的 normalize 负责。
class XhsNote {
  /// 创建一条解析结果。
  const XhsNote({
    required this.noteId,
    required this.title,
    required this.coverUrl,
    required this.authorName,
    required this.collectedAtMs,
    required this.sourcePath,
  });

  /// 笔记 ID（小红书 24 位十六进制，如 6a6f85340000000025011284）。
  final String noteId;

  /// 标题（displayTitle / title / desc，缺失为空串）。
  final String title;

  /// 封面图 URL（cover.url / image_list[0].url，缺失为空串）。
  final String coverUrl;

  /// 作者昵称（user.nickname，缺失为空串）。
  final String authorName;

  /// 收藏/发布时间（毫秒时间戳；页面未给时为 null，normalize 里转 approx/unknown）。
  final int? collectedAtMs;

  /// 来源接口路径（user_posted / user_faved / feed 等），排查用。
  final String sourcePath;

  /// 笔记详情页 URL（按 arch 契约 jump.webFallback 组装）。
  String get webUrl => 'https://www.xiaohongshu.com/explore/$noteId';
}

/// 登录态结果。
class LoginState {
  /// 创建登录态。
  const LoginState({
    required this.loggedIn,
    this.accountMasked,
    this.inAntiSpamChecking = false,
  });

  /// 是否已登录。判定口径：页面内 `window.__INITIAL_STATE__.user.loggedIn`
  /// （poc/records/04-xiaohongshu.md 第八节实测：Cookie 注入后 loggedIn=true）。
  final bool loggedIn;

  /// 账号标识（已脱敏，只保留哈希后缀），未登录为 null。
  final String? accountMasked;

  /// 页面是否处于反作弊检查中（`__INITIAL_STATE__.login.inAntiSpamChecking`）。
  ///
  /// true 时即便 loggedIn=true 也建议稍后再试，属风控信号（poc 第八节风控观察）。
  final bool inAntiSpamChecking;
}

/// 限流参数（与 arch/adapter-contract.json 的 xiaohongshu.rateLimit 对齐）。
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

  /// 是否实测（小红书为 false，来自研究建议值）。
  final bool verified;
}
