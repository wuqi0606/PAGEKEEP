import 'package:bookmarkhub_android/domain/platform/platform.dart';

/// 平台能力描述（登录顺序与必需 Cookie 字段）。
class PlatformDescriptor {
  const PlatformDescriptor({
    required this.id,
    required this.requiredCookieKeys,
  });

  final String id;
  final List<String> requiredCookieKeys;
}

/// 平台注册表：登录、探活、适配器构造的唯一入口。
class PlatformRegistry {
  PlatformRegistry({
    required Map<String, AdapterFactory> factories,
    List<PlatformDescriptor>? platforms,
  }) : factories = Map<String, AdapterFactory>.unmodifiable(factories),
       platforms = List<PlatformDescriptor>.unmodifiable(
         platforms ??
             const <PlatformDescriptor>[
               PlatformDescriptor(
                 id: platformBilibili,
                 requiredCookieKeys: <String>['SESSDATA'],
               ),
               PlatformDescriptor(
                 id: platformZhihu,
                 requiredCookieKeys: <String>['z_c0'],
               ),
               PlatformDescriptor(
                 id: platformXiaoheihe,
                 requiredCookieKeys: <String>['heybox_id'],
               ),
               PlatformDescriptor(
                 id: platformXiaohongshu,
                 requiredCookieKeys: <String>['web_session'],
               ),
             ],
       );

  final Map<String, AdapterFactory> factories;
  final List<PlatformDescriptor> platforms;

  PlatformDescriptor? descriptorOf(String id) {
    for (final PlatformDescriptor descriptor in platforms) {
      if (descriptor.id == id) return descriptor;
    }
    return null;
  }

  PlatformAdapter? adapterFor(String platformId, String cookie) =>
      factories[platformId]?.call(cookie);

  Future<LoginStatus> checkLogin(String platformId, String cookie) async {
    final PlatformAdapter? adapter = adapterFor(platformId, cookie);
    if (adapter == null) return LoginStatus.networkError;
    return adapter.checkLogin();
  }
}
