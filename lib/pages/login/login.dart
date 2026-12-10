/// 登录接入域导出入口（#59）：P-03 扫码登录、P-04 WebView 登录、
/// P-24 全局横幅/角标/toast 与登录状态总线。
///
/// 页面只吃本域模型与注入回调：不直连数据库、不发网络请求；凭证写入与
/// 同步引擎由外壳（路由卡/装配层）接线。
library;

export 'copy.dart';
export 'login_session.dart';
export 'models.dart';
export 'p03_qr_login_page.dart';
export 'p04_webview_login_page.dart';
export 'p24_feedback.dart';
export 'platform_map.dart';
export 'probe.dart';
export 'qr_login_controller.dart';
export 'webview_adapter.dart';
