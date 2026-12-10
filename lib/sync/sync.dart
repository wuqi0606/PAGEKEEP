/// 同步引擎（v0.1）导出入口。
///
/// 数据层用 `package:bookmark_hub/core/core.dart` 的既有接口；
/// 平台适配器差异由 [SyncSourcePort] 实现收敛，装配层后续接入。
library;

export 'sync_engine.dart';
export 'sync_models.dart';
export 'sync_ports.dart';
export 'sync_sources.dart';
export 'sync_throttle.dart';
