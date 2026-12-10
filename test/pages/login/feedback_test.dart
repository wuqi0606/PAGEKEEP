/// 登录域测试：P-24 全局横幅排序/合并、登录过期桥接、同步角标与 toast。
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
  group('横幅控制器', () {
    test('按 error > warn > info 排序，最多同显 3 条', () {
      final FeedbackBannerController controller = FeedbackBannerController();
      controller.show(
        const FeedbackBannerSpec(
          type: FeedbackBannerType.syncing,
          platformLabel: 'B站',
          folderIndex: 1,
          folderTotal: 3,
          readCount: 10,
        ),
      );
      controller.show(
        const FeedbackBannerSpec(
          type: FeedbackBannerType.authExpired,
          platformLabel: 'B站',
        ),
      );
      controller.show(
        const FeedbackBannerSpec(
          type: FeedbackBannerType.limit,
          waitTime: '30 分钟',
        ),
      );
      controller.show(
        const FeedbackBannerSpec(type: FeedbackBannerType.unknownWrite),
      );
      expect(controller.banners.length, 3);
      expect(
        controller.banners.map((FeedbackBannerSpec spec) => spec.type).toList(),
        <FeedbackBannerType>[
          FeedbackBannerType.authExpired,
          FeedbackBannerType.limit,
          FeedbackBannerType.unknownWrite,
        ],
      );
    });

    test('同平台同类型合并为一条，不同平台分开', () {
      final FeedbackBannerController controller = FeedbackBannerController();
      controller.show(
        const FeedbackBannerSpec(
          type: FeedbackBannerType.authExpired,
          platformLabel: 'B站',
        ),
      );
      controller.show(
        const FeedbackBannerSpec(
          type: FeedbackBannerType.authExpired,
          platformLabel: 'B站',
        ),
      );
      expect(
        controller.banners
            .where(
              (FeedbackBannerSpec spec) =>
                  spec.type == FeedbackBannerType.authExpired,
            )
            .length,
        1,
      );
      controller.show(
        const FeedbackBannerSpec(
          type: FeedbackBannerType.authExpired,
          platformLabel: '知乎',
        ),
      );
      expect(
        controller.banners
            .where(
              (FeedbackBannerSpec spec) =>
                  spec.type == FeedbackBannerType.authExpired,
            )
            .length,
        2,
      );
    });

    test('收起某类横幅不影响其他类型', () {
      final FeedbackBannerController controller = FeedbackBannerController();
      controller.show(
        const FeedbackBannerSpec(type: FeedbackBannerType.authExpired),
      );
      controller.show(
        const FeedbackBannerSpec(
          type: FeedbackBannerType.limit,
          waitTime: '30 分钟',
        ),
      );
      controller.dismiss(FeedbackBannerType.authExpired);
      expect(controller.contains(FeedbackBannerType.authExpired), isFalse);
      expect(controller.contains(FeedbackBannerType.limit), isTrue);
    });
  });

  group('横幅层', () {
    testWidgets('登录过期横幅显示平台文案并可点击重新登录', (WidgetTester tester) async {
      final FeedbackBannerController banners = FeedbackBannerController();
      final LoginSessionBus bus = LoginSessionBus();
      bool relogin = false;
      final LoginStatusBannerBridge bridge = LoginStatusBannerBridge(
        bus: bus,
        banners: banners,
        onRelogin: () {
          relogin = true;
        },
      );
      bridge.start();
      await tester.pumpWidget(
        _host(
          P24GlobalFeedbackLayer(
            copy: _copy,
            controller: banners,
            onRelogin: () {
              relogin = true;
            },
          ),
        ),
      );
      bus.markExpired(Platform.bilibili);
      await tester.pump();
      expect(find.text(_copy.text('fail.auth_expired')), findsOneWidget);
      await tester.tap(find.text(_copy.text('btn.relogin')));
      expect(relogin, isTrue);
      bridge.dispose();
    });

    testWidgets('多平台过期合并为一条，重登一个平台后恢复单平台文案', (WidgetTester tester) async {
      final FeedbackBannerController banners = FeedbackBannerController();
      final LoginSessionBus bus = LoginSessionBus();
      final LoginStatusBannerBridge bridge = LoginStatusBannerBridge(
        bus: bus,
        banners: banners,
      );
      bridge.start();
      bus.markExpired(Platform.bilibili);
      bus.markExpired(Platform.zhihu);
      await tester.pumpWidget(
        _host(P24GlobalFeedbackLayer(copy: _copy, controller: banners)),
      );
      expect(
        find.text(
          _copy.format('fail.expired_multi', <String, String>{'n': '2'}),
        ),
        findsOneWidget,
      );
      bus.markConnected(Platform.zhihu);
      await tester.pump();
      expect(
        find.text(
          _copy
              .text('fail.auth_expired')
              .replaceFirst('B站', loginPlatformLabel(Platform.bilibili)),
        ),
        findsOneWidget,
      );
      bus.markConnected(Platform.bilibili);
      await tester.pump();
      expect(find.byType(CmpBanner), findsNothing);
      bridge.dispose();
    });

    testWidgets('同步中横幅使用进度占位符，限流横幅带等待时间', (WidgetTester tester) async {
      final FeedbackBannerController banners = FeedbackBannerController();
      await tester.pumpWidget(
        _host(P24GlobalFeedbackLayer(copy: _copy, controller: banners)),
      );
      banners.show(
        const FeedbackBannerSpec(
          type: FeedbackBannerType.syncing,
          platformLabel: '小红书',
          folderIndex: 2,
          folderTotal: 5,
          readCount: 120,
        ),
      );
      await tester.pump();
      expect(
        find.text(
          _copy.format('status.syncing_detail', <String, String>{
            'platform': '小红书',
            'i': '2',
            'n': '5',
            'count': '120',
          }),
        ),
        findsOneWidget,
      );
      banners.show(
        const FeedbackBannerSpec(
          type: FeedbackBannerType.limit,
          waitTime: '30 分钟',
        ),
      );
      await tester.pump();
      expect(
        find.text(
          '${_copy.format('fail.limit_wait', <String, String>{'time': '30 分钟'})} ${_copy.text('fail.limit_note')}',
        ),
        findsOneWidget,
      );
    });

    testWidgets('同步角标按可见性显示', (WidgetTester tester) async {
      await tester.pumpWidget(_host(P24SyncBadge(copy: _copy)));
      expect(find.text(_copy.text('status.syncing')), findsOneWidget);
      await tester.pumpWidget(_host(P24SyncBadge(copy: _copy, visible: false)));
      expect(find.text(_copy.text('status.syncing')), findsNothing);
    });
  });

  group('toast', () {
    testWidgets('toast 2 秒后自动消失', (WidgetTester tester) async {
      final ToastController controller = ToastController();
      await tester.pumpWidget(
        _host(Stack(children: <Widget>[P24ToastHost(controller: controller)])),
      );
      controller.show(_copy.text('toast.failures_copied'));
      await tester.pump();
      expect(find.text(_copy.text('toast.failures_copied')), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text(_copy.text('toast.failures_copied')), findsNothing);
      controller.dispose();
    });
  });
}
