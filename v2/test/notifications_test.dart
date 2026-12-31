import 'package:flutter_test/flutter_test.dart';
import 'package:fluent_ui/fluent_ui.dart';

import 'package:bookmarkhub_android/data/db/key_value_store.dart';
import 'package:bookmarkhub_android/domain/notifications/notification_models.dart';
import 'package:bookmarkhub_android/domain/sync/sync_result_models.dart';
import 'support/in_memory_notifications.dart';
import 'package:bookmarkhub_android/features/notifications/notification_settings_page.dart';
import 'package:bookmarkhub_android/features/notifications/notification_strings.dart';
import 'package:bookmarkhub_android/data/notifications/key_value_notification_settings_repository.dart';

class _Scheduled {
  _Scheduled(this.time, this.callback);

  final DateTime time;
  final void Function() callback;
}

class _ManualScheduler implements LimiterScheduler {
  DateTime _now = DateTime(2026, 12, 11, 10);
  final List<_Scheduled> _tasks = <_Scheduled>[];

  @override
  DateTime now() => _now;

  @override
  void schedule(Duration delay, void Function() callback) {
    _tasks.add(_Scheduled(_now.add(delay), callback));
  }

  void advance(Duration duration) {
    _now = _now.add(duration);
    bool ran = true;
    while (ran) {
      ran = false;
      final List<_Scheduled> due =
          _tasks.where((_Scheduled task) => !task.time.isAfter(_now)).toList()
            ..sort((_Scheduled a, _Scheduled b) => a.time.compareTo(b.time));
      for (final _Scheduled task in due) {
        _tasks.remove(task);
        task.callback();
        ran = true;
      }
    }
  }
}

class _MemoryStore implements KeyValueStore {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

void main() {
  group('合并限流', () {
    test('四个数写死：窗口 3 秒 / 最多 10 个单元 / 最小间隔 5 分钟', () {
      expect(MergeLimiter.mergeWindow, const Duration(seconds: 3));
      expect(MergeLimiter.maxUnitsPerNotification, 10);
      expect(MergeLimiter.minInterval, const Duration(minutes: 5));
    });

    test('一次同步 200 条只产生一条合并通知', () {
      final RecordingNotificationGateway gateway =
          RecordingNotificationGateway();
      final _ManualScheduler scheduler = _ManualScheduler();
      final MergeLimiter limiter = MergeLimiter(
        gateway: gateway,
        scheduler: scheduler,
      );

      limiter.recordUnit(batchId: 'b1', success: true, count: 200);
      scheduler.advance(const Duration(seconds: 3));

      expect(gateway.sent, hasLength(1));
      expect(gateway.sent.single.count, 200);
      expect(gateway.sent.single.text, notifDone('B站', 200));
    });

    test('3 秒窗口内多个单元合并成一条', () {
      final RecordingNotificationGateway gateway =
          RecordingNotificationGateway();
      final _ManualScheduler scheduler = _ManualScheduler();
      final MergeLimiter limiter = MergeLimiter(
        gateway: gateway,
        scheduler: scheduler,
      );

      limiter.recordUnit(batchId: 'b1', success: true, count: 10);
      limiter.recordUnit(batchId: 'b2', success: true, count: 20);
      limiter.recordUnit(batchId: 'b3', success: true, count: 30);
      scheduler.advance(const Duration(seconds: 3));

      expect(gateway.sent, hasLength(1));
      expect(gateway.sent.single.text, notifDoneMerged(3, 60));
    });

    test('两次通知至少隔 5 分钟：超窗事件累积补发', () {
      final RecordingNotificationGateway gateway =
          RecordingNotificationGateway();
      final _ManualScheduler scheduler = _ManualScheduler();
      final MergeLimiter limiter = MergeLimiter(
        gateway: gateway,
        scheduler: scheduler,
      );

      limiter.recordUnit(batchId: 'b1', success: true, count: 5);
      scheduler.advance(const Duration(seconds: 3));
      expect(gateway.sent, hasLength(1));

      limiter.recordUnit(batchId: 'b2', success: true, count: 7);
      scheduler.advance(const Duration(seconds: 3));
      expect(gateway.sent, hasLength(1), reason: '5 分钟内不应新发');

      scheduler.advance(const Duration(minutes: 5));
      expect(gateway.sent, hasLength(2));
      expect(gateway.sent.last.count, 7);
    });

    test('失败优先且绝不并入成功通知', () {
      final RecordingNotificationGateway gateway =
          RecordingNotificationGateway();
      final _ManualScheduler scheduler = _ManualScheduler();
      final MergeLimiter limiter = MergeLimiter(
        gateway: gateway,
        scheduler: scheduler,
      );

      limiter.recordUnit(batchId: 'b1', success: true, count: 100);
      limiter.recordUnit(batchId: 'b2', success: false, count: 2);
      scheduler.advance(const Duration(seconds: 3));

      expect(gateway.sent, hasLength(1));
      expect(gateway.sent.single.isFailure, isTrue);
      expect(gateway.sent.single.text, notifFail('B站'));
      expect(gateway.sent.single.text.contains('共 100 条'), isFalse);
    });
  });

  group('点击通知跳转', () {
    test('前台与后台：push 结果页，不清栈', () async {
      final NotificationRouter router = NotificationRouter(
        resultExists: (String _) async => true,
      );
      expect(
        await router.onTap(batchId: 'b1', lifecycle: AppLifecycle.foreground),
        NotificationTapAction.pushResult,
      );
      expect(
        await router.onTap(batchId: 'b1', lifecycle: AppLifecycle.background),
        NotificationTapAction.pushResult,
      );
    });

    test('冷启动：直接以结果页启动', () async {
      final NotificationRouter router = NotificationRouter(
        resultExists: (String _) async => true,
      );
      expect(
        await router.onTap(batchId: 'b1', lifecycle: AppLifecycle.terminated),
        NotificationTapAction.startAtResult,
      );
    });

    test('结果已过期：回收藏箱并提示', () async {
      final NotificationRouter router = NotificationRouter(
        resultExists: (String _) async => false,
      );
      expect(
        await router.onTap(batchId: 'b1', lifecycle: AppLifecycle.foreground),
        NotificationTapAction.homeWithExpiredToast,
      );
    });
  });

  group('权限申请时机与持久化', () {
    test('只在首次同步成功之后申请一次', () async {
      final InMemoryNotificationSettingsRepository settings =
          InMemoryNotificationSettingsRepository();
      final FakeNotificationPermissionGateway permission =
          FakeNotificationPermissionGateway(
            NotificationPermission.notDetermined,
            requestResult: NotificationPermission.granted,
          );
      final NotificationPermissionCoordinator coordinator =
          NotificationPermissionCoordinator(
            settings: settings,
            permission: permission,
          );

      await coordinator.onSyncFinished(SyncOutcomeTier.partial);
      expect(permission.requestCount, 0);
      await coordinator.onSyncFinished(SyncOutcomeTier.success);
      expect(permission.requestCount, 1);
      expect(await settings.hasAskedPermission(), isTrue);
      await coordinator.onSyncFinished(SyncOutcomeTier.success);
      expect(permission.requestCount, 1);
    });

    test('开关状态落库：换一个仓库实例仍读到', () async {
      final _MemoryStore store = _MemoryStore();
      final KeyValueNotificationSettingsRepository first =
          KeyValueNotificationSettingsRepository(store);
      await first.saveEnabled(true);
      await first.markAskedPermission();

      final KeyValueNotificationSettingsRepository second =
          KeyValueNotificationSettingsRepository(store);
      expect(await second.loadEnabled(), isTrue);
      expect(await second.hasAskedPermission(), isTrue);
    });

    testWidgets('权限被拒：开关置灰 + 权限说明 + 去系统设置开启', (WidgetTester tester) async {
      final InMemoryNotificationSettingsRepository settings =
          InMemoryNotificationSettingsRepository(enabled: true);
      final FakeNotificationPermissionGateway permission =
          FakeNotificationPermissionGateway(NotificationPermission.denied);

      await tester.pumpWidget(
        FluentApp(
          home: NotificationSettingsPage(
            settings: settings,
            permission: permission,
            onOpenSystemSettings: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester.widget<ToggleSwitch>(find.byType(ToggleSwitch)).onChanged,
        isNull,
      );
      expect(find.text(notifPermissionOff), findsOneWidget);
      expect(find.text(btnOpenSystemSettings), findsOneWidget);
      expect(find.text(notifDesc), findsNothing);
    });

    testWidgets('打开开关：申请权限成功后持久化并提示', (WidgetTester tester) async {
      final InMemoryNotificationSettingsRepository settings =
          InMemoryNotificationSettingsRepository();
      final FakeNotificationPermissionGateway permission =
          FakeNotificationPermissionGateway(
            NotificationPermission.notDetermined,
            requestResult: NotificationPermission.granted,
          );

      await tester.pumpWidget(
        FluentApp(
          home: NotificationSettingsPage(
            settings: settings,
            permission: permission,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(ToggleSwitch));
      await tester.pumpAndSettle();

      expect(permission.requestCount, 1);
      expect(settings.enabled, isTrue);
      expect(find.text(toastNotifOn), findsOneWidget);
    });
  });
}
