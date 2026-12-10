/// 适配器统一的错误分类与结果对象：对外不抛业务异常。
///
/// 与知乎适配器（lib/adapters/zhihu/zhihu_result.dart）保持同一套形状，
/// 后续上提共享层时一并合并。
library;

/// 错误分类，对应 arch 方案里的失败分类。
enum AdapterErrorKind {
  /// 未登录或登录态过期（登录墙、302 到错误页、缺 BDUSS）。
  notLoggedIn,

  /// 风控拦截（403「百度安全验证」等）。
  rateLimited,

  /// 网络错误（连接失败、超时、5xx）。
  network,

  /// 响应结构不符合预期（JSON 解析失败、字段缺失、HTML 结构异常）。
  parse,

  /// 平台明确不支持或能力未验证（例如收藏的帖子老入口已死、点赞列表不存在）。
  unsupported,

  /// 其他接口错误（业务错误码）。
  apiError,
}

/// 适配器错误值对象。
class AdapterError {
  /// 创建错误。
  const AdapterError({
    required this.kind,
    required this.code,
    required this.message,
    this.evidence,
  });

  /// 分类。
  final AdapterErrorKind kind;

  /// 平台错误码或 HTTP 状态。
  final String code;

  /// 可读说明（不含凭证）。
  final String message;

  /// 证据/线索（POC 记录路径等），可为空。
  final String? evidence;

  @override
  String toString() => 'AdapterError(${kind.name}, $code, $message)';
}

/// 适配器统一结果：成功带值，失败带错误，不抛异常。
class AdapterResult<T> {
  const AdapterResult._({this.value, this.error});

  /// 成功。
  const AdapterResult.ok(T value) : this._(value: value);

  /// 失败。
  const AdapterResult.fail(AdapterError error) : this._(error: error);

  /// 成功时的值。
  final T? value;

  /// 失败时的错误。
  final AdapterError? error;

  /// 是否成功。
  bool get isOk => error == null;

  /// 是否失败。
  bool get isFailure => error != null;
}

/// 分页结果。
class Page<T> {
  /// 创建分页结果。
  const Page({
    required this.items,
    required this.pn,
    required this.total,
    required this.hasMore,
  });

  /// 当前页数据。
  final List<T> items;

  /// 当前页码（从 1 开始）。
  final int pn;

  /// 平台报告的总数；HTML 页面拿不到时为 -1（未知）。
  final int total;

  /// 是否还有下一页。
  ///
  /// 贴吧「我喜欢的吧」用页面里的翻页链接判断；该结构未在登录态实测过，
  /// 属推断信号（见 tieba_adapter.dart 的注释）。
  final bool hasMore;
}
