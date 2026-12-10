/// 适配器统一的错误分类与结果对象：对外不抛业务异常。
///
/// 与知乎（lib/adapters/zhihu/zhihu_result.dart）、贴吧（lib/adapters/tieba/tieba_result.dart）
/// 保持同一套形状，后续上提共享层时一并合并。
library;

/// 错误分类，对应 arch 方案里的失败分类。
enum AdapterErrorKind {
  /// 未登录或登录态过期（缺 web_session、页面状态显示未登录/弹登录框）。
  notLoggedIn,

  /// 风控拦截（安全验证页 /404/sec、error_code=300031、反作弊检查中）。
  rateLimited,

  /// 通道错误（WebView 宿主异常、页面状态不可得）。
  network,

  /// 响应结构不符合预期（桥消息/页面状态 JSON 解析失败、字段缺失）。
  parse,

  /// 平台明确不支持或能力未验证（收藏/点赞列表接口未捕获、写操作未验证）。
  unsupported,

  /// 其他接口错误（业务错误码，如缺 x-s/x-t 的 code=-1）。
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
///
/// 小红书走 WebView 页面内拦截：本卡没有 HTTP 分页参数；[total] 是本批解析出的
/// 条数（平台侧总数未知时为 -1）；[hasMore] 恒为 false——是否还有下一页取决于
/// 用户在页面里继续滚动加载，由 WebView 宿主决定，不由适配器推断。
class Page<T> {
  /// 创建分页结果。
  const Page({required this.items, required this.total, required this.hasMore});

  /// 本批数据。
  final List<T> items;

  /// 本批条数；平台侧总数未知时为 -1。
  final int total;

  /// 是否还有下一页（拦截式读取恒为 false，见类注释）。
  final bool hasMore;
}
