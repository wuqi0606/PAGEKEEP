import 'dart:io';

import 'package:bookmarkhub_android/domain/settings/storage_settings.dart';

/// 本机存储位置设置：当前只支持固定位置（D5：不提供迁移），
/// 重新检测时真实检查目录是否可写。
class LocalStorageSettingsRepository implements StorageSettingsRepository {
  LocalStorageSettingsRepository(this.currentPath);

  @override
  final String currentPath;

  @override
  bool get supportsMigration => false;

  @override
  bool get readonly => _readonly;
  bool _readonly = false;

  @override
  DateTime? lastCheckedAt;

  @override
  Future<StorageDetection> redetect() async {
    lastCheckedAt = DateTime.now();
    try {
      final Directory dir = Directory(currentPath);
      if (!await dir.exists()) await dir.create(recursive: true);
      final File probe = File(
        '${dir.path}${Platform.pathSeparator}.bh_write_probe_${DateTime.now().microsecondsSinceEpoch}',
      );
      await probe.writeAsString('ok');
      await probe.delete();
      _readonly = false;
      return const StorageDetection.ok();
    } catch (error) {
      _readonly = true;
      return StorageDetection.failed('$error');
    }
  }
}
