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

/// 本机已登录账号及其平台公开资料（账号面板展示用）。
class SavedPlatformAccount {
  const SavedPlatformAccount({
    required this.platform,
    required this.cookie,
    this.displayName,
    this.avatarUrl,
    this.profileUrl,
  });

  final String platform;
  final String cookie;
  final String? displayName;
  final String? avatarUrl;
  final String? profileUrl;

  SavedPlatformAccount copyWith({
    String? displayName,
    String? avatarUrl,
    String? profileUrl,
  }) {
    return SavedPlatformAccount(
      platform: platform,
      cookie: cookie,
      displayName: displayName ?? this.displayName,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      profileUrl: profileUrl ?? this.profileUrl,
    );
  }
}

/// 账号会话：启动分流、登录校验并保存、退出清除凭证的统一入口。
class AccountSession {
  AccountSession({required this.store, required this.registry});

  final AccountSessionStore store;
  final PlatformRegistry registry;

  /// 读取本机已保存凭证的平台列表（纯本地，不做网络探活）。
  Future<List<String>> savedPlatforms() async {
    final List<String> result = <String>[];
    for (final PlatformDescriptor descriptor in registry.platforms) {
      final String? cookie = await store.loadCookie(descriptor.id);
      if (cookie != null && cookie.trim().isNotEmpty) {
        result.add(descriptor.id);
      }
    }
    return result;
  }

  /// 读取本机已登录账号（含缓存的显示名与可推导的个人中心地址）。
  Future<List<SavedPlatformAccount>> savedAccounts() async {
    final List<SavedPlatformAccount> result = <SavedPlatformAccount>[];
    for (final PlatformDescriptor descriptor in registry.platforms) {
      final String? cookie = await store.loadCookie(descriptor.id);
      if (cookie == null || cookie.trim().isEmpty) continue;
      String? name;
      String? avatarUrl;
      String? profileUrl;
      if (store is AccountProfileStore) {
        final AccountProfileStore profileStore = store as AccountProfileStore;
        try {
          name = await profileStore.loadDisplayName(descriptor.id);
        } catch (_) {
          name = null;
        }
        try {
          avatarUrl = await profileStore.loadAvatarUrl(descriptor.id);
        } catch (_) {
          avatarUrl = null;
        }
        try {
          profileUrl = await profileStore.loadProfileUrl(descriptor.id);
        } catch (_) {
          profileUrl = null;
        }
      }
      result.add(
        SavedPlatformAccount(
          platform: descriptor.id,
          cookie: cookie.trim(),
          displayName: name,
          avatarUrl: avatarUrl,
          profileUrl:
              profileUrl ?? _defaultProfileUrl(descriptor.id, cookie.trim()),
        ),
      );
    }
    return result;
  }

  /// 联网读取某个已登录平台的昵称、头像与个人中心地址。
  Future<SavedPlatformAccount> refreshAccountProfile(
    SavedPlatformAccount account,
  ) async {
    final PlatformAdapter? adapter = registry.adapterFor(
      account.platform,
      account.cookie,
    );
    if (adapter == null) return account;
    PlatformProfile? profile;
    try {
      profile = await adapter.fetchProfile();
    } catch (_) {
      profile = null;
    }
    if (profile == null) return account;
    final String name = (profile.displayName ?? '').trim();
    final String avatarUrl = (profile.avatarUrl ?? '').trim();
    final String profileUrl = profile.profileUrl.trim();
    if (store is AccountProfileStore) {
      final AccountProfileStore profileStore = store as AccountProfileStore;
      try {
        if (name.isNotEmpty) {
          await profileStore.saveDisplayName(account.platform, name);
        }
        if (avatarUrl.isNotEmpty) {
          await profileStore.saveAvatarUrl(account.platform, avatarUrl);
        }
        if (profileUrl.isNotEmpty) {
          await profileStore.saveProfileUrl(account.platform, profileUrl);
        }
      } catch (_) {
        // 资料缓存失败不影响本次账号面板展示。
      }
    }
    return account.copyWith(
      displayName: name.isEmpty ? null : name,
      avatarUrl: avatarUrl.isEmpty ? null : avatarUrl,
      profileUrl: profileUrl.isEmpty ? null : profileUrl,
    );
  }

  static String? _defaultProfileUrl(String platform, String cookie) {
    if (platform == platformBilibili) {
      final String id = _cookieValue(cookie, const <String>['DedeUserID']);
      if (id.isNotEmpty) return 'https://space.bilibili.com/$id';
      return 'https://www.bilibili.com/';
    }
    if (platform == platformXiaoheihe) {
      final String id = _cookieValue(cookie, const <String>[
        'heybox_id',
        'user_heybox_id',
        'userid',
      ]);
      if (id.isNotEmpty) {
        return 'https://www.xiaoheihe.cn/bbs/user_profile_share?user_id=$id';
      }
    }
    if (platform == platformZhihu) return 'https://www.zhihu.com/';
    if (platform == platformXiaohongshu) {
      return 'https://www.xiaohongshu.com/';
    }
    return null;
  }

  static String _cookieValue(String cookieHeader, List<String> names) {
    for (final String part in cookieHeader.split(';')) {
      final int eq = part.indexOf('=');
      if (eq <= 0) continue;
      final String key = part.substring(0, eq).trim().toLowerCase();
      if (names.any((String n) => n.toLowerCase() == key)) {
        return part.substring(eq + 1).trim();
      }
    }
    return '';
  }

  /// 逐个平台探活已保存凭证；明确未登录才清凭证，网络/风控保留。
  Future<StartupProbe> probeSaved() async {
    bool hadSaved = false;
    LoginStatus? failure;
    for (final PlatformDescriptor descriptor in registry.platforms) {
      final String? cookie = await store.loadCookie(descriptor.id);
      if (cookie == null || cookie.trim().isEmpty) continue;
      hadSaved = true;
      final LoginStatus status = await registry.checkLogin(
        descriptor.id,
        cookie.trim(),
      );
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
