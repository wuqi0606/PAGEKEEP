/// 适配器统一的错误分类与结果对象：对外不抛业务异常。
///
/// 与知乎（lib/adapters/zhihu/zhihu_result.dart）、贴吧
/// （lib/adapters/tieba/tieba_result.dart）保持同一套形状，后续上提共享层时一并合并。
library;

/// 错误分类，对应 arch 方案里的失败分类。
enum AdapterErrorKind {
  /// 未登录或登录态过期（status=login「请登录后使用该功能」、缺凭证）。
  notLoggedIn,

  /// 风控拦截（status=show_captcha 人机验证；按 POC 观察标注，不做绕过）。
  rateLimited,

  /// 网络错误（连接失败、超时、5xx）。
  network,

  /// 响应结构不符合预期（JSON 解析失败、字段缺失）。
  parse,

  /// 平台明确不支持或能力未验证（收藏/点赞列表接口未定位）。
  unsupported,

  /// 其他接口错误（status=failed 等业务错误）。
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

  /// 平台状态码或 HTTP 状态。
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
    required this.cursor,
    required this.hasMore,
  });

  /// 当前页数据。
  final List<T> items;

  /// 平台游标（moments 的 lastval；拿不到为空串）。
  final String cursor;

  /// 是否还有下一页（游标非空视为有；moments 结构未在登录态实测条目，推断口径）。
  final bool hasMore;
}
