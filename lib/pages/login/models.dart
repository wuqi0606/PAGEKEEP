/// 登录域页面状态与能力模型（纯数据，不含 UI）。
///
/// 依据 #53 第 2 节（P-03 六态 + 剩余不足 30 秒）、第 3 节（P-04 六态）与
/// #35 P-03/P-04/P-24 实现规格的「四态与数据绑定」表：页面态与展示组件解耦，
/// 状态机可在无 Flutter 环境下测试。
library;

import '../../core/core.dart';

/// 扫码登录页状态（#53 2.1：七态，含「剩余不足 30 秒」）。
enum QrLoginPhase {
  /// 等待扫码（倒计时 180 秒起）。
  waiting,

  /// 剩余不足 30 秒（提示语气切换，二维码变淡但仍可扫）。
  expiring,

  /// 已扫码，等待手机端确认。
  scanned,

  /// 二维码过期（180 秒用尽或旧码作废）。
  expired,

  /// 登录成功（读账号后回平台卡片）。
  success,

  /// 用户取消（关闭页面，不保存凭证）。
  canceled,

  /// 网络错误（二维码请求失败，仍有网）。
  networkError,

  /// 离线（无网络，无法生成二维码）。
  offline,
}

/// WebView 登录页状态（#53 3.1：六态）。
enum WebviewLoginPhase {
  /// 加载中（进度条 + 加载文案）。
  loading,

  /// 页面正常打开、尚未检测到登录态（等待用户手动登录）。
  ready,

  /// 平台要求安全验证：页内手动完成，不自动点击、不绕过。
  captcha,

  /// 页内检测到登录态，自动关闭并回平台卡片。
  success,

  /// 拦截失败：没捕获到登录态/收藏请求，回退到手机端登录一次。
  interceptFailed,

  /// 用户关闭（保留本次会话，下次打开继续）。
  closed,

  /// 当前端不支持 WebView 接入（PC 按 D2 默认假设禁用）。
  unsupported,

  /// 离线（网页无法打开）。
  offline,
}

/// WebView 能力判定结果（P-04「PC 不可接入」与降级展示的依据）。
class LoginWebviewCapability {
  /// 支持接入（安卓/iOS：插件提供 WebView 实现）。
  const LoginWebviewCapability.supported()
    : supported = true,
      badgeKey = null,
      reasonKey = null,
      pendingNoteKey = null;

  /// 不支持接入：给出角标、原因与待拍板注记三个 copy key（不假装可用）。
  const LoginWebviewCapability.unsupported({
    required this.badgeKey,
    required this.reasonKey,
    required this.pendingNoteKey,
  }) : supported = false;

  /// 是否支持。
  final bool supported;

  /// 禁用角标 key（status.android_only_pc）。
  final String? badgeKey;

  /// 禁用原因 key（status.android_only_reason）。
  final String? reasonKey;

  /// 待拍板注记 key（guide.pc_pending_note）。
  final String? pendingNoteKey;
}

/// 页面内探针结论（由拦截适配层产出，纯逻辑可测）。
enum LoginProbeVerdict {
  /// 检测到登录态（页内 Cookie/标志）。
  loggedIn,

  /// 平台要求安全验证（验证码/滑块页）。
  captcha,

  /// 尚未检测到登录态（继续等待或按超时判拦截失败）。
  unknown,
}

/// 登录状态全局同步的事件来源（P-24 登录过期横幅与重登入口）。
enum LoginSessionState {
  /// 未接入或未知。
  none,

  /// 已接入且凭证有效。
  connected,

  /// 登录已过期（同步/写操作返回未登录时置位）。
  expired,
}

/// 登录状态总线的一条过期记录。
class LoginExpiryEvent {
  /// 创建过期事件。
  const LoginExpiryEvent({required this.platform, this.reason});

  /// 平台。
  final Platform platform;

  /// 触发原因（同步/写操作/手动检查）。
  final String? reason;
}
