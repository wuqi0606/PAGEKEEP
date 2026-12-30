import 'package:bookmarkhub_android/domain/auth/credential_store.dart';
import 'package:bookmarkhub_android/domain/platform/platform.dart';
import 'package:bookmarkhub_android/domain/platform/platform_registry.dart';

/// 冷启动探活结果：是否已登录、是否存在旧凭证、失败档位。
class StartupProbe {
  const StartupProbe({
    required this.loggedIn,
    required this.hadSaved,
    this.failure,
  });

  final bool loggedIn;
  final bool hadSaved;
  final LoginStatus? failure;
}

/// 账号会话：启动探活、登录校验并保存、退出清除凭证的统一入口。
class AccountSession {
  AccountSession({
    required this.store,
    required this.registry,
  });

  final AccountSessionStore store;
  final PlatformRegistry registry;

  /// 逐个平台探活已保存凭证；明确未登录才清凭证，网络/风控保留。
  Future<StartupProbe> probeSaved() async {
    bool hadSaved = false;
    LoginStatus? failure;
    for (final PlatformDescriptor descriptor in registry.platforms) {
      final String? cookie = await store.loadCookie(descriptor.id);
      if (cookie == null || cookie.trim().isEmpty) continue;
      hadSaved = true;
      final LoginStatus status =
          await registry.checkLogin(descriptor.id, cookie.trim());
      if (status == LoginStatus.valid) {
        return const StartupProbe(loggedIn: true, hadSaved: true);
      }
      failure ??= status;
      if (status == LoginStatus.notLoggedIn) {
        await store.clearCookie(descriptor.id);
      }
    }
    return StartupProbe(loggedIn: false, hadSaved: hadSaved, failure: failure);
  }

  /// 校验登录页拿到的 Cookie；通过时写入本机凭证存储。
  Future<LoginStatus> submitLogin(String platformId, String rawCookie) async {
    final String cookie = rawCookie.trim();
    final LoginStatus status = await registry.checkLogin(platformId, cookie);
    if (status == LoginStatus.valid) {
      await store.saveCookie(platformId, cookie);
    }
    return status;
  }

  Future<void> logout() => store.clearAll();
}
