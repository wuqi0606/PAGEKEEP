/// 登录域测试：P-04 WebView 登录六态、能力降级与关闭保留会话。
///
/// WebView 适配器用假实现（不拉起真实内核），回调由测试驱动；真实拦截行为
/// 只能在安卓构建/设备上验，这里覆盖页面状态机与降级路径。
library;

import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/pages/login/login.dart';
import 'package:bookmark_hub/ui/cmp_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'copy_fixture.dart';

final LoginCopy _copy = loadLoginCopy();

Widget _host(Widget child) => MaterialApp(
  theme: buildCmpLightTheme(),
  home: Scaffold(body: child),
);

/// 假 WebView 适配器：记录回调，由测试手动驱动探针/失败事件。
class _FakeAdapter implements LoginWebviewAdapter {
  LoginWebviewCallbacks? callbacks;
  int buildCount = 0;

  @override
  Widget buildView({
    required BuildContext context,
    required Platform platform,
    required Uri url,
    required LoginWebviewCallbacks callbacks,
  }) {
    buildCount++;
    this.callbacks = callbacks;
    return const SizedBox(key: ValueKey<String>('fake-webview'));
  }
}

void main() {
  test('能力判定：安卓/iOS 支持；桌面不支持并给原因（D2 默认假设）', () {
    expect(
      resolveLoginWebviewCapability(isAndroid: true, isIOS: false).supported,
      isTrue,
    );
    expect(
      resolveLoginWebviewCapability(isAndroid: false, isIOS: true).supported,
      isTrue,
    );
    final LoginWebviewCapability desktop = resolveLoginWebviewCapability(
      isAndroid: false,
      isIOS: false,
    );
    expect(desktop.supported, isFalse);
    expect(desktop.badgeKey, 'status.android_only_pc');
    expect(desktop.reasonKey, 'status.android_only_reason');
    expect(desktop.pendingNoteKey, 'guide.pc_pending_note');
    // 测试宿主不是安卓/iOS：默认能力应为不支持，且不假装可用。
    expect(defaultLoginWebviewCapability().supported, isFalse);
  });

  group('P-04 WebView 登录页', () {
    testWidgets('能力不支持时展示禁用角标与原因，不渲染 WebView', (WidgetTester tester) async {
      final _FakeAdapter fake = _FakeAdapter();
      await tester.pumpWidget(
        _host(
          P04WebviewLoginPage(
            copy: _copy,
            platform: Platform.xiaohongshu,
            url: 'https://www.xiaohongshu.com/explore',
            capability: resolveLoginWebviewCapability(
              isAndroid: false,
              isIOS: false,
            ),
            adapter: fake,
          ),
        ),
      );
      expect(
        find.text(_copy.text('status.android_only_reason')),
        findsOneWidget,
      );
      expect(find.text(_copy.text('guide.pc_pending_note')), findsOneWidget);
      expect(fake.buildCount, 0);
    });

    testWidgets('加载中 → 登录成功：汇总横幅、总线置接入并自动关闭', (WidgetTester tester) async {
      final _FakeAdapter fake = _FakeAdapter();
      final LoginSessionBus bus = LoginSessionBus();
      bool loggedIn = false;
      bool closed = false;
      await tester.pumpWidget(
        _host(
          P04WebviewLoginPage(
            copy: _copy,
            platform: Platform.xiaohongshu,
            url: 'https://www.xiaohongshu.com/explore',
            capability: const LoginWebviewCapability.supported(),
            adapter: fake,
            sessionBus: bus,
            successCloseDelay: const Duration(seconds: 1),
            onLoggedIn: () {
              loggedIn = true;
            },
            onClose: () {
              closed = true;
            },
          ),
        ),
      );
      expect(fake.buildCount, 1);
      expect(find.text(_copy.text('guide.webview_loading')), findsWidgets);
      fake.callbacks!.onProbe(LoginProbeVerdict.loggedIn);
      await tester.pump();
      expect(find.text(_copy.text('status.login_success')), findsWidgets);
      expect(bus.stateOf(Platform.xiaohongshu), LoginSessionState.connected);
      await tester.pump(const Duration(seconds: 1));
      expect(loggedIn, isTrue);
      expect(closed, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('验证码页：提示手动完成且不自动绕过', (WidgetTester tester) async {
      final _FakeAdapter fake = _FakeAdapter();
      await tester.pumpWidget(
        _host(
          P04WebviewLoginPage(
            copy: _copy,
            platform: Platform.xiaohongshu,
            url: 'https://www.xiaohongshu.com/explore',
            capability: const LoginWebviewCapability.supported(),
            adapter: fake,
          ),
        ),
      );
      fake.callbacks!.onProbe(LoginProbeVerdict.captcha);
      await tester.pump();
      expect(find.text(_copy.text('fail.captcha_manual')), findsOneWidget);
      expect(find.text(_copy.text('guide.captcha_no_bypass')), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('页内未命中探针超时：降级为拦截失败并给回退动作', (WidgetTester tester) async {
      final _FakeAdapter fake = _FakeAdapter();
      bool fallback = false;
      await tester.pumpWidget(
        _host(
          P04WebviewLoginPage(
            copy: _copy,
            platform: Platform.xiaohongshu,
            url: 'https://www.xiaohongshu.com/explore',
            capability: const LoginWebviewCapability.supported(),
            adapter: fake,
            interceptTimeout: const Duration(seconds: 3),
            onFallbackPhoneLogin: () {
              fallback = true;
            },
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 3));
      expect(find.text(_copy.text('fail.intercept')), findsWidgets);
      expect(find.byKey(const ValueKey<String>('p04-reopen')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('p04-phone-login')));
      expect(fallback, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('页面加载失败：直接降级为拦截失败', (WidgetTester tester) async {
      final _FakeAdapter fake = _FakeAdapter();
      await tester.pumpWidget(
        _host(
          P04WebviewLoginPage(
            copy: _copy,
            platform: Platform.xiaohongshu,
            url: 'https://www.xiaohongshu.com/explore',
            capability: const LoginWebviewCapability.supported(),
            adapter: fake,
          ),
        ),
      );
      fake.callbacks!.onLoadFailed('net::ERR_FAILED');
      await tester.pump();
      expect(find.text(_copy.text('fail.intercept')), findsWidgets);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('用户关闭：保留本次会话（下次继续）并回调关闭', (WidgetTester tester) async {
      final _FakeAdapter fake = _FakeAdapter();
      final LoginSessionBus bus = LoginSessionBus();
      bool closed = false;
      await tester.pumpWidget(
        _host(
          P04WebviewLoginPage(
            copy: _copy,
            platform: Platform.xiaohongshu,
            url: 'https://www.xiaohongshu.com/explore',
            capability: const LoginWebviewCapability.supported(),
            adapter: fake,
            sessionBus: bus,
            onClose: () {
              closed = true;
            },
          ),
        ),
      );
      fake.callbacks!.onProbe(LoginProbeVerdict.unknown);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('p04-close')));
      await tester.pump();
      expect(closed, isTrue);
      expect(bus.hasPendingSession(Platform.xiaohongshu), isTrue);
      expect(
        bus.pendingSessionUrl(Platform.xiaohongshu),
        'https://www.xiaohongshu.com/explore',
      );
      expect(find.text(_copy.text('guide.webview_keep_session')), findsWidgets);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('小红书登录页就绪时展示实测说明', (WidgetTester tester) async {
      final _FakeAdapter fake = _FakeAdapter();
      await tester.pumpWidget(
        _host(
          P04WebviewLoginPage(
            copy: _copy,
            platform: Platform.xiaohongshu,
            url: 'https://www.xiaohongshu.com/explore',
            capability: const LoginWebviewCapability.supported(),
            adapter: fake,
          ),
        ),
      );
      fake.callbacks!.onProbe(LoginProbeVerdict.unknown);
      await tester.pump();
      expect(find.text(_copy.text('guide.xhs_note')), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('离线：展示无法打开与重试', (WidgetTester tester) async {
      final _FakeAdapter fake = _FakeAdapter();
      bool retried = false;
      await tester.pumpWidget(
        _host(
          P04WebviewLoginPage(
            copy: _copy,
            platform: Platform.xiaohongshu,
            url: 'https://www.xiaohongshu.com/explore',
            capability: const LoginWebviewCapability.supported(),
            adapter: fake,
            offline: true,
            onRetry: () {
              retried = true;
            },
          ),
        ),
      );
      expect(find.text(_copy.text('offline.webview')), findsWidgets);
      await tester.tap(find.text(_copy.text('btn.retry')));
      await tester.pump();
      expect(retried, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
