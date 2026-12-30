// ── 统计 ───────────────────────────────────────────────────────────

class LibraryStats {
  const LibraryStats({
    required this.items,
    required this.tags,
    required this.collections,
    required this.trash,
  });

  final int items;
  final int tags;
  final int collections;
  final int trash;
}

class BackupTooNewException implements Exception {
  const BackupTooNewException();
}

class InvalidBackupException implements Exception {
  const InvalidBackupException(this.reason);

  final String reason;
}

class ExportFailure implements Exception {
  const ExportFailure(this.reason);

  final String reason;
}

class BackupSnapshot {
  const BackupSnapshot({
    this.items = const <Map<String, Object?>>[],
    this.tags = const <Map<String, Object?>>[],
    this.collections = const <Map<String, Object?>>[],
    this.collectionItems = const <Map<String, Object?>>[],
    this.syncUnits = const <Map<String, Object?>>[],
    this.settings = const <String, Object?>{},
    this.trashCount = 0,
  });

  final List<Map<String, Object?>> items;
  final List<Map<String, Object?>> tags;
  final List<Map<String, Object?>> collections;
  final List<Map<String, Object?>> collectionItems;
  final List<Map<String, Object?>> syncUnits;
  final Map<String, Object?> settings;
  final int trashCount;

  Map<String, Object?> toJson(DateTime exportedAt) => <String, Object?>{
        'schemaVersion': backupSchemaVersion,
        'appVersion': backupAppVersion,
        'exportedAt': exportedAt.toIso8601String(),
        'generator': backupGenerator,
        'counts': <String, Object?>{
          'items': items.length,
          'tags': tags.length,
          'collections': collections.length,
          'collectionItems': collectionItems.length,
          'syncUnits': syncUnits.length,
        },
        'items': items,
        'tags': tags,
        'collections': collections,
        'collectionItems': collectionItems,
        'syncUnits': syncUnits,
        'settings': settings,
      };
}

class ExportResult {
  const ExportResult({
    required this.path,
    required this.bytes,
    required this.itemCount,
    this.trashCount = 0,
  });

  final String path;
  final int bytes;
  final int itemCount;
  final int trashCount;
}

class ImportSummary {
  const ImportSummary({required this.added, required this.skipped});

  final int added;
  final int skipped;
}

/// 文件读取抽象：测试可直接传字符串。
abstract class FileReader {
  Future<String> read();
}

// ── 备份协议常量（数据层与界面共用）─────────────────────────────────

/// `data.imported_unit_name`：集合重名时加「（导入）」后缀。
const String dataImportedUnitName = '{name}（导入）';

// ── 导入校验的用户可见提示（逐字照 #169 §7.1 的 E6/E7/E9/E10）──────

/// `data.row_field_missing`：E6 条目缺必填字段。
const String dataRowFieldMissing = '第 {index} 条缺少「{field}」';

/// E6：条目缺必填字段。
String importItemMissing(int index, String field) => dataRowFieldMissing
    .replaceAll('{index}', '$index')
    .replaceAll('{field}', field);

/// `data.row_field_format_invalid`：E7 字段类型错。
const String dataRowFieldFormatInvalid = '第 {index} 条的「{field}」格式不对';

/// E7：字段类型错。
String importItemFormat(int index, String field) => dataRowFieldFormatInvalid
    .replaceAll('{index}', '$index')
    .replaceAll('{field}', field);

/// `data.backup_dup_item`：E9 文件内重复条目。
const String dataBackupDupItem = '备份里有重复条目（{id}）';

/// E9：文件内重复条目。
String importDuplicateItem(String id) =>
    dataBackupDupItem.replaceAll('{id}', id);

/// E10：集合关联里有找不到的条目。
const String importDanglingLink = '集合关联里有找不到的条目';

const String importOtherBackup = '导入失败：这不是本应用的备份文件';

// ── 条目校验用的取值范围（照 docs/item.schema.json 的枚举）─────────

/// 条目必填字段（schema 的 `required` 列表，#169 §3.1 逐字对齐）。
const List<String> requiredItemFields = <String>[
  'id',
  'contentKey',
  'sourceType',
  'platform',
  'nativeId',
  'title',
  'url',
  'jumpUrl',
  'timeConfidence',
  'tags',
  'status',
  'favoriteState',
  'likeState',
  'importedAt',
  'lastSeenAt',
];

const Set<String> itemStatusValues = <String>{'available', 'gone'};

const Set<String> itemTimeConfidenceValues = <String>{
  'exact',
  'approx',
  'unknown',
};

const Set<String> itemSourceTypeValues = <String>{
  'favorite',
  'like',
  'bookmark',
};

/// 导出失败的三种允许取值（#157 §3.6，不出现「未知错误」）。
const String exportFailNotWritable = '目录不可写，换个位置再试';

const String exportFailNoSpace = '磁盘空间不足';

const String exportFailInterrupted = '写入中断，请重试';

// ── 备份文件模型（格式照 #169）────────────────────────────────────

const int backupSchemaVersion = 1;

const String backupAppVersion = '2.0.10';

const String backupGenerator = 'bookmark_hub';

/// 备份文件名的形状：`backup-YYYYMMDD-HHmmss.json`。
///
/// 「取最新一份备份」这个行为**依赖这个名字的字典序**（时间戳定长且随时间递增），
/// 所以文件名规则一变就得当场发现，而不是悄悄取错文件。
final RegExp backupFileNamePattern = RegExp(r'^backup-\d{8}-\d{6}\.json$');

abstract class ImportSink {
  Future<ImportSummary> merge(Map<String, dynamic> backup);
}
