/// D9 平台写开关：可注入的策略接口，v0.1 不实现设置页 UI。
///
/// 依据 `arch/技术架构方案-v0.1.md` 第 6.2 节（已拍板）：
/// - 默认全开：六个平台写操作全开（`features.write.<platform> = on`）；
/// - 设置页按平台提供「允许写操作到平台」开关（P-20 页面）；
///   关闭后按钮隐藏、只保留状态展示与同步回读；
/// - 最终隐藏清单「待凭证实测」，本层不写死任何平台的额外隐藏逻辑（P-05）。
library;

import '../core/models/item.dart';

/// 平台写开关策略。
///
/// UI 与路由通过本接口读取开关状态；设置页（后续卡）实现真实存储。
abstract class WritePolicyGate {
  /// 该平台是否允许写操作到平台。
  ///
  /// 默认实现 [AllWritePolicyGate] 恒返回 true（D9 默认全开）。
  Future<bool> isWriteEnabled(Platform platform);
}

/// D9 默认策略：全部平台写操作全开。
class AllWritePolicyGate implements WritePolicyGate {
  /// 创建策略。
  const AllWritePolicyGate();

  @override
  Future<bool> isWriteEnabled(Platform platform) async => true;
}

/// 测试/设置页可用的固定开关：按平台映射返回。
class MapWritePolicyGate implements WritePolicyGate {
  /// 创建策略。[enabled] 缺省的平台按 [defaultEnabled] 返回。
  MapWritePolicyGate({Map<Platform, bool>? enabled, this.defaultEnabled = true})
    : _enabled = enabled ?? <Platform, bool>{};

  final Map<Platform, bool> _enabled;

  /// 未显式配置的平台的默认值。
  final bool defaultEnabled;

  @override
  Future<bool> isWriteEnabled(Platform platform) async =>
      _enabled[platform] ?? defaultEnabled;
}
