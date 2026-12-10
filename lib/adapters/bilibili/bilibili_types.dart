/// B站只读适配器的公共类型。
///
/// 这些类型按 `arch/技术架构方案-v0.1.md` 第 3.1 节的 `PlatformAdapter` 形状定义。
/// 共享的 `app/lib/adapters/` 接口层目前还没有（见 Thread 讨论），所以 v0.1 先在
/// 本目录内自包含，后续单开卡上提为六平台共享类型。
library;

import 'package:bookmark_hub/core/models/item.dart';

/// 错误分类。适配器任何方法都不抛业务异常，失败都包成 [AdapterError]。
enum AdapterErrorKind {
  /// 未登录或登录态过期（B站 code=-101）。
  notLoggedIn('not_logged_in'),

  /// 对方隐私设置未公开（B站 code=53013）。
  privacyHidden('privacy_hidden'),

  /// 命中风控（B站 code=-412 / -509，或 HTTP 412）。
  riskControl('risk_control'),

  /// 网络层问题（超时、连接失败、非 2xx）。
  network('network'),

  /// 响应结构或 JSON 解析失败。
  parse('parse'),

  /// 其它未归类的平台错误。
  unknown('unknown');

  const AdapterErrorKind(this.wire);

  /// 落库/日志用的字符串值。
  final String wire;
}

/// 一次失败的描述。
class AdapterError {
  /// 创建错误。
  const AdapterError({
    required this.kind,
    required this.message,
    this.code,
    this.retryable = false,
  });

  /// 分类。
  final AdapterErrorKind kind;

  /// 平台错误码（B站 body 里的 `code`，或 HTTP 状态码）。
  final int? code;

  /// 人读说明。
  final String message;

  /// 是否允许自动重试。风控与未登录一律不重试（对应 arch 第 5 节退避策略）。
  final bool retryable;

  @override
  String toString() => 'AdapterError(${kind.wire}, code=$code): $message';
}

/// 结果对象：成功给值，失败给 [AdapterError]，不抛异常。
sealed class AdapterResult<T> {
  const AdapterResult();

  /// 是否成功。
  bool get isOk => this is AdapterOk<T>;

  /// 成功值，失败时为 `null`。
  T? get valueOrNull => switch (this) {
    AdapterOk<T>(value: final T v) => v,
    AdapterFailure<T>() => null,
  };

  /// 失败信息，成功时为 `null`。
  AdapterError? get errorOrNull => switch (this) {
    AdapterOk<T>() => null,
    AdapterFailure<T>(error: final AdapterError e) => e,
  };
}

/// 成功结果。
final class AdapterOk<T> extends AdapterResult<T> {
  /// 创建成功结果。
  const AdapterOk(this.value);

  /// 结果值。
  final T value;
}

/// 失败结果。
final class AdapterFailure<T> extends AdapterResult<T> {
  /// 创建失败结果。
  const AdapterFailure(this.error);

  /// 失败信息。
  final AdapterError error;
}

/// 登录态。
class LoginState {
  /// 创建登录态。
  const LoginState({required this.isLoggedIn, this.mid, this.uname});

  /// 是否已登录。
  final bool isLoggedIn;

  /// 本人 mid（未登录为 null）。
  final int? mid;

  /// 昵称（未登录为 null）。
  final String? uname;
}

/// 分页结果。
class Page<T> {
  /// 创建分页结果。
  const Page({
    required this.items,
    required this.hasMore,
    required this.page,
    this.total,
  });

  /// 本页条目。
  final List<T> items;

  /// 平台是否还有下一页（B站收藏明细用 `has_more`）。
  final bool hasMore;

  /// 当前页码（从 1 开始）。
  final int page;

  /// 总数（平台给就给，没给为 null）。
  final int? total;
}

/// 拉取游标。页码由调用方控制，适配器只按 cursor 请求。
class FetchCursor {
  /// 创建游标。
  const FetchCursor({this.page = 1, this.folderId, this.mid});

  /// 页码，从 1 开始。
  final int page;

  /// 收藏夹 ID（收藏明细用）。
  final String? folderId;

  /// 目标用户 mid（收藏夹列表与点赞列表用）。
  final int? mid;

  /// 下一页游标。
  FetchCursor next() =>
      FetchCursor(page: page + 1, folderId: folderId, mid: mid);
}

/// 凭证引用：只做内存注入，不落盘。
///
/// v0.1 只支持 cookie 字符串（`SESSDATA=...; bili_jct=...`），由调用方从安全存储
/// 取出后传进来，适配器不保存、不写日志。
class CredentialRef {
  /// 创建凭证。
  const CredentialRef({this.cookie});

  /// 完整 Cookie 头内容；为 null 表示匿名访问。
  final String? cookie;

  /// 是否携带凭证。
  bool get hasCredential => cookie != null && cookie!.trim().isNotEmpty;

  /// 请求头（Cookie + Referer）。不含凭证时只带 Referer。
  Map<String, String> get headers {
    final Map<String, String> h = <String, String>{
      'Referer': 'https://www.bilibili.com/',
    };
    if (hasCredential) {
      h['Cookie'] = cookie!.trim();
    }
    return h;
  }
}

/// 收藏夹。
class FavoriteFolder {
  /// 创建收藏夹。
  const FavoriteFolder({
    required this.id,
    required this.title,
    required this.mediaCount,
  });

  /// 收藏夹 ID（`media_id`）。
  final String id;

  /// 标题。
  final String title;

  /// 条目数。
  final int mediaCount;
}

/// 原始条目来源：收藏明细还是点赞列表。
enum RawItemSource { favorite, like }

/// 平台返回的一条原始数据，保留 JSON 原样供 [BilibiliAdapter.normalize] 使用。
class RawItem {
  /// 创建原始条目。
  const RawItem({required this.source, required this.json});

  /// 来自哪个接口。
  final RawItemSource source;

  /// 平台原始字段。
  final Map<String, Object?> json;
}

/// 标准化上下文：同一条 JSON 在不同收藏夹/来源下要落不同的来源信息。
class SourceContext {
  /// 创建上下文。
  const SourceContext({required this.source, this.folderId, this.folderName});

  /// 来源类型。
  final RawItemSource source;

  /// 收藏夹 ID。
  final String? folderId;

  /// 收藏夹名称。
  final String? folderName;
}

/// 标准化后的中间结构，能直接转成统一条目 [Item]。
class ItemDraft {
  /// 创建草稿。
  const ItemDraft({
    required this.source,
    required this.nativeId,
    required this.title,
    required this.url,
    required this.jumpUrl,
    required this.timeConfidence,
    required this.status,
    this.summary,
    this.coverUrl,
    this.authorName,
    this.collectedAt,
    this.sourceFolderId,
    this.sourceFolderName,
    this.extra,
  });

  /// 来源类型（收藏明细 / 点赞列表），决定落库的 sourceType。
  final RawItemSource source;

  /// 平台内 ID：优先 bvid，缺失时用 aid。
  final String nativeId;

  /// 标题。
  final String title;

  /// 摘要。
  final String? summary;

  /// 标准网页链接。
  final String url;

  /// 跳转链接（按端算好的地址，未安装 app 时回退 [url]）。
  final String jumpUrl;

  /// 封面。
  final String? coverUrl;

  /// 作者名。
  final String? authorName;

  /// 收藏时间（UTC）；点赞列表没有时间则为 null。
  final DateTime? collectedAt;

  /// 时间可信度。
  final TimeConfidence timeConfidence;

  /// 条目状态。
  final ItemStatus status;

  /// 收藏夹 ID。
  final String? sourceFolderId;

  /// 收藏夹名。
  final String? sourceFolderName;

  /// 原始字段留档。
  final Map<String, Object?>? extra;

  /// 转成统一条目。批次与导入时间由调用方（同步引擎）提供。
  Item toItem({required String importBatchId, required DateTime importedAt}) {
    const Platform platform = Platform.bilibili;
    final SourceType sourceType = source == RawItemSource.like
        ? SourceType.like
        : SourceType.favorite;
    return Item(
      id: '${platform.wire}:$nativeId:${sourceType.wire}',
      contentKey: '${platform.wire}:$nativeId',
      sourceType: sourceType,
      platform: platform,
      nativeId: nativeId,
      title: title,
      url: url,
      jumpUrl: jumpUrl,
      collectedAt: collectedAt,
      timeConfidence: timeConfidence,
      sourceFolderId: sourceFolderId,
      sourceFolderName: sourceFolderName,
      status: status,
      favoriteState: source == RawItemSource.like
          ? StateValue.unknown
          : StateValue.on,
      likeState: source == RawItemSource.like
          ? StateValue.on
          : StateValue.unknown,
      importedAt: importedAt,
      lastSeenAt: importedAt,
      importBatchId: importBatchId,
      extra: extra,
    );
  }
}

/// 限流参数，来源是 `arch/adapter-contract.json` 的 bilibili.rateLimit。
class RateLimitPolicy {
  /// 创建限流参数。
  const RateLimitPolicy({
    required this.batchSize,
    required this.interval,
    required this.maxRetries,
    required this.backoff,
    required this.source,
    required this.verified,
  });

  /// 单批条数。
  final int batchSize;

  /// 批次间隔。
  final Duration interval;

  /// 最大重试次数。
  final int maxRetries;

  /// 退避说明。
  final String backoff;

  /// 参数出处。
  final String source;

  /// 是否实测过（false 表示来自研究建议值）。
  final bool verified;
}
