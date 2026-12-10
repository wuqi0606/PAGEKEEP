/// 写操作路由 v0.1 导出入口。
///
/// 模块划分见 `arch/技术架构方案-v0.1.md` 第 6 节；本库做写路由与
/// 执行器注册表装配，不含设置页 UI。
library;

export 'write_executor.dart';
export 'executors/bilibili_write_executor.dart';
export 'write_executors_registry.dart';
export 'write_policy_gate.dart';
export 'write_router.dart';
