/// 同步引擎的端口：引擎只依赖这里的抽象，不直接依赖任何平台适配器。
///
/// 平台差异（B站 Page&lt;RawItem&gt;+ItemDraft、知乎/贴吧 Page&lt;Item&gt;、小红书/小黑盒
/// unsupported）由端口实现收敛；实现放适配器目录或后续装配层，本卡只定义抽象，
/// 并在测试里提供假端口。
///
/// 凭证端口：每次拉取前取最新凭证；返回 null 表示无凭证，引擎按
/// `authExpired` 处理并停止该来源。本卡不实现安全存储、不落盘。
library;

import 'sync_models.dart';

/// 单来源（平台 × 范围）的页拉取端口。
///
/// 实现约定：
/// - [fetchPage] 失败返回 [SyncPageResult.fail]，不抛业务异常；
///   传输层异常在实现内映射为 network 分类后返回；
/// - [cursorValue] 用平台自己的游标形状（B站 pn、知乎 offset、
///   小黑盒 lastval 等），由实现负责序列化/反序列化；
/// - 限流（页间隔）由引擎统一执行，端口不需要自己 sleep。
abstract class SyncSourcePort {
  /// 平台标识（bilibili / zhihu / tieba / xiaohongshu / xiaoheihe）。
  String get platform;

  /// 同步范围。
  SyncScope get scope;

  /// 单批条数（契约 batchSize）。
  int get batchSize;

  /// 页间隔（毫秒，契约 intervalMs）。
  int get intervalMs;

  /// 最大重试次数（契约 maxRetries）。
  int get maxRetries;

  /// 参数出处（写进批次明细，不伪装实测）。
  String get rateLimitSource;

  /// 是否实测（契约 verified；同步引擎不做二次判定）。
  bool get rateLimitVerified;

  /// 拉取一页；[cursor] 为上次保存的游标值，null 表示从头。
  Future<SyncPageResult> fetchPage(String? cursor);
}

/// 凭证端口：按平台取凭证；不落盘，由调用方注入实现（安全存储后续卡接入）。
abstract class CredentialPort {
  /// 返回整段 cookie 原文；无凭证返回 null（引擎按登录态失效处理）。
  Future<String?> credentialFor(String platform);
}

/// 时间等待端口：生产用真实 sleep，测试注入立即返回，保证测试零等待。
abstract class Sleeper {
  /// 等待指定时长。
  Future<void> wait(Duration duration);
}

/// 生产实现：真实 sleep。
class WallClockSleeper implements Sleeper {
  @override
  Future<void> wait(Duration duration) async {
    if (duration <= Duration.zero) {
      return;
    }
    await Future<void>.delayed(duration);
  }
}

/// 取消信号：页边界检查；v0.1 由调用方持有并按需置位。
class SyncCancellation {
  /// 创建取消信号。
  SyncCancellation();

  bool _cancelled = false;

  /// 是否已请求取消。
  bool get isCancelled => _cancelled;

  /// 请求取消（页边界生效，已入库数据保留）。
  void cancel() => _cancelled = true;

  /// 重置（复用同一批次对象时）。
  void reset() => _cancelled = false;
}
