import 'package:bookmarkhub_android/data/db/key_value_store.dart';
import 'package:bookmarkhub_android/domain/notifications/notification_models.dart';

class KeyValueNotificationSettingsRepository
    implements NotificationSettingsRepository {
  KeyValueNotificationSettingsRepository(this.store);

  final KeyValueStore store;

  static const String _enabledKey = 'notif.enabled';
  static const String _askedKey = 'notif.permission_asked';

  @override
  Future<bool> loadEnabled() async => (await store.read(_enabledKey)) == '1';

  @override
  Future<void> saveEnabled(bool enabled) =>
      store.write(_enabledKey, enabled ? '1' : '0');

  @override
  Future<bool> hasAskedPermission() async =>
      (await store.read(_askedKey)) == '1';

  @override
  Future<void> markAskedPermission() => store.write(_askedKey, '1');
}
