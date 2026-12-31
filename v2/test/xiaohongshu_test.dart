import 'package:flutter_test/flutter_test.dart';

import 'package:bookmarkhub_android/data/content/xiaohongshu_content.dart';
import 'package:bookmarkhub_android/data/platform/adapters.dart';
import 'package:bookmarkhub_android/data/platform/default_adapter_factories.dart';
import 'package:bookmarkhub_android/domain/auth/credential_store.dart';
import 'package:bookmarkhub_android/domain/content/content_document.dart';
import 'package:bookmarkhub_android/domain/content/content_source.dart';
import 'package:bookmarkhub_android/domain/platform/xiaohongshu_web.dart';
import 'package:bookmarkhub_android/features/auth/login_webview.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'fake_transport.dart';
import 'support/in_memory_content_cache.dart';

class _FakeXiaohongshuGateway implements XiaohongshuWebGateway {
  XiaohongshuWebState accountState = XiaohongshuWebState.ok;
  String? userId = 'u123';
  String? displayName = '小红薯';
  String? avatarUrl = 'https://img.example/avatar.jpg';
  XiaohongshuWebFavorites favorites = const XiaohongshuWebFavorites(
    state: XiaohongshuWebState.ok,
    notes: <XiaohongshuWebNote>[
      XiaohongshuWebNote(
        noteId: '66aa11bb',
        title: '周末露营清单',
        coverUrl: 'https://img.example/cover.jpg',
        authorName: '阿蓝',
        authorId: 'author1',
        summary: '装备与路线',
        collectedAtMs: 1798700000000,
      ),
    ],
  );
  XiaohongshuWebNoteResult noteResult = const XiaohongshuWebNoteResult(
    state: XiaohongshuWebState.ok,
    detail: XiaohongshuWebNoteDetail(
      noteId: '66aa11bb',
      title: '周末露营清单',
      authorName: '阿蓝',
      desc: '第一条说明\n第二条说明',
      images: <String>['https://img.example/1.jpg', 'https://img.example/2.jpg'],
      likes: '1.2万',
      collects: '345',
      comments: '88',
      sourceUrl: 'https://www.xiaohongshu.com/explore/66aa11bb',
    ),
  );
  bool throwOnInspect = false;
  int inspectCalls = 0;
  int favoriteCalls = 0;

  @override
  Future<XiaohongshuWebAccount> inspect(String cookie) async {
    inspectCalls++;
    if (throwOnInspect) throw StateError('webview unavailable');
    if (accountState == XiaohongshuWebState.ok) {
      return XiaohongshuWebAccount(
        state: XiaohongshuWebState.ok,
        userId: userId,
        displayName: displayName,
        avatarUrl: avatarUrl,
      );
    }
    return XiaohongshuWebAccount.failed(accountState);
  }

  @override
  Future<XiaohongshuWebFavorites> fetchFavorites({
    required String cookie,
    required String userId,
    String folderId = xiaohongshuFavFolderId,
    int maxItems = 1000,
  }) async {
    favoriteCalls++;
    return favorites;
  }

  @override
  Future<XiaohongshuWebNoteResult> fetchNote({
    required String cookie,
    required String noteId,
    required String url,
  }) async => noteResult;
}

class _FakeCredentials implements CredentialStore {
  _FakeCredentials(this.cookies);

  final Map<String, String> cookies;

  @override
  Future<String?> loadCookie(String platform) async => cookies[platform];
}

void main() {
  group('小红书适配器（无头 WebView 网关）', () {
    test('登录态、账号资料、收藏夹与条目映射', () async {
      final _FakeXiaohongshuGateway gateway = _FakeXiaohongshuGateway();
      final XiaohongshuAdapter adapter = XiaohongshuAdapter(
        cookie: 'web_session=abc; a1=def',
        gateway: gateway,
        isAndroid: false,
      );

      expect(await adapter.checkLogin(), LoginStatus.valid);
      final PlatformProfile? profile = await adapter.fetchProfile();
      expect(profile, isNotNull);
      expect(profile!.displayName, '小红薯');
      expect(profile.avatarUrl, 'https://img.example/avatar.jpg');
      expect(
        profile.profileUrl,
        'https://www.xiaohongshu.com/user/profile/u123',
      );
      expect(gateway.inspectCalls, 1, reason: '同一适配器内探活结果可复用');

      final List<RemoteFolder> folders = await adapter.listFolders();
      expect(folders, hasLength(1));
      expect(folders.single.id, xiaohongshuFavFolderId);
      expect(folders.single.name, xiaohongshuFavFolderName);

      final List<PlatformItem> items = await adapter.fetchItems(folders.single);
      expect(items, hasLength(1));
      final PlatformItem item = items.single;
      expect(item.platform, platformXiaohongshu);
      expect(item.nativeId, '66aa11bb');
      expect(item.title, '周末露营清单');
      expect(item.coverUrl, 'https://img.example/cover.jpg');
      expect(item.authorName, '阿蓝');
      expect(item.authorUrl, 'https://www.xiaohongshu.com/user/profile/author1');
      expect(item.url, 'https://www.xiaohongshu.com/explore/66aa11bb');
      expect(item.jumpUrl, 'https://www.xiaohongshu.com/explore/66aa11bb');
      expect(item.collectedAt, isNotNull);
      expect(item.timeConfidence, 'exact');
      expect(item.sourceFolderId, xiaohongshuFavFolderId);
      expect(item.extra['type'], 'note');
    });

    test('收藏条目保留 xsecToken 并拼进详情地址，避免打开时被跳安全验证', () async {
      final _FakeXiaohongshuGateway gateway = _FakeXiaohongshuGateway()
        ..favorites = const XiaohongshuWebFavorites(
          state: XiaohongshuWebState.ok,
          notes: <XiaohongshuWebNote>[
            XiaohongshuWebNote(
              noteId: '66aa11bb',
              title: '周末露营清单',
              xsecToken: 'AB+cd/ef==',
            ),
          ],
        );
      final XiaohongshuAdapter adapter = XiaohongshuAdapter(
        cookie: 'web_session=abc',
        gateway: gateway,
        isAndroid: false,
      );
      final PlatformItem item = (await adapter.fetchItems(
        const RemoteFolder(id: xiaohongshuFavFolderId, name: xiaohongshuFavFolderName),
      )).single;
      expect(
        item.url,
        'https://www.xiaohongshu.com/explore/66aa11bb?xsec_token=AB%2Bcd%2Fef%3D%3D&xsec_source=pc_collect',
      );
      expect(item.extra['xsecToken'], 'AB+cd/ef==');
    });

    test('安卓端跳转地址使用 xhsdiscover scheme', () async {
      final XiaohongshuAdapter adapter = XiaohongshuAdapter(
        cookie: 'web_session=abc',
        gateway: _FakeXiaohongshuGateway(),
        isAndroid: true,
      );
      final List<PlatformItem> items = await adapter.fetchItems(
        const RemoteFolder(id: xiaohongshuFavFolderId, name: xiaohongshuFavFolderName),
      );
      expect(items.single.jumpUrl, 'xhsdiscover://item/66aa11bb');
    });

    test('缺少 web_session 直接判未登录，不打开页面', () async {
      final _FakeXiaohongshuGateway gateway = _FakeXiaohongshuGateway();
      final XiaohongshuAdapter adapter = XiaohongshuAdapter(
        cookie: 'a1=def',
        gateway: gateway,
      );
      expect(await adapter.checkLogin(), LoginStatus.notLoggedIn);
      expect(gateway.inspectCalls, 0);
    });

    test('网关返回风控 / 未登录 / 异常时映射到统一登录态', () async {
      final _FakeXiaohongshuGateway gateway = _FakeXiaohongshuGateway();
      gateway.accountState = XiaohongshuWebState.riskControl;
      expect(
        await XiaohongshuAdapter(
          cookie: 'web_session=abc',
          gateway: gateway,
        ).checkLogin(),
        LoginStatus.riskControl,
      );

      gateway.accountState = XiaohongshuWebState.notLoggedIn;
      expect(
        await XiaohongshuAdapter(
          cookie: 'web_session=abc',
          gateway: gateway,
        ).checkLogin(),
        LoginStatus.notLoggedIn,
      );

      final _FakeXiaohongshuGateway broken = _FakeXiaohongshuGateway()
        ..throwOnInspect = true;
      expect(
        await XiaohongshuAdapter(
          cookie: 'web_session=abc',
          gateway: broken,
        ).checkLogin(),
        LoginStatus.networkError,
      );
    });

    test('收藏页风控时 fetchPage 返回空而不崩溃', () async {
      final _FakeXiaohongshuGateway gateway = _FakeXiaohongshuGateway()
        ..favorites = const XiaohongshuWebFavorites(
          state: XiaohongshuWebState.riskControl,
        );
      final XiaohongshuAdapter adapter = XiaohongshuAdapter(
        cookie: 'web_session=abc',
        gateway: gateway,
      );
      final FetchPage page = await adapter.fetchPage(
        const RemoteFolder(id: xiaohongshuFavFolderId, name: xiaohongshuFavFolderName),
        1,
      );
      expect(page.items, isEmpty);
      expect(page.hasMore, isFalse);
    });

    test('默认工厂注入网关后注册小红书适配器', () {
      final Map<String, AdapterFactory> factories = defaultAdapterFactories(
        FakeTransport(const <(String, FakeResponse)>[]),
        xiaohongshuGateway: _FakeXiaohongshuGateway(),
      );
      final PlatformAdapter? adapter = factories[platformXiaohongshu]?.call(
        'web_session=abc',
      );
      expect(adapter, isA<XiaohongshuAdapter>());
      expect(adapter!.platform, platformXiaohongshu);
    });
  });

  group('小红书正文内容源', () {
    test('详情转统一内容模型并缓存', () async {
      final _FakeXiaohongshuGateway gateway = _FakeXiaohongshuGateway();
      final InMemoryContentCache cache = InMemoryContentCache();
      final XiaohongshuContentService service = XiaohongshuContentService(
        cache: cache,
        gateway: gateway,
        cookieOverride: 'web_session=abc',
      );

      final ContentDocument doc = await service.fetch(
        const ContentTarget(
          itemId: 'item-1',
          nativeId: '66aa11bb',
          sourceUrl: 'https://www.xiaohongshu.com/explore/66aa11bb',
        ),
      );
      expect(doc.platform, platformXiaohongshu);
      expect(doc.contentType, 'note');
      expect(doc.title, '周末露营清单');
      expect(doc.author.name, '阿蓝');
      expect(doc.metrics.voteCount, 12000);
      expect(doc.metrics.commentCount, 88);
      expect(doc.blocks.whereType<ParagraphBlock>(), hasLength(2));
      expect(doc.blocks.whereType<ImageBlock>(), hasLength(2));
      expect(doc.sourceUrl, 'https://www.xiaohongshu.com/explore/66aa11bb');

      final ContentDocument? cached = await service.cached('item-1');
      expect(cached, isNotNull);
      expect(cached!.title, '周末露营清单');
    });

    test('未登录 / 风控 / 空正文分别映射到统一失败类型', () async {
      final InMemoryContentCache cache = InMemoryContentCache();
      final _FakeXiaohongshuGateway gateway = _FakeXiaohongshuGateway();
      final XiaohongshuContentService service = XiaohongshuContentService(
        cache: cache,
        gateway: gateway,
        cookieOverride: 'web_session=abc',
      );
      const ContentTarget target = ContentTarget(
        itemId: 'item-2',
        nativeId: '66aa11bb',
      );

      gateway.noteResult = const XiaohongshuWebNoteResult(
        state: XiaohongshuWebState.notLoggedIn,
      );
      await expectLater(
        service.fetch(target),
        throwsA(
          isA<ContentException>().having(
            (ContentException e) => e.kind,
            'kind',
            ContentFailureKind.authRequired,
          ),
        ),
      );

      gateway.noteResult = const XiaohongshuWebNoteResult(
        state: XiaohongshuWebState.riskControl,
      );
      await expectLater(
        service.fetch(target),
        throwsA(
          isA<ContentException>().having(
            (ContentException e) => e.kind,
            'kind',
            ContentFailureKind.riskControl,
          ),
        ),
      );

      gateway.noteResult = const XiaohongshuWebNoteResult(
        state: XiaohongshuWebState.ok,
      );
      await expectLater(
        service.fetch(target),
        throwsA(
          isA<ContentException>().having(
            (ContentException e) => e.kind,
            'kind',
            ContentFailureKind.empty,
          ),
        ),
      );
    });

    test('凭证缺失直接判需要登录，不打开详情页', () async {
      final _FakeXiaohongshuGateway gateway = _FakeXiaohongshuGateway();
      final XiaohongshuContentService service = XiaohongshuContentService(
        cache: InMemoryContentCache(),
        gateway: gateway,
        credentials: _FakeCredentials(const <String, String>{}),
      );
      await expectLater(
        service.fetch(const ContentTarget(itemId: 'x', nativeId: 'n')),
        throwsA(
          isA<ContentException>().having(
            (ContentException e) => e.kind,
            'kind',
            ContentFailureKind.authRequired,
          ),
        ),
      );
    });
  });

  group('小红书登录配置', () {
    test('官方登录页、Cookie 域名与必需字段已登记', () {
      expect(loginWebUrls[platformXiaohongshu], 'https://www.xiaohongshu.com/login');
      expect(
        loginWebCookieHosts[platformXiaohongshu],
        contains('https://www.xiaohongshu.com'),
      );
      expect(loginWebAuthCookies[platformXiaohongshu], contains('web_session'));
      expect(
        loginWebAuthCookieGroups[platformXiaohongshu],
        <List<String>>[
          <String>['web_session'],
          <String>['a1'],
        ],
      );
      final List<Cookie> cookies = <Cookie>[
        Cookie(name: 'web_session', value: 'x'),
        Cookie(name: 'a1', value: 'y'),
      ];
      expect(hasLoginAuthCookie(platformXiaohongshu, cookies), isTrue);
      expect(
        hasLoginAuthCookie(platformXiaohongshu, <Cookie>[
          Cookie(name: 'web_session', value: 'x'),
        ]),
        isFalse,
      );
    });
  });
}
