import 'dart:convert';
import 'dart:io';
import 'package:bookmarkhub_android/features/privacy/privacy_strings.dart';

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

/// 内存版合并策略（#157 §4.1/§4.2）：只合并不覆盖；同 id 跳过、标签同名复用、
/// 集合重名加「（导入）」后缀、设置只补缺不覆盖。
class InMemoryImportSink implements ImportSink {
  InMemoryImportSink({
    Set<String>? itemIds,
    Set<String>? tagNames,
    Set<String>? collectionNames,
    Map<String, Object?>? settings,
    Set<String>? unitKeys,
  })  : itemIds = itemIds ?? <String>{},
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
    (backup['settings'] as Map<String, dynamic>).forEach(
      (String key, dynamic value) {
        if (!settings.containsKey(key)) settings[key] = value;
      },
    );
    return ImportSummary(added: added, skipped: skipped);
  }
}

abstract class ImportSink {
  Future<ImportSummary> merge(Map<String, dynamic> backup);
}

/// 文件读取抽象：测试可直接传字符串。
abstract class FileReader {
  Future<String> read();
}

class PathFileReader implements FileReader {
  PathFileReader(this.path);

  final String path;

  @override
  Future<String> read() => File(path).readAsString(encoding: utf8);
}
