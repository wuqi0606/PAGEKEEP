import 'package:bookmarkhub_android/domain/backup/backup_models.dart';
import 'package:bookmarkhub_android/domain/backup/data_privacy_controller.dart';

/// 内存版合并策略（#157 §4.1/§4.2）：只合并不覆盖；同 id 跳过、标签同名复用、
/// 集合重名加「（导入）」后缀、设置只补缺不覆盖。
class InMemoryImportSink implements ImportSink {
  InMemoryImportSink({
    Set<String>? itemIds,
    Set<String>? tagNames,
    Set<String>? collectionNames,
    Map<String, Object?>? settings,
    Set<String>? unitKeys,
  }) : itemIds = itemIds ?? <String>{},
       tagNames = tagNames ?? <String>{},
       collectionNames = collectionNames ?? <String>{},
       settings = settings ?? <String, Object?>{},
       unitKeys = unitKeys ?? <String>{};

  final Set<String> itemIds;
  final Set<String> tagNames;
  final Set<String> collectionNames;
  final Map<String, Object?> settings;
  final Set<String> unitKeys;

  @override
  Future<ImportSummary> merge(Map<String, dynamic> backup) async {
    int added = 0;
    int skipped = 0;
    for (final Object? raw in backup['items'] as List<dynamic>) {
      final Map<String, dynamic> item = raw as Map<String, dynamic>;
      final String id = '${item['id']}';
      if (itemIds.contains(id)) {
        skipped++;
      } else {
        itemIds.add(id);
        added++;
      }
    }
    for (final Object? raw in backup['tags'] as List<dynamic>) {
      final Map<String, dynamic> tag = raw as Map<String, dynamic>;
      final String name = '${tag['name']}'.toLowerCase();
      if (!tagNames.contains(name)) tagNames.add(name);
    }
    for (final Object? raw in backup['collections'] as List<dynamic>) {
      final Map<String, dynamic> collection = raw as Map<String, dynamic>;
      String name = '${collection['name']}';
      if (collectionNames.contains(name)) {
        name = dataImportedUnitName.replaceAll('{name}', name);
      }
      collectionNames.add(name);
    }
    for (final Object? raw in backup['syncUnits'] as List<dynamic>) {
      final Map<String, dynamic> unit = raw as Map<String, dynamic>;
      unitKeys.add('${unit['platform']}:${unit['folderId']}');
    }
    (backup['settings'] as Map<String, dynamic>).forEach((
      String key,
      dynamic value,
    ) {
      if (!settings.containsKey(key)) settings[key] = value;
    });
    return ImportSummary(added: added, skipped: skipped);
  }
}

class InMemoryDataPrivacyController implements DataPrivacyController {
  InMemoryDataPrivacyController({
    LibraryStats? stats,
    this.exportResult,
    this.importResult,
    this.exportError,
    this.importError,
  }) : stats =
           stats ??
           const LibraryStats(items: 0, tags: 0, collections: 0, trash: 0);

  LibraryStats stats;
  ExportResult? exportResult;
  ImportSummary? importResult;
  Object? exportError;
  Object? importError;

  @override
  Future<LibraryStats> loadStats() async => stats;

  @override
  Future<ExportResult> exportBackup() async {
    if (exportError != null) throw exportError!;
    return exportResult ??
        const ExportResult(path: 'backup.json', bytes: 0, itemCount: 0);
  }

  @override
  Future<ImportSummary> importBackup() async {
    if (importError != null) throw importError!;
    return importResult ?? const ImportSummary(added: 0, skipped: 0);
  }
}
