import 'package:bookmarkhub_android/domain/settings/storage_settings.dart';

class InMemoryStorageSettingsRepository implements StorageSettingsRepository {
  InMemoryStorageSettingsRepository({
    this.supportsMigration = false,
    this.currentPath = r'C:\Users\Lolit\BookmarkHub\library',
    this.readonly = false,
    this.detection = const StorageDetection.ok(),
  });

  @override
  final bool supportsMigration;
  @override
  final String currentPath;
  @override
  final bool readonly;
  @override
  DateTime? lastCheckedAt;

  StorageDetection detection;

  @override
  Future<StorageDetection> redetect() async {
    lastCheckedAt = DateTime.now();
    return detection;
  }
}
