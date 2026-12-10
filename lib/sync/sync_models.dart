/// 同步结果模型：批次与页结果，全部为值对象，不含 IO。
library;

import '../core/models/item.dart';

/// 同步批次状态：与 arch 第 5.1 节状态机一致。
enum SyncJobStatus {
  /// 已排队（尚未开始）。
  queued,

  /// 执行中。
  running,

  /// 全部成功。
  succeeded,

  /// 部分成功（存在未被重试恢复的失败页：止损或跳过后仍有产出）。
  partial,

  /// 失败（整批失败，含不可重试错误与重试耗尽）。
  failed,

  /// 已取消（页边界生效，已入库数据保留）。
  cancelled,
}

/// 同步阶段：running 内部的三个子阶段。
enum SyncPhase {
  /// 拉取中。
  fetching,

  /// 标准化中。
  normalizing,

  /// 入库中。
  upserting,
}

/// 同步范围。
enum SyncScope {
  /// 收藏列表。
  favorite,

  /// 点赞列表。
  like,
}

/// 失败分类：与 arch 第 5.6 节失败分类表一致（含 `permission` 共六类）。
enum SyncErrorCategory {
  /// 登录态失效（401/-101/302 登录页）→ 不重试，标账号 expired。
  authExpired,

  /// 限流/风控（-412/429/show_captcha/安全验证页）→ 不自动重试，停止该来源。
  rateLimited,

  /// 网络错误（超时、连接失败、5xx）→ 退避后重试（≤2 次）。
  network,

  /// 响应结构不符（JSON/HTML 解析失败、字段缺失）→ 不重试，整批失败。
  parse,

  /// 权限/隐私（403、53013 等）→ 跳过该范围，UI 说明，不重试。
  permission,

  /// 其他非零码 → 不重试，记入批次失败明细。
  unknown,
}

/// 引擎判定错误是否自动重试的规则（arch 5.6：只有 network 重试，≤2 次）。
bool isRetryableCategory(SyncErrorCategory category) =>
    category == SyncErrorCategory.network;

/// 从适配器的错误分类字符串映射到同步失败分类。
///
/// 接受知乎/贴吧/小红书一系 `AdapterErrorKind.name`（notLoggedIn/rateLimited/
/// network/parse/unsupported/apiError）与 B站的
/// notLoggedIn/privacyHidden/riskControl/network/parse/unknown。
SyncErrorCategory mapCategory(String adapterKind) {
  switch (adapterKind) {
    case 'notLoggedIn':
      return SyncErrorCategory.authExpired;
    case 'rateLimited':
    case 'riskControl':
      return SyncErrorCategory.rateLimited;
    case 'network':
      return SyncErrorCategory.network;
    case 'privacyHidden':
    case 'hide':
      return SyncErrorCategory.permission;
    case 'parse':
      return SyncErrorCategory.parse;
    case 'unsupported':
    case 'apiError':
    case 'unknown':
    default:
      return SyncErrorCategory.unknown;
  }
}

/// 单次页拉取结果（引擎与端口之间的统一形状）。
///
/// [items] 为标准化完成的 [Item]（端口负责把各平台适配器的类型转过来）；
/// 失败时 [errorCategory] 与 [errorCode] 记录分类与平台码。
class SyncPageResult {
  /// 创建成功结果。
  const SyncPageResult.ok({
    required this.items,
    required this.hasMore,
    required this.cursorValue,
    this.total,
  }) : isOk = true,
       errorCategory = null,
       errorCode = null,
       errorMessage = null,
       retryable = null;

  /// 创建失败结果。
  const SyncPageResult.fail(
    this.errorCategory, {
    required this.errorCode,
    required this.errorMessage,
    this.retryable,
  }) : isOk = false,
       items = const <Item>[],
       hasMore = false,
       cursorValue = null,
       total = null;

  /// 是否成功。
  final bool isOk;

  /// 本页条目（标准化完成）。
  final List<Item> items;

  /// 平台是否还有下一页。
  final bool hasMore;

  /// 游标值（写入 sync_cursors；null 表示该平台无游标或本页无效）。
  final String? cursorValue;

  /// 平台报告的总数（没有为 null）。
  final int? total;

  /// 失败分类（成功为 null）。
  final SyncErrorCategory? errorCategory;

  /// 平台错误码或 HTTP 状态（成功为 null）。
  final String? errorCode;

  /// 可读说明（不含凭证）。
  final String? errorMessage;

  /// 适配器给出的可重试提示；引擎最终按 [isRetryableCategory] 判定。
  final bool? retryable;
}

/// 一次同步批次的运行结果。
class SyncRunResult {
  /// 创建批次结果。
  const SyncRunResult({
    required this.status,
    required this.pagesFetched,
    required this.itemsUpserted,
    required this.itemsInserted,
    required this.itemsUpdated,
    required this.failures,
    required this.truncated,
    required this.elapsed,
    this.finalCursor,
    this.stopReason,
  });

  /// 批次终态。
  final SyncJobStatus status;

  /// 实际拉取的页数。
  final int pagesFetched;

  /// 入库条数（inserted + updated）。
  final int itemsUpserted;

  /// 新插入条数。
  final int itemsInserted;

  /// 更新条数。
  final int itemsUpdated;

  /// 失败页明细（页序号从 1 开始；被重试恢复的页也在列，recovered=true 不影响终态）。
  final List<SyncPageFailure> failures;

  /// 是否触发截断（arch 5.4：>1000 条或 >50 页停止）。
  final bool truncated;

  /// 批次耗时。
  final Duration elapsed;

  /// 最终游标值（成功或 partial 时写入 sync_cursors 的最后有效值）。
  final String? finalCursor;

  /// 提前停止的原因（cancel / rate_limited / retry_exhausted / truncated / not_logged_in）。
  final String? stopReason;
}

/// 单页失败明细。
class SyncPageFailure {
  /// 创建失败明细。
  const SyncPageFailure({
    required this.page,
    required this.category,
    required this.code,
    required this.message,
    required this.retried,
    this.recovered = false,
  });

  /// 页序号（从 1 开始）。
  final int page;

  /// 失败分类。
  final SyncErrorCategory category;

  /// 平台错误码或 HTTP 状态。
  final String code;

  /// 可读说明（不含凭证）。
  final String message;

  /// 该页是否经历过重试（记录退避是否发生）。
  final bool retried;

  /// 该页失败是否最终被重试成功恢复；恢复的失败保留在明细里供展示，
  /// 但不拉低批次终态（arch 5.6：network 退避重试是恢复路径）。
  final bool recovered;

  /// 复制并替换 [recovered] 标记。
  SyncPageFailure withRecovered(bool recovered) => SyncPageFailure(
    page: page,
    category: category,
    code: code,
    message: message,
    retried: retried,
    recovered: recovered,
  );
}
