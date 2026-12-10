/// 接入与同步域页面（v0.1）：引导、平台接入总览、同步范围、进度、结果、
/// 账号与凭证设置。
///
/// 依据 #35 P-01/P-02/P-05/P-06/P-07/P-20 规格：#49 装配层（AppGraph）
/// 经构造注入拿到引擎与凭证端口；页面不直连数据库、不写死文案。
library;

export 'accounts.dart';
export 'copy.dart';
export 'format.dart';
export 'models.dart';
export 'p01_guide_page.dart';
export 'p02_overview_page.dart';
export 'p05_scope_page.dart';
export 'p06_progress_page.dart';
export 'p07_result_page.dart';
export 'p20_accounts_page.dart';
export 'platform_map.dart';
export 'sync_controller.dart';
