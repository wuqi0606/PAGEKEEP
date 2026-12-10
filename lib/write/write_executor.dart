/// 写操作路由 v0.1 的核心类型：执行结果分类与执行器抽象。
///
/// 依据 `arch/技术架构方案-v0.1.md` 第 6 节：
/// - 结果三分类：成功 / 明确失败 / 结果未知（unknown 不允许自动重试，必须回读）；
/// - 平台适配器的 write() 接口在各适配器卡中未统一（知乎/小红书有 stub，
///   B站/贴吧/小黑盒 v0.1 是只读卡没有 write()），所以路由层定义
///   [WriteExecutor] 抽象，按平台注入；未注册平台的平台直接返回
///   `unsupported`，不发任何请求、不伪装能力。
/// - 最终隐藏清单「待 Human 拍板」（P-05），路由层不写死额外隐藏逻辑。
library;

import '../core/models/item.dart';
import '../core/models/write_job.dart';

/// 单次写执行的结果分类。
enum WriteOutcomeKind {
  /// 平台确认成功。
  succeeded,

  /// 平台明确拒绝（业务错误码、-101 未登录等），可回滚提示。
  failed,

  /// 结果未知（超时、网络中断、无法判定的响应）——只许回读，不许自动重试。
  unknown,

  /// 平台不支持该动作（适配器返回 unsupported 或该平台未注册执行器）。
  unsupported,
}

/// 单次写执行结果。
class WriteExecutionResult {
  /// 创建结果。
  const WriteExecutionResult._({
    required this.kind,
    this.errorCode,
    this.message,
  });

  /// 平台确认成功。
  const WriteExecutionResult.succeeded()
    : this._(kind: WriteOutcomeKind.succeeded);

  /// 平台明确拒绝。
  const WriteExecutionResult.failed({String? errorCode, String? message})
    : this._(
        kind: WriteOutcomeKind.failed,
        errorCode: errorCode,
        message: message,
      );

  /// 结果未知。
  const WriteExecutionResult.unknown({String? errorCode, String? message})
    : this._(
        kind: WriteOutcomeKind.unknown,
        errorCode: errorCode,
        message: message,
      );

  /// 平台不支持。
  const WriteExecutionResult.unsupported({String? message})
    : this._(kind: WriteOutcomeKind.unsupported, message: message);

  /// 分类。
  final WriteOutcomeKind kind;

  /// 错误码（failed / unknown 时可能带）。
  final String? errorCode;

  /// 可读说明（不含凭证）。
  final String? message;

  /// 是否未知结果（unknown 不自动重试，只回读）。
  bool get isUnknown => kind == WriteOutcomeKind.unknown;
}

/// 平台写执行器抽象：执行一次写动作。
///
/// 实现方（未来的平台写适配器卡）负责把 [WriteAction] 映射到平台接口并
/// 解析为 [WriteExecutionResult]；本卡不实现任何平台的真实执行器。
abstract class WriteExecutor {
  /// 执行一次写动作。
  ///
  /// 实现约定：
  /// - 只发一次请求（重试由人工「重新检查」路径驱动，arch 6.3）；
  /// - 网络层异常映射为 [WriteExecutionResult.unknown]（结果未知），
  ///   业务拒绝映射为 `failed`，平台不支持映射为 `unsupported`；
  /// - 凭证由执行器内部从注入的凭证来源取，路由层不经手、不落盘。
  Future<WriteExecutionResult> execute(WriteAction action, Item item);
}
