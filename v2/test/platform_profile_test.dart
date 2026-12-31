import 'package:bookmarkhub_android/data/platform/bilibili_adapter.dart';
import 'package:bookmarkhub_android/data/platform/default_adapter_factories.dart';
import 'package:bookmarkhub_android/data/platform/xiaoheihe_adapter.dart';
import 'package:bookmarkhub_android/data/platform/zhihu_adapter.dart';
import 'package:bookmarkhub_android/domain/auth/account_session.dart';
import 'package:bookmarkhub_android/domain/auth/credential_store.dart';
import 'package:bookmarkhub_android/domain/platform/platform.dart';
import 'package:bookmarkhub_android/domain/platform/platform_registry.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_transport.dart';

class _MemProfileStore implements AccountSessionStore, AccountProfileStore {
  _MemProfileStore(this.cookies);

  final Map<String, String> cookies;
  final Map<String, String> names = <String, String>{};
  final Map<String, String> avatars = <String, String>{};
  final Map<String, String> urls = <String, String>{};

  @override
  Future<String?> loadCookie(String platform) async => cookies[platform];

  @override
  Future<void> saveCookie(String platform, String cookie) async {
    cookies[platform] = cookie;
  }

  @override
  Future<void> clearCookie(String platform) async {
    cookies.remove(platform);
    names.remove(platform);
    avatars.remove(platform);
    urls.remove(platform);
  }

  @override
  Future<void> clearAll() async {
    cookies.clear();
    names.clear();
    avatars.clear();
    urls.clear();
  }

  @override
  Future<String?> loadDisplayName(String platform) async => names[platform];

  @override
  Future<String?> loadAvatarUrl(String platform) async => avatars[platform];

  @override
  Future<String?> loadProfileUrl(String platform) async => urls[platform];

  @override
  Future<void> saveDisplayName(String platform, String name) async {
    names[platform] = name;
  }

  @override
  Future<void> saveAvatarUrl(String platform, String url) async {
    avatars[platform] = url;
  }

  @override
  Future<void> saveProfileUrl(String platform, String url) async {
    urls[platform] = url;
  }
}

AccountSession _session(_MemProfileStore store, FakeTransport transport) =>
    AccountSession(
      store: store,
      registry: PlatformRegistry(factories: defaultAdapterFactories(transport)),
    );

void main() {
  test('B站账号资料解析出昵称、头像与个人空间', () async {
    final FakeTransport transport = FakeTransport(<(String, FakeResponse)>[
      (
        'api.bilibili.com/x/web-interface/nav',
        FakeResponse.json(<String, Object?>{
          'code': 0,
          'data': <String, Object?>{
            'isLogin': true,
            'mid': 12345,
            'uname': '测试用户',
            'face': 'https://i0.hdslb.com/face.jpg',
          },
        }),
      ),
    ]);
    final PlatformProfile? profile = await BilibiliAdapter(
      transport: transport,
      cookie: 'SESSDATA=x',
      isAndroid: false,
    ).fetchProfile();

    expect(profile, isNotNull);
    expect(profile!.platform, platformBilibili);
    expect(profile.displayName, '测试用户');
    expect(profile.avatarUrl, 'https://i0.hdslb.com/face.jpg');
    expect(profile.profileUrl, 'https://space.bilibili.com/12345');
  });

  test('知乎账号资料解析出昵称、头像与个人主页', () async {
    final FakeTransport transport = FakeTransport(<(String, FakeResponse)>[
      (
        'www.zhihu.com/api/v4/me',
        FakeResponse.json(<String, Object?>{
          'name': '知乎用户',
          'url_token': 'zhihu-test',
          'avatar': <String, Object?>{'url': 'https://pic.zhihu.com/a.jpg'},
        }),
      ),
    ]);
    final PlatformProfile? profile = await ZhihuAdapter(
      transport: transport,
      cookie: 'z_c0=VALID',
      isAndroid: false,
    ).fetchProfile();

    expect(profile, isNotNull);
    expect(profile!.platform, platformZhihu);
    expect(profile.displayName, '知乎用户');
    expect(profile.avatarUrl, 'https://pic.zhihu.com/a.jpg');
    expect(profile.profileUrl, 'https://www.zhihu.com/people/zhihu-test');
  });

  test('小黑盒账号资料解析出昵称、头像与个人主页', () async {
    final FakeTransport transport = FakeTransport(<(String, FakeResponse)>[
      (
        '/bbs/app/profile/user/profile',
        FakeResponse.json(<String, Object?>{
          'result': <String, Object?>{
            'account_detail': <String, Object?>{
              'username': '盒友',
              'avatar': 'https://cdn.xiaoheihe.com/a.jpg',
            },
          },
        }),
      ),
    ]);
    final PlatformProfile? profile = await XiaoheiheAdapter(
      transport: transport,
      cookie: 'heybox_id=123; user_pkey=TOKEN',
      isAndroid: false,
    ).fetchProfile();

    expect(profile, isNotNull);
    expect(profile!.platform, platformXiaoheihe);
    expect(profile.displayName, '盒友');
    expect(profile.avatarUrl, 'https://cdn.xiaoheihe.com/a.jpg');
    expect(
      profile.profileUrl,
      'https://www.xiaoheihe.cn/bbs/user_profile_share?user_id=123',
    );
  });

  test('B站个人中心地址可从 Cookie 的 DedeUserID 直接推导', () async {
    final _MemProfileStore store = _MemProfileStore(<String, String>{
      platformBilibili: 'SESSDATA=x; DedeUserID=778899',
    });
    final AccountSession session = _session(
      store,
      FakeTransport(const <(String, FakeResponse)>[]),
    );

    final List<SavedPlatformAccount> accounts = await session.savedAccounts();

    expect(accounts, hasLength(1));
    expect(accounts.first.profileUrl, 'https://space.bilibili.com/778899');
  });

  test('刷新资料后缓存头像与个人中心地址，下次启动直接可跳转', () async {
    final FakeTransport transport = FakeTransport(<(String, FakeResponse)>[
      (
        'www.zhihu.com/api/v4/me',
        FakeResponse.json(<String, Object?>{
          'name': '知乎用户',
          'url_token': 'zhihu-test',
          'avatar': <String, Object?>{'url': 'https://pic.zhihu.com/a.jpg'},
        }),
      ),
    ]);
    final _MemProfileStore store = _MemProfileStore(<String, String>{
      platformZhihu: 'z_c0=VALID',
    });
    final AccountSession session = _session(store, transport);

    final List<SavedPlatformAccount> initial = await session.savedAccounts();
    expect(initial.first.profileUrl, 'https://www.zhihu.com/');

    final SavedPlatformAccount updated = await session.refreshAccountProfile(
      initial.first,
    );
    expect(updated.displayName, '知乎用户');
    expect(updated.profileUrl, 'https://www.zhihu.com/people/zhihu-test');
    expect(store.avatars[platformZhihu], 'https://pic.zhihu.com/a.jpg');
    expect(
      store.urls[platformZhihu],
      'https://www.zhihu.com/people/zhihu-test',
    );

    // 新会话（模拟重启）不联网也能拿到缓存头像与个人中心地址。
    final AccountSession restarted = _session(
      store,
      FakeTransport(const <(String, FakeResponse)>[]),
    );
    final List<SavedPlatformAccount> cached = await restarted.savedAccounts();
    expect(cached.first.avatarUrl, 'https://pic.zhihu.com/a.jpg');
    expect(cached.first.profileUrl, 'https://www.zhihu.com/people/zhihu-test');
  });
}
