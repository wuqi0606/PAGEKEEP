class StorageDetection {
  const StorageDetection.ok() : reason = null;

  const StorageDetection.failed(this.reason);

  final String? reason;

  bool get ok => reason == null;
}

abstract class StorageSettingsRepository {
  /// D5：当前数据层是否支持迁移；false 时「更改位置」入口必须隐藏。
  bool get supportsMigration;

  String get currentPath;

  /// 目录不可写时「更改位置」禁用并给只读说明。
  bool get readonly;

  DateTime? get lastCheckedAt;

  Future<StorageDetection> redetect();
}
