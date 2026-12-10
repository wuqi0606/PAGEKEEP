/// 平台写执行器注册表：路由层 `Map<Platform, WriteExecutor>` 注入点的装配。
///
/// #45 接线卡：把 #44 已验收的 [BilibiliWriteExecutor] 注册进 #40 已验收的
/// [WriteRouter]（`executors:` 注入点）。本文件只做「平台 → 执行器」装配，
/// 不改路由状态机（write_router.dart）与执行器实现核心逻辑
///（executors/bilibili_write_executor.dart）。
///
/// 注册现状（如实，不伪装能力）：
/// - `bilibili` → [BilibiliWriteExecutor]（#11 净零实测 + #44 验收）；
/// - 其余平台（zhihu / tieba / xiaohongshu / xiaoheihe / browser）不注册——
///   路由层对未注册平台一律返回 `unsupported`，不发请求。
///
/// 凭证：注册表只接收凭证回调（每次执行时取最新），凭证内容不经本层、
/// 不落盘（#40/#44 约定）；生产凭证来源由安全存储卡提供。
/// 应用装配层（main.dart 启动注入）不在本卡，留 UI 层实现卡承接；
/// 本卡只保证「路由层拿到注册表即可用」。
library;

import '../core/models/item.dart';
import 'executors/bilibili_write_executor.dart';
import 'write_executor.dart';

/// 构建平台写执行器注册表（当前仅注册 B站）。
///
/// [bilibiliCredentials] 每次执行时取最新 B站凭证（整段 Cookie 原文或
/// null = 未登录）；[bilibiliTransport] B站写传输，生产用
/// [HttpBiliWriteTransport]（缺省），测试注入假实现。
/// 其余平台待各自写执行器卡验收后在函数体内追加注册项。
Map<Platform, WriteExecutor> buildWriteExecutors({
  required Future<BiliWriteCredentials?> Function() bilibiliCredentials,
  BiliWriteTransport? bilibiliTransport,
}) {
  return <Platform, WriteExecutor>{
    Platform.bilibili: BilibiliWriteExecutor(
      credentials: bilibiliCredentials,
      transport: bilibiliTransport ?? HttpBiliWriteTransport(),
    ),
  };
}
