import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:bookmarkhub_android/api.dart';
import 'package:bookmarkhub_android/main.dart';
import 'package:bookmarkhub_android/models.dart';
import 'package:bookmarkhub_android/storage.dart';
import 'package:bookmarkhub_android/ui.dart';

const String _fakeCookie = 'SESSDATA=FAKE_SESS_VALUE_123; bili_jct=FAKE_CSRF';

class _FakeStorage extends AccountStorage {
  _FakeStorage({this.saved});

  SavedAccount? saved;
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

Future<void> _pumpLogin(
  WidgetTester tester,
  _FakeClient client, {
  _FakeStorage? storage,
  String? initialError,
  bool hadSavedCredential = false,
  VoidCallback? onLoggedIn,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(useMaterial3: true),
      home: LoginPage(
        storage: storage ?? _FakeStorage(),
        client: client,
        initialError: initialError,
        hadSavedCredential: hadSavedCredential,
        onLoggedIn: onLoggedIn,
      ),
    ),
  );
}

Future<void> _pasteAndSubmit(WidgetTester tester, String cookie) async {
  await tester.enterText(find.byType(TextField), cookie);
  await tester.pump();
  await tester.tap(find.byType(FilledButton));
  await tester.pumpAndSettle();
}

void main() {
  group('启动页探活分流', () {
    testWidgets('冷启动无凭证：先显示启动页，随后进登录页', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: StartupGate(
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
          home: StartupGate(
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
          home: StartupGate(
            storage: storage,
            client: client,
            loadEntries: () async => <FavEntry>[],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.text(loginMessageExpired), findsOneWidget);
      expect(storage.cleared, isTrue);
    });
  });

  group('登录凭证粘贴校验', () {
    testWidgets('粘贴有效 Cookie 校验成功：保存凭证并回到外壳', (WidgetTester tester) async {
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
      await _pasteAndSubmit(tester, _fakeCookie);

      expect(client.probeCalls, 1);
      expect(storage.saved?.cookie, _fakeCookie);
      expect(loggedIn, isTrue);
    });

    testWidgets('校验中显示 loading、按钮禁用，连点只发一次请求', (WidgetTester tester) async {
      final _FakeStorage storage = _FakeStorage();
      final Completer<void> hold = Completer<void>();
      final _FakeClient client = _FakeClient(
        <ProbeResult>[const ProbeResult(ProbeKind.valid)],
      )..hold = hold;

      await _pumpLogin(tester, client, storage: storage);
      await tester.enterText(find.byType(TextField), _fakeCookie);
      await tester.pump();
      await tester.tap(find.byType(FilledButton));
      await tester.pump();

      expect(find.text('正在校验…'), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull);

      // 校验中再点一次，必须被忽略。
      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      expect(client.probeCalls, 1);

      hold.complete();
      await tester.pumpAndSettle();
      expect(storage.saved?.cookie, _fakeCookie);
    });

    testWidgets('输入为空时按钮禁用并提示先粘贴 Cookie', (WidgetTester tester) async {
      await _pumpLogin(tester, _FakeClient(<ProbeResult>[]));

      expect(find.text('先粘贴 Cookie'), findsOneWidget);
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull);
    });

    testWidgets('格式不对：结构错误不发请求，缺 SESSDATA 单独提示', (WidgetTester tester) async {
      final _FakeClient client = _FakeClient(<ProbeResult>[]);
      await _pumpLogin(tester, client);

      await _pasteAndSubmit(tester, '这不是一段 Cookie');
      expect(find.text(loginMessageFormat), findsOneWidget);
      expect(client.probeCalls, 0);

      await _pasteAndSubmit(tester, 'bili_jct=FAKE_CSRF');
      expect(find.text(loginMessageMissingSessdata), findsOneWidget);
      expect(client.probeCalls, 0);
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
        await _pasteAndSubmit(tester, _fakeCookie);
        expect(find.text(expected), findsOneWidget);
      }

      await expectFailure(ProbeKind.notLoggedIn, loginMessageNotLoggedIn);
      await expectFailure(ProbeKind.notLoggedIn, loginMessageExpired,
          hadSavedCredential: true);
      await expectFailure(ProbeKind.riskControl, loginMessageRiskControl);
      await expectFailure(ProbeKind.networkError, loginMessageNetwork);
    });
  });
}
