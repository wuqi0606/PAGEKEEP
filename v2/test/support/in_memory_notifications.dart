import 'package:bookmarkhub_android/domain/notifications/notification_models.dart';

class FakeNotificationPermissionGateway
    implements NotificationPermissionGateway {
  FakeNotificationPermissionGateway(this.permission, {this.requestResult});

  NotificationPermission permission;

  /// request() 返回的结果；为空时返回当前 permission。
  NotificationPermission? requestResult;
  int requestCount = 0;

  @override
  Future<NotificationPermission> check() async => permission;

  @override
  Future<NotificationPermission> request() async {
    requestCount++;
    final NotificationPermission result = requestResult ?? permission;
    permission = result;
    return result;
  }
}

class InMemoryNotificationSettingsRepository
    implements NotificationSettingsRepository {
  InMemoryNotificationSettingsRepository({this.enabled = false});

  bool enabled;
  bool asked = false;

  @override
  Future<bool> loadEnabled() async => enabled;

  @override
  Future<void> saveEnabled(bool value) async => enabled = value;

  @override
  Future<bool> hasAskedPermission() async => asked;

  @override
  Future<void> markAskedPermission() async => asked = true;
}
