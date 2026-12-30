import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:bookmarkhub_android/data/platform/adapters.dart';
import 'support/legacy_api.dart';
import 'package:bookmarkhub_android/core/http_transport.dart';
import 'package:bookmarkhub_android/features/auth/login_webview.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/data/auth/account_storage.dart';
import 'package:bookmarkhub_android/ui/strings.dart';
import 'package:bookmarkhub_android/app/home_shell.dart';
import 'package:bookmarkhub_android/features/auth/login_page.dart';
import 'support/test_app.dart';

const String _fakeCookie = 'SESSDATA=FAKE_SESS_VALUE_123; bili_jct=FAKE_CSRF';

class _FakeStorage extends AccountStorage {
  _FakeStorage({this.saved, this.zhihuCookie, this.xiaoheiheCookie});

  SavedAccount? saved;
  String? zhihuCookie;
  String? xiaoheiheCookie;
  bool cleared = false;

  @override
  Future<SavedAccount?> load() async => saved;

  @override
  Future<void> save(SavedAccount account) async {
    saved = account;
  }

  @override
  Future<void> clear() async {
    saved = null;
    cleared = true;
  }

  @override
  Future<String?> loadCookie(String platform) async {
    if (platform == platformBilibili) return saved?.cookie;
    if (platform == platformZhihu) return zhihuCookie;
    if (platform == platformXiaoheihe) return xiaoheiheCookie;
    return null;
  }

  @override
  Future<void> saveCookie(String platform, String cookie) async {
    if (platform == platformBilibili) {
      saved = SavedAccount(cookie: cookie, displayName: '已登录');
    }
    if (platform == platformZhihu) zhihuCookie = cookie;
    if (platform == platformXiaoheihe) xiaoheiheCookie = cookie;
  }

  @override
  Future<void> clearCookie(String platform) async {
    if (platform == platformBilibili) saved = null;
    if (platform == platformZhihu) zhihuCookie = null;
    if (platform == platformXiaoheihe) xiaoheiheCookie = null;
  }

  @override
  Future<String?> loadDisplayName(String platform) async => null;

  @override
  Future<void> saveDisplayName(String platform, String name) async {}
}

class _FakeClient extends ApiClient {
  _FakeClient(this.results);

  final List<ProbeResult> results;
  int probeCalls = 0;
  Completer<void>? hold;

  @override
  Future<ProbeResult> probe() async {
    probeCalls++;
    if (hold != null) {
      await hold!.future;
    }
    if (results.isEmpty) {
      return const ProbeResult(ProbeKind.networkError);
    }
    return results.removeAt(0);
  }
}

class _FakeTransport implements HttpTransport {
  _FakeTransport(this.response);
  final HttpTextResponse response;
  final List<Uri> requests = <Uri>[];

  @override
  Future<HttpTextResponse> get(
    Uri url, {
    Map<String, String> headers = const <String, String>{},
  }) async {
    requests.add(url);
    return response;
  }
}

Future<void> _pumpLogin(
  WidgetTester tester,
  _FakeClient client, {
  _FakeStorage? storage,
  String? initialError,
  bool hadSavedCredential = false,
  VoidCallback? onLoggedIn,
  LoginWebLoginOpener? opener,
  HttpTransport? transport,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(useMaterial3: true),
      home: testLoginPage(
        storage: storage ?? _FakeStorage(),
        client: client,
        transport: transport,
        initialError: initialError,
        hadSavedCredential: hadSavedCredential,
        onLoggedIn: onLoggedIn,
        webLoginOpener: opener ??
            (BuildContext context, LoginPlatform platform) async => _fakeCookie,
      ),
    ),
  );
}

Future<void> _tapLogin(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey<String>('login-web-button')));
  await tester.pumpAndSettle();
}

void main() {
  group('启动页探活分流', () {
    testWidgets('冷启动无凭证：先显示启动页，随后进登录页', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: testStartupGate(
            storage: _FakeStorage(),
            client: _FakeClient(<ProbeResult>[]),
          ),
        ),
      );

      // 启动期间有可见界面，不是空白等待。
      expect(find.byType(SplashPage), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.byType(HomePage), findsNothing);
    });

    testWidgets('冷启动有有效凭证：直接进外壳', (WidgetTester tester) async {
      final _FakeStorage storage = _FakeStorage(
        saved: const SavedAccount(cookie: _fakeCookie, displayName: '已登录'),
      );
      final _FakeClient client = _FakeClient(
        <ProbeResult>[const ProbeResult(ProbeKind.valid)],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: testStartupGate(
            storage: storage,
            client: client,
            loadEntries: () async => <FavEntry>[],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(LoginPage), findsNothing);
    });

    testWidgets('冷启动凭证失效（未登录）：进登录页并提示已过期', (WidgetTester tester) async {
      final _FakeStorage storage = _FakeStorage(
        saved: const SavedAccount(cookie: _fakeCookie, displayName: '已登录'),
      );
      final _FakeClient client = _FakeClient(
        <ProbeResult>[const ProbeResult(ProbeKind.notLoggedIn)],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: testStartupGate(
            storage: storage,
            client: client,
            loadEntries: () async => <FavEntry>[],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.text(loginMessageExpired), findsOneWidget);
      expect(storage.saved, isNull);
    });

    testWidgets('冷启动只有知乎有效凭证：直接进外壳，不要求重新登录', (WidgetTester tester) async {
      final _FakeStorage storage = _FakeStorage(zhihuCookie: 'z_c0=VALID');
      final _FakeClient client = _FakeClient(<ProbeResult>[]);
      final _FakeTransport transport = _FakeTransport(
        const HttpTextResponse(
          statusCode: 200,
          body: '{"url_token":"zhihu-user"}',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: testStartupGate(
            storage: storage,
            client: client,
            transport: transport,
            loadEntries: () async => <FavEntry>[],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(LoginPage), findsNothing);
      expect(client.probeCalls, 0);
      expect(storage.zhihuCookie, 'z_c0=VALID');
      expect(transport.requests.single.toString(),
          contains('/api/v4/me'));
    });

    testWidgets('冷启动知乎凭证过期：清知乎凭证并提示已过期', (WidgetTester tester) async {
      final _FakeStorage storage = _FakeStorage(zhihuCookie: 'z_c0=EXPIRED');
      final _FakeClient client = _FakeClient(<ProbeResult>[]);
      final _FakeTransport transport = _FakeTransport(
        const HttpTextResponse(statusCode: 401, body: ''),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: testStartupGate(
            storage: storage,
            client: client,
            transport: transport,
            loadEntries: () async => <FavEntry>[],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.text(loginMessageExpired), findsOneWidget);
      expect(storage.zhihuCookie, isNull);
    });

    testWidgets('冷启动知乎探活网络失败：保留知乎凭证并提示网络失败', (WidgetTester tester) async {
      final _FakeStorage storage = _FakeStorage(zhihuCookie: 'z_c0=KEEP');
      final _FakeClient client = _FakeClient(<ProbeResult>[]);
      final _FakeTransport transport = _FakeTransport(
        const HttpTextResponse(statusCode: 503, body: ''),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: testStartupGate(
            storage: storage,
            client: client,
            transport: transport,
            loadEntries: () async => <FavEntry>[],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.text(loginMessageNetwork), findsOneWidget);
      expect(storage.zhihuCookie, 'z_c0=KEEP');
    });

    testWidgets('冷启动只有小黑盒有效凭证：直接进外壳，不要求重新登录', (WidgetTester tester) async {
      final _FakeStorage storage =
          _FakeStorage(xiaoheiheCookie: 'heybox_id=123; user_pkey=TOKEN');
      final _FakeClient client = _FakeClient(<ProbeResult>[]);
      final _FakeTransport transport = _FakeTransport(
        const HttpTextResponse(
          statusCode: 200,
          body: '{"status":"ok","result":{"total":0}}',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: testStartupGate(
            storage: storage,
            client: client,
            transport: transport,
            loadEntries: () async => <FavEntry>[],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(LoginPage), findsNothing);
      expect(client.probeCalls, 0);
      expect(storage.xiaoheiheCookie, 'heybox_id=123; user_pkey=TOKEN');
      expect(transport.requests.single.host, 'api.xiaoheihe.cn');
      expect(transport.requests.single.path, '/bbs/web/profile/favours');
    });

    testWidgets('冷启动小黑盒凭证过期：清小黑盒凭证并提示已过期', (WidgetTester tester) async {
      final _FakeStorage storage =
          _FakeStorage(xiaoheiheCookie: 'heybox_id=123; user_pkey=EXPIRED');
      final _FakeClient client = _FakeClient(<ProbeResult>[]);
      final _FakeTransport transport = _FakeTransport(
        const HttpTextResponse(
          statusCode: 200,
          body: '{"status":"login","msg":"请先登录"}',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: testStartupGate(
            storage: storage,
            client: client,
            transport: transport,
            loadEntries: () async => <FavEntry>[],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.text(loginMessageExpired), findsOneWidget);
      expect(storage.xiaoheiheCookie, isNull);
    });

    testWidgets('冷启动小黑盒探活网络失败：保留凭证并提示网络失败', (WidgetTester tester) async {
      final _FakeStorage storage =
          _FakeStorage(xiaoheiheCookie: 'heybox_id=123; user_pkey=KEEP');
      final _FakeClient client = _FakeClient(<ProbeResult>[]);
      final _FakeTransport transport = _FakeTransport(
        const HttpTextResponse(
          statusCode: 200,
          body: '{"status":"failed","msg":"验证参数错误"}',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: testStartupGate(
            storage: storage,
            client: client,
            transport: transport,
            loadEntries: () async => <FavEntry>[],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.text(loginMessageNetwork), findsOneWidget);
      expect(storage.xiaoheiheCookie, 'heybox_id=123; user_pkey=KEEP');
    });
  });

  group('应用内登录页校验', () {
    testWidgets('登录页不再提供 Cookie 输入框和粘贴入口', (WidgetTester tester) async {
      await _pumpLogin(tester, _FakeClient(<ProbeResult>[]));

      expect(find.byType(TextField), findsNothing);
      expect(find.text(btnPasteCookieFirst), findsNothing);
      expect(find.text(loginOpenWebView), findsOneWidget);
    });

    testWidgets('应用内登录成功：校验通过后保存凭证并回到外壳', (WidgetTester tester) async {
      final _FakeStorage storage = _FakeStorage();
      final _FakeClient client = _FakeClient(
        <ProbeResult>[const ProbeResult(ProbeKind.valid)],
      );
      bool loggedIn = false;

      await _pumpLogin(
        tester,
        client,
        storage: storage,
        onLoggedIn: () => loggedIn = true,
      );
      await _tapLogin(tester);

      expect(client.probeCalls, 1);
      expect(storage.saved?.cookie, _fakeCookie);
      expect(loggedIn, isTrue);
    });

    testWidgets('用户关闭登录页：不校验、不保存、不报错', (WidgetTester tester) async {
      final _FakeStorage storage = _FakeStorage();
      final _FakeClient client = _FakeClient(<ProbeResult>[]);

      await _pumpLogin(
        tester,
        client,
        storage: storage,
        opener: (BuildContext context, LoginPlatform platform) async => null,
      );
      await _tapLogin(tester);

      expect(client.probeCalls, 0);
      expect(storage.saved, isNull);
      expect(find.byType(LoginPage), findsOneWidget);
    });

    testWidgets('校验中显示 loading、按钮禁用，连点只发一次请求', (WidgetTester tester) async {
      final _FakeStorage storage = _FakeStorage();
      final Completer<void> hold = Completer<void>();
      final _FakeClient client = _FakeClient(
        <ProbeResult>[const ProbeResult(ProbeKind.valid)],
      )..hold = hold;

      await _pumpLogin(tester, client, storage: storage);
      await tester.tap(find.byKey(const ValueKey<String>('login-web-button')));
      await tester.pump();
      await tester.pump();

      expect(find.text(statusValidating), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
                find.byKey(const ValueKey<String>('login-web-button')))
            .onPressed,
        isNull,
      );

      // 校验中再点一次，必须被忽略。
      await tester.tap(
        find.byKey(const ValueKey<String>('login-web-button')),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(client.probeCalls, 1);

      hold.complete();
      await tester.pumpAndSettle();
      expect(storage.saved?.cookie, _fakeCookie);
    });

    testWidgets('打开登录页异常：显示加载失败提示，可再次点击重试', (WidgetTester tester) async {
      final _FakeClient client = _FakeClient(
        <ProbeResult>[const ProbeResult(ProbeKind.valid)],
      );
      bool first = true;
      await _pumpLogin(
        tester,
        client,
        opener: (BuildContext context, LoginPlatform platform) async {
          if (first) {
            first = false;
            throw StateError('webview failed');
          }
          return _fakeCookie;
        },
      );
      await _tapLogin(tester);

      expect(find.text(loginWebFailedText), findsOneWidget);
      expect(client.probeCalls, 0);

      await _tapLogin(tester);
      expect(client.probeCalls, 1);
    });

    testWidgets('四档失败提示：未登录 / 已过期 / 被风控 / 网络失败', (WidgetTester tester) async {
      Future<void> expectFailure(
        ProbeKind kind,
        String expected, {
        bool hadSavedCredential = false,
      }) async {
        final _FakeClient client =
            _FakeClient(<ProbeResult>[ProbeResult(kind)]);
        await _pumpLogin(
          tester,
          client,
          hadSavedCredential: hadSavedCredential,
        );
        await _tapLogin(tester);
        expect(find.text(expected), findsOneWidget);
      }

      await expectFailure(ProbeKind.notLoggedIn, loginMessageNotLoggedIn);
      await expectFailure(ProbeKind.notLoggedIn, loginMessageExpired,
          hadSavedCredential: true);
      await expectFailure(ProbeKind.riskControl, loginMessageRiskControl);
      await expectFailure(ProbeKind.networkError, loginMessageNetwork);
    });

    testWidgets('切换平台后打开对应平台的登录页', (WidgetTester tester) async {
      final _FakeClient client = _FakeClient(<ProbeResult>[]);
      String? openedPlatform;
      await _pumpLogin(
        tester,
        client,
        opener: (BuildContext context, LoginPlatform platform) async {
          openedPlatform = platform.platform;
          return null;
        },
      );

      await tester.tap(find.text(platformZhihuLabel));
      await tester.pump();
      await _tapLogin(tester);

      expect(openedPlatform, platformZhihu);
    });

    testWidgets('切换小黑盒后校验并保存小黑盒凭证', (WidgetTester tester) async {
      final _FakeStorage storage = _FakeStorage();
      final _FakeClient client = _FakeClient(<ProbeResult>[]);
      final _FakeTransport transport = _FakeTransport(
        const HttpTextResponse(
          statusCode: 200,
          body: '{"status":"ok","result":{"total":0}}',
        ),
      );
      await _pumpLogin(
        tester,
        client,
        storage: storage,
        transport: transport,
        opener: (BuildContext context, LoginPlatform platform) async {
          expect(platform.platform, platformXiaoheihe);
          return 'heybox_id=123; user_pkey=TOKEN; x_xhh_tokenid=TOKEN';
        },
      );

      await tester.tap(find.text(platformXiaoheiheLabel));
      await tester.pump();
      await _tapLogin(tester);

      expect(client.probeCalls, 0);
      expect(storage.xiaoheiheCookie, contains('heybox_id=123'));
      expect(transport.requests.single.host, 'api.xiaoheihe.cn');
    });
  });
}