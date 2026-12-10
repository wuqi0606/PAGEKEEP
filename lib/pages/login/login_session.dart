/// 登录状态全局同步总线：页面登录成功/过期在全局壳层共享。
///
/// 依据 #53 第 1 节总则与 P-24：登录由用户手动发起；登录过期由同步或写操作
/// 返回未登录触发，全局横幅（P-24）监听本总线显示「重新登录」入口；
/// 登录成功即置为已接入，重登后清除过期状态。
library;

import 'package:material_ui/material_ui.dart' show ChangeNotifier;

import '../../core/core.dart';
import 'models.dart';

/// 登录状态总线（进程内共享，放在应用外壳层，页面经构造注入）。
class LoginSessionBus extends ChangeNotifier {
  final Map<Platform, LoginSessionState> _states =
      <Platform, LoginSessionState>{};
  final Map<Platform, String> _reasons = <Platform, String>{};
  final Map<Platform, String> _pendingUrls = <Platform, String>{};

  /// 某平台的登录状态（未记录视为 [LoginSessionState.none]）。
  LoginSessionState stateOf(Platform platform) =>
      _states[platform] ?? LoginSessionState.none;

  /// 当前所有过期平台（P-24 合并横幅用）。
  List<Platform> get expiredPlatforms {
    final List<Platform> result = _states.entries
        .where(
          (MapEntry<Platform, LoginSessionState> entry) =>
              entry.value == LoginSessionState.expired,
        )
        .map((MapEntry<Platform, LoginSessionState> entry) => entry.key)
        .toList();
    result.sort((Platform a, Platform b) => a.name.compareTo(b.name));
    return List<Platform>.unmodifiable(result);
  }

  /// 是否有平台过期。
  bool get hasExpired => expiredPlatforms.isNotEmpty;

  /// 过期原因（同步/写操作/手动检查），用于诊断，不进界面。
  String? reasonOf(Platform platform) => _reasons[platform];

  /// 标记登录成功（重登成功后清除过期状态与待续会话）。
  void markConnected(Platform platform) {
    _states[platform] = LoginSessionState.connected;
    _reasons.remove(platform);
    _pendingUrls.remove(platform);
    notifyListeners();
  }

  /// 标记登录过期（同步或写操作返回未登录）。
  void markExpired(Platform platform, {String? reason}) {
    _states[platform] = LoginSessionState.expired;
    if (reason == null) {
      _reasons.remove(platform);
    } else {
      _reasons[platform] = reason;
    }
    notifyListeners();
  }

  /// 清除某平台状态（断开接入/退出登录）。
  void markNone(Platform platform) {
    _states.remove(platform);
    _reasons.remove(platform);
    _pendingUrls.remove(platform);
    notifyListeners();
  }

  /// 记录 WebView 用户关闭时保留的会话（下次打开继续，不写明文凭证）。
  void keepSession(Platform platform, String url) {
    _pendingUrls[platform] = url;
    notifyListeners();
  }

  /// 待续会话地址（没有则 null）。
  String? pendingSessionUrl(Platform platform) => _pendingUrls[platform];

  /// 是否有待续会话（用户关闭后「继续登录」入口据此显示）。
  bool hasPendingSession(Platform platform) =>
      _pendingUrls.containsKey(platform);

  /// 清除待续会话。
  void clearPendingSession(Platform platform) {
    _pendingUrls.remove(platform);
    notifyListeners();
  }
}
