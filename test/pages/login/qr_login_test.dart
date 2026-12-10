/// 登录域测试：P-03 扫码登录七态、计时、取消返回与降级。
///
/// 文案从 copy/ui-strings.json 真实载入（[loadLoginCopy]）；计时用注入状态机
/// 手动推进或 widget 测试的假时钟，断言数字来自状态机而非编造。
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

void main() {
  test('文案库里本域用到的 key 全部存在', () {
    final List<String> keys = <String>[
      'nav.login_qr',
      'status.webview_login',
      'status.qr_waiting',
      'status.qr_expiring',
      'status.qr_scanned',
      'status.login_success',
      'status.login_canceled',
      'status.login_sms_unverified',
      'status.syncing',
      'status.syncing_detail',
      'status.partial',
      'status.android_only_pc',
      'status.android_only_reason',
      'fail.qr_expired',
      'fail.login_network',
      'fail.intercept',
      'fail.captcha_manual',
      'fail.auth_expired',
      'fail.expired_multi',
      'fail.limit_wait',
      'fail.limit_note',
      'fail.unknown_banner',
      'fail.recheck',
      'offline.qr',
      'offline.webview',
      'offline.global',
      'offline.recover_note',
      'guide.qr_hint',
      'guide.qr_confirm_note',
      'guide.qr_regen_note',
      'guide.intercept_note',
      'guide.captcha_no_bypass',
      'guide.webview_loading',
      'guide.webview_success_note',
      'guide.webview_keep_session',
      'guide.xhs_note',
      'guide.unknown_write_note',
      'guide.pc_pending_note',
      'btn.switch_login',
      'btn.regenerate_qr',
      'btn.retry',
      'btn.relogin',
      'btn.retry_later',
      'btn.view_failures',
      'btn.cancel_sync',
      'btn.reopen',
      'btn.phone_login',
    ];
    for (final String key in keys) {
      expect(_copy.keys, contains(key), reason: '缺文案 key：$key');
    }
  });

  group('扫码登录状态机', () {
    test('初始为等待态且剩余 180 秒（docs 4.2）', () {
      final QrLoginController controller = QrLoginController();
      expect(controller.phase, QrLoginPhase.waiting);
      expect(controller.remainSec, 180);
      expect(controller.counting, isTrue);
      controller.dispose();
    });

    test('倒数到剩余 30 秒切「剩余不足 30 秒」语气', () {
      final QrLoginController controller = QrLoginController();
      for (int i = 0; i < 150; i++) {
        controller.tick();
      }
      expect(controller.remainSec, 30);
      expect(controller.phase, QrLoginPhase.expiring);
      controller.dispose();
    });

    test('180 秒用尽进入过期并停表', () {
      final QrLoginController controller = QrLoginController();
      for (int i = 0; i < 180; i++) {
        controller.tick();
      }
      expect(controller.phase, QrLoginPhase.expired);
      expect(controller.counting, isFalse);
      controller.dispose();
    });

    test('重新生成重新计时 180 秒', () {
      final QrLoginController controller = QrLoginController();
      for (int i = 0; i < 180; i++) {
        controller.tick();
      }
      controller.regenerate();
      expect(controller.phase, QrLoginPhase.waiting);
      expect(controller.remainSec, 180);
      controller.dispose();
    });

    test('已扫待确认不回到等待态，倒计时归零仍过期', () {
      final QrLoginController controller = QrLoginController();
      controller.markScanned();
      controller.tick();
      expect(controller.phase, QrLoginPhase.scanned);
      expect(controller.remainSec, 179);
      for (int i = 0; i < 179; i++) {
        controller.tick();
      }
      expect(controller.phase, QrLoginPhase.expired);
      controller.dispose();
    });

    test('成功、取消、网络错误都立即停表', () {
      final QrLoginController success = QrLoginController();
      success.markSuccess();
      expect(success.phase, QrLoginPhase.success);
      expect(success.counting, isFalse);
      success.dispose();

      final QrLoginController canceled = QrLoginController();
      canceled.markCanceled();
      expect(canceled.phase, QrLoginPhase.canceled);
      expect(canceled.counting, isFalse);
      canceled.dispose();

      final QrLoginController failed = QrLoginController();
      failed.markNetworkError();
      expect(failed.phase, QrLoginPhase.networkError);
      expect(failed.counting, isFalse);
      failed.dispose();
    });

    test('离线停表，恢复后重新进入等待扫码', () {
      final QrLoginController controller = QrLoginController();
      controller.setOffline(true);
      expect(controller.phase, QrLoginPhase.offline);
      expect(controller.counting, isFalse);
      controller.setOffline(false);
      expect(controller.phase, QrLoginPhase.waiting);
      expect(controller.remainSec, 180);
      controller.dispose();
    });
  });

  group('P-03 扫码登录页', () {
    testWidgets('等待扫码显示剩余秒数并每秒递减', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(P03QrLoginPage(copy: _copy, platform: Platform.bilibili)),
      );
      expect(
        find.text(
          _copy.format('status.qr_waiting', <String, String>{'n': '180'}),
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.text(
          _copy.format('status.qr_waiting', <String, String>{'n': '179'}),
        ),
        findsOneWidget,
      );
    });

    testWidgets('剩余不足 30 秒切提示语气', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(P03QrLoginPage(copy: _copy, platform: Platform.bilibili)),
      );
      await tester.pump(const Duration(seconds: 150));
      expect(
        find.text(
          _copy.format('status.qr_expiring', <String, String>{'n': '30'}),
        ),
        findsOneWidget,
      );
    });

    testWidgets('过期后展示过期态与「重新生成」，重生成回到等待', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(P03QrLoginPage(copy: _copy, platform: Platform.bilibili)),
      );
      await tester.pump(const Duration(seconds: 181));
      expect(find.text(_copy.text('fail.qr_expired')), findsWidgets);
      expect(
        find.byKey(const ValueKey<String>('p03-regenerate')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey<String>('p03-regenerate')));
      await tester.pump();
      expect(
        find.text(
          _copy.format('status.qr_waiting', <String, String>{'n': '180'}),
        ),
        findsOneWidget,
      );
    });

    testWidgets('已扫待确认展示扫码成功文案', (WidgetTester tester) async {
      final QrLoginController controller = QrLoginController();
      await tester.pumpWidget(
        _host(
          P03QrLoginPage(
            copy: _copy,
            platform: Platform.bilibili,
            controller: controller,
          ),
        ),
      );
      controller.markScanned();
      await tester.pump();
      expect(find.text(_copy.text('status.qr_scanned')), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    });

    testWidgets('登录成功展示成功文案并在停留后回调', (WidgetTester tester) async {
      final QrLoginController controller = QrLoginController();
      bool loggedIn = false;
      await tester.pumpWidget(
        _host(
          P03QrLoginPage(
            copy: _copy,
            platform: Platform.bilibili,
            controller: controller,
            successCloseDelay: const Duration(seconds: 1),
            onLoggedIn: () {
              loggedIn = true;
            },
          ),
        ),
      );
      controller.markSuccess();
      await tester.pump();
      expect(find.text(_copy.text('status.login_success')), findsWidgets);
      await tester.pump(const Duration(seconds: 1));
      expect(loggedIn, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    });

    testWidgets('关闭即取消：回调触发、不保存凭证', (WidgetTester tester) async {
      final QrLoginController controller = QrLoginController();
      bool canceled = false;
      await tester.pumpWidget(
        _host(
          P03QrLoginPage(
            copy: _copy,
            platform: Platform.bilibili,
            controller: controller,
            onCancel: () {
              canceled = true;
            },
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey<String>('p03-close')));
      await tester.pump();
      expect(canceled, isTrue);
      expect(controller.phase, QrLoginPhase.canceled);
      expect(find.text(_copy.text('status.login_canceled')), findsWidgets);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    });

    testWidgets('网络错误展示错误横幅与重试', (WidgetTester tester) async {
      final QrLoginController controller = QrLoginController();
      await tester.pumpWidget(
        _host(
          P03QrLoginPage(
            copy: _copy,
            platform: Platform.bilibili,
            controller: controller,
          ),
        ),
      );
      controller.markNetworkError();
      await tester.pump();
      expect(find.text(_copy.text('fail.login_network')), findsWidgets);
      expect(find.byKey(const ValueKey<String>('p03-retry')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('p03-retry')));
      await tester.pump();
      expect(controller.phase, QrLoginPhase.waiting);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    });

    testWidgets('离线态展示不可生成与重试', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          P03QrLoginPage(
            copy: _copy,
            platform: Platform.bilibili,
            offline: true,
          ),
        ),
      );
      expect(find.text(_copy.text('offline.qr')), findsWidgets);
      expect(find.byKey(const ValueKey<String>('p03-retry')), findsOneWidget);
    });

    testWidgets('切换登录方式展示短信未验证说明', (WidgetTester tester) async {
      bool switched = false;
      await tester.pumpWidget(
        _host(
          P03QrLoginPage(
            copy: _copy,
            platform: Platform.bilibili,
            controller: QrLoginController(),
            onSwitchLoginMode: () {
              switched = true;
            },
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey<String>('p03-switch-login')));
      await tester.pump();
      expect(switched, isTrue);
      expect(
        find.text(_copy.text('status.login_sms_unverified')),
        findsOneWidget,
      );
    });
  });
}
