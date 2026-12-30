import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'ui/theme/app_theme.dart';
import 'ui/theme/tokens.dart';
import 'ui/widgets/cmp.dart';

// ── 文案（逐字照 #157《数据与隐私业务口径及文案》）────────────────

const String dataOverview = '数据概览';
const String dataStatItems = '条目';
const String dataStatTags = '标签';
const String dataStatCollections = '集合';
const String dataStatRecycle = '回收站';
const String btnExportData = '导出';

/// `btn.import_backup`：导入备份入口与确认框标题。
const String btnImportBackup = '导入备份';

/// `data.import_merge_note`：导入确认框正文（#241 收口，原为内联字面量）。
const String dataImportMergeNote = '导入只做合并，不会删除你现有的数据；开始前会自动生成一份导入前备份。';

/// `btn.cancel`：通用次按钮「取消」。
const String btnCancel = '取消';

/// `btn.start_import`：导入确认框主按钮。
const String btnStartImport = '开始导入';

/// `nav.data_privacy`：数据与隐私页标题。
const String navDataPrivacy = '数据与隐私';
const String dataPrivacyBody = '本机数据只存在这台设备；导出文件含你的收藏内容、标签与备注，请妥善保管。';
const String exportEmpty = '还没有可导出的条目';
const String exportRunning = '正在导出…';
const String exportPrivacyNote = '备份文件含你的收藏内容、标签与备注，请妥善保管';
const String btnRelogin = '重新登录';
const String importTooNew = '这个备份来自更新的版本，请先升级应用再导入';
const String importOtherBackup = '导入失败：这不是本应用的备份文件';
const String importRolledBack = '导入没有完成，已撤回本次写入；你原来的数据没有变';
const String importReloginNote = '备份不含登录凭证，导入后需要重新登录才能同步';

// ── 导入校验的用户可见提示（逐字照 #169 §7.1 的 E6/E7/E9/E10）──────
//
// #252：带占位符的文案一律写成「常量（值逐字等于文案库登记文案，`{name}` 原样保留）
// + replaceAll 填充」。常量值本身不含 `$`，所以它是纯字面量、能直接与文案库逐字比对；
// 填充值仍在调用点算，显示结果与改前逐字相同。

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

/// `data.export_done`：导出完成。
const String dataExportDone = '已导出 {count} 条到 {path}';

String exportDone(int count, String path) =>
    dataExportDone.replaceAll('{count}', '$count').replaceAll('{path}', path);

/// `data.backup_excludes_trash`：回收站条目不入备份。
const String dataBackupExcludesTrash = '回收站里的 {count} 条不包含在备份里';

String exportRecycleNote(int count) =>
    dataBackupExcludesTrash.replaceAll('{count}', '$count');

/// `fail.export_reason`：导出失败原因前缀。
const String failExportReason = '导出失败：{reason}';

String failExport(String reason) =>
    failExportReason.replaceAll('{reason}', reason);

/// `fail.import_reason`：导入失败原因前缀。
const String failImportReason = '导入失败：{reason}';

String failImport(String reason) =>
    failImportReason.replaceAll('{reason}', reason);

/// `data.import_done`：导入完成汇总。
const String dataImportDone = '导入完成：新增 {added} 条，跳过 {skipped} 条';

String importResultSummary({required int added, required int skipped}) =>
    dataImportDone
        .replaceAll('{added}', '$added')
        .replaceAll('{skipped}', '$skipped');

/// `data.file_size`：导出完成提示里的文件大小。
const String dataFileSize = '文件大小：{bytes} 字节';

/// `data.imported_unit_name`：集合重名时加「（导入）」后缀。
const String dataImportedUnitName = '{name}（导入）';

/// 导出失败的三种允许取值（#157 §3.6，不出现「未知错误」）。
const String exportFailNotWritable = '目录不可写，换个位置再试';
const String exportFailNoSpace = '磁盘空间不足';
const String exportFailInterrupted = '写入中断，请重试';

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

/// 千分位整数（#157 §2.2：1,234，不缩写）。
String formatStat(int value) {
  final String digits = value.toString();
  final StringBuffer buffer = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

// ── 备份文件模型（格式照 #169）────────────────────────────────────

const int backupSchemaVersion = 1;
const String backupAppVersion = '2.0.10';
const String backupGenerator = 'bookmark_hub';

/// 备份文件名的形状：`backup-YYYYMMDD-HHmmss.json`。
///
/// 「取最新一份备份」这个行为**依赖这个名字的字典序**（时间戳定长且随时间递增），
/// 所以文件名规则一变就得当场发现，而不是悄悄取错文件。
final RegExp backupFileNamePattern = RegExp(r'^backup-\d{8}-\d{6}\.json$');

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

// ── 真实库版：导出快照 / 导入合并 / 页面控制器 ─────────────────────

/// 从真实 SQLite 读出备份快照（#169 的字段口径）。
///
/// **不导出** `importBatchId` 与 `extra`（#169 §3.1：批次 ID 跨机无意义、
/// 平台原始字段仅本地排查用）。
class SqliteBackupSnapshot {
  SqliteBackupSnapshot(this.db);

  final Database db;

  /// 备份里的条目字段顺序（照 #169 §3.1 的表逐字对齐）。
  static const List<String> itemFields = <String>[
    'id',
    'contentKey',
    'sourceType',
    'platform',
    'nativeId',
    'title',
    'summary',
    'url',
    'jumpUrl',
    'coverUrl',
    'authorName',
    'authorUrl',
    'collectedAt',
    'timeConfidence',
    'sourceFolderId',
    'sourceFolderName',
    'tags',
    'note',
    'status',
    'favoriteState',
    'likeState',
    'importedAt',
    'lastSeenAt',
  ];

  Future<BackupSnapshot> build() async {
    final List<Map<String, Object?>> itemRows = await db.query('items');
    final List<Map<String, Object?>> items = <Map<String, Object?>>[];
    for (final Map<String, Object?> row in itemRows) {
      final Map<String, Object?> item = <String, Object?>{};
      for (final String field in itemFields) {
        item[field] = row[field];
      }
      // `tags` 列存的是 JSON 字符串，导出时还原成字符串数组（#169 §3.1）。
      item['tags'] = _decodeTags(row['tags']);
      items.add(item);
    }

    final List<Map<String, Object?>> tagRows = await db.query('tags');
    final List<Map<String, Object?>> tags = tagRows
        .map((Map<String, Object?> row) => <String, Object?>{
              'name': row['name'],
            })
        .toList();

    final List<Map<String, Object?>> collectionRows =
        await db.query('collections');
    final List<Map<String, Object?>> collections = collectionRows
        .map((Map<String, Object?> row) => <String, Object?>{
              'id': row['id'],
              'name': row['name'],
              'description': row['description'],
              'sortOrder': row['sort_order'] ?? 0,
            })
        .toList();

    // 集合关联用集合**名字**引用（#169 §3.4：集合 ID 是本地主键，跨机会撞）。
    final List<Map<String, Object?>> linkRows =
        await db.query('collection_items');
    final Map<String, String> collectionNames = <String, String>{
      for (final Map<String, Object?> row in collectionRows)
        '${row['id']}': '${row['name']}',
    };
    final List<Map<String, Object?>> collectionItems = <Map<String, Object?>>[];
    for (final Map<String, Object?> row in linkRows) {
      final String? name = collectionNames['${row['collection_id']}'];
      if (name == null) {
        // 引用悬空的关联不导出（#169 的 E10 同类：导不出指向不存在集合的行）。
        continue;
      }
      collectionItems.add(<String, Object?>{
        'collection': name,
        'item': row['item_id'],
      });
    }

    final List<Map<String, Object?>> unitRows = await db.query('sync_units');
    final List<Map<String, Object?>> syncUnits = unitRows
        .map((Map<String, Object?> row) => <String, Object?>{
              'platform': row['platform'],
              'folderId': row['folder_id'],
              'name': row['name'],
              'createdAt': row['created_at'],
            })
        .toList();

    final List<Map<String, Object?>> settingRows = await db.query('settings');
    final Map<String, Object?> settings = <String, Object?>{
      for (final Map<String, Object?> row in settingRows)
        '${row['key']}': row['value'],
    };

    return BackupSnapshot(
      items: items,
      tags: tags,
      collections: collections,
      collectionItems: collectionItems,
      syncUnits: syncUnits,
      settings: settings,
    );
  }

  static List<String> _decodeTags(Object? raw) {
    if (raw is List<Object?>) {
      return raw.map((Object? tag) => '$tag').toList();
    }
    if (raw is! String || raw.isEmpty) return <String>[];
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is List<Object?>) {
        return decoded.map((Object? tag) => '$tag').toList();
      }
    } catch (_) {
      return <String>[];
    }
    return <String>[];
  }
}

/// 真实库版的导入合并（#157 §4.1/§4.2 + #200 的三条硬要求）。
///
/// **条目字段、条目↔标签关联、条目↔集合关联三样都落库**——
/// 旧版只留条目 id，字段与两处关联全丢（#200 验收的第一条硬要求）。
class SqliteImportSink implements ImportSink {
  SqliteImportSink(this.db, {this.failAfterItems});

  final Database db;

  /// 测试用的失败注入点：在写完这么多条之后抛错，用来验证事务整体回滚
  /// （与 `openLibraryWithBackup` 的 `onUpgradeHook` 同一个套路）。
  final int? failAfterItems;

  @override
  Future<ImportSummary> merge(Map<String, dynamic> backup) async {
    int added = 0;
    int skipped = 0;

    // 集合：**先按 id 去重**；只有 id 不同但同名才加「（导入）」后缀
    // （墨渊 2026-12-11 裁：同一份备份导两次要幂等，不能当成两次独立导入）。
    final Map<String, String> localIdByBackupId = <String, String>{};
    final Map<String, String> localIdByName = <String, String>{};
    final List<Map<String, Object?>> existingCollections =
        await db.query('collections');
    for (final Map<String, Object?> row in existingCollections) {
      final String id = '${row['id']}';
      localIdByBackupId[id] = id;
      localIdByName['${row['name']}'] = id;
    }

    await db.transaction((Transaction txn) async {
      for (final Object? raw in backup['collections'] as List<dynamic>) {
        final Map<String, dynamic> collection = raw as Map<String, dynamic>;
        final String id = '${collection['id']}';
        final String name = '${collection['name']}';
        if (localIdByBackupId.containsKey(id)) {
          // 同 id 已在库里 → 复用，不新建（同一份备份导两次的幂等靠这条）。
          continue;
        }
        String finalName = name;
        if (localIdByName.containsKey(name)) {
          // id 不同但同名 → 按 #169 §6.2 加「（导入）」后缀。
          finalName = dataImportedUnitName.replaceAll('{name}', name);
        }
        final String finalId = id.isEmpty ? finalName : id;
        await txn.insert(
          'collections',
          <String, Object?>{
            'id': finalId,
            'name': finalName,
            'description': collection['description'],
            'sort_order': collection['sortOrder'] ?? 0,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        localIdByBackupId[id] = finalId;
        // 原名与最终名都指向它——集合关联用的是**备份里的原名**。
        localIdByName[name] = finalId;
        localIdByName[finalName] = finalId;
      }

      // 条目：同 id 已存在就跳过（不覆盖）。
      for (final Object? raw in backup['items'] as List<dynamic>) {
        final Map<String, dynamic> item = raw as Map<String, dynamic>;
        final String id = '${item['id']}';
        final List<Map<String, Object?>> exists = await txn.query(
          'items',
          where: 'id = ?',
          whereArgs: <Object?>[id],
          limit: 1,
        );
        if (exists.isNotEmpty) {
          skipped++;
          continue;
        }
        final List<String> tagNames =
            (item['tags'] as List<dynamic>? ?? const <dynamic>[])
                .map((Object? tag) => '$tag')
                .toList();
        await txn.insert('items', <String, Object?>{
          'id': id,
          'contentKey': item['contentKey'],
          'sourceType': item['sourceType'],
          'platform': item['platform'],
          'nativeId': item['nativeId'],
          'title': item['title'],
          'summary': item['summary'],
          'url': item['url'],
          'jumpUrl': item['jumpUrl'],
          'coverUrl': item['coverUrl'],
          'authorName': item['authorName'],
          'authorUrl': item['authorUrl'],
          'collectedAt': item['collectedAt'],
          'timeConfidence': item['timeConfidence'] ?? 'unknown',
          'sourceFolderId': item['sourceFolderId'],
          'sourceFolderName': item['sourceFolderName'],
          // 条目↔标签关联：标签**名字**存进条目的 tags 列（与现有表结构一致）。
          'tags': jsonEncode(tagNames),
          'note': item['note'],
          'status': item['status'] ?? 'available',
          'favoriteState': item['favoriteState'] ?? 'unknown',
          'likeState': item['likeState'] ?? 'unknown',
          'importedAt': item['importedAt'],
          'lastSeenAt': item['lastSeenAt'],
          'importBatchId': 'import',
          'extra': null,
        });
        // 标签表：同名复用，不新建。
        for (final String name in tagNames) {
          await txn.insert(
            'tags',
            <String, Object?>{'name': name},
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
        added++;
        if (failAfterItems != null && added >= failAfterItems!) {
          throw StateError('测试注入的导入失败');
        }
      }

      // 条目↔集合关联：用集合**名字**找到本地 id（#169 §3.4）。
      for (final Object? raw in backup['collectionItems'] as List<dynamic>) {
        final Map<String, dynamic> link = raw as Map<String, dynamic>;
        final String collectionName = '${link['collection']}';
        final String itemId = '${link['item']}';
        final String? collectionId = localIdByName[collectionName];
        if (collectionId == null) continue;
        await txn.insert(
          'collection_items',
          <String, Object?>{
            'collection_id': collectionId,
            'item_id': itemId,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }

      // 同步单元：同平台同收藏夹跳过。
      for (final Object? raw in backup['syncUnits'] as List<dynamic>) {
        final Map<String, dynamic> unit = raw as Map<String, dynamic>;
        final String platform = '${unit['platform']}';
        final String folderId = '${unit['folderId']}';
        final List<Map<String, Object?>> exists = await txn.query(
          'sync_units',
          where: 'platform = ? AND folder_id = ?',
          whereArgs: <Object?>[platform, folderId],
          limit: 1,
        );
        if (exists.isNotEmpty) continue;
        await txn.insert('sync_units', <String, Object?>{
          'platform': platform,
          'folder_id': folderId,
          'folder_name': unit['name'],
          'name': unit['name'],
          'item_count': 0,
          'status': 'normal',
          'created_at': unit['createdAt'] ?? DateTime.now().toIso8601String(),
        });
      }

      // 设置：只补缺不覆盖。
      final Map<String, Object?> settings =
          backup['settings'] as Map<String, dynamic>;
      for (final MapEntry<String, Object?> entry in settings.entries) {
        await txn.insert(
          'settings',
          <String, Object?>{'key': entry.key, 'value': '${entry.value}'},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    });

    return ImportSummary(added: added, skipped: skipped);
  }
}

class BackupService {
  BackupService({
    required this.snapshot,
    this.now,
  });

  final Future<BackupSnapshot> Function() snapshot;
  final DateTime Function()? now;

  /// 导出到指定目录（#157 §3.5 快照语义；文件名 backup-YYYYMMDD-HHmmss.json）。
  Future<ExportResult> exportTo(Directory dir) async {
    final BackupSnapshot data = await snapshot();
    final DateTime time = now?.call() ?? DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final String name = 'backup-${time.year}${two(time.month)}${two(time.day)}-'
        '${two(time.hour)}${two(time.minute)}${two(time.second)}.json';
    final File file = File('${dir.path}${Platform.pathSeparator}$name');
    final String content =
        const JsonEncoder.withIndent('  ').convert(data.toJson(time));
    try {
      await file.writeAsString(content, encoding: utf8, flush: true);
    } on FileSystemException catch (error) {
      final String message = error.message.toLowerCase();
      if (message.contains('space')) {
        throw const ExportFailure(exportFailNoSpace);
      }
      throw const ExportFailure(exportFailNotWritable);
    }
    return ExportResult(
      path: file.path,
      bytes: utf8.encode(content).length,
      itemCount: data.items.length,
      trashCount: data.trashCount,
    );
  }

  /// 导入：版本/合法性校验后交给 sink 合并；不做部分导入。
  Future<ImportSummary> importFrom(FileReader reader, ImportSink sink) async {
    Map<String, dynamic> doc;
    try {
      final String raw = await reader.read();
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        throw const InvalidBackupException(importOtherBackup);
      }
      doc = decoded;
    } on FormatException {
      throw const InvalidBackupException(importOtherBackup);
    }
    _validate(doc);
    return sink.merge(doc);
  }

  void _validate(Map<String, dynamic> doc) {
    if (doc['generator'] != backupGenerator) {
      throw const InvalidBackupException(importOtherBackup);
    }
    final Object? version = doc['schemaVersion'];
    if (version is! int || version < 1) {
      throw const InvalidBackupException(importOtherBackup);
    }
    if (version > backupSchemaVersion) {
      throw const BackupTooNewException();
    }
    const List<String> required = <String>[
      'appVersion',
      'exportedAt',
      'counts',
      'items',
      'tags',
      'collections',
      'collectionItems',
      'syncUnits',
      'settings',
    ];
    for (final String key in required) {
      if (!doc.containsKey(key)) {
        throw const InvalidBackupException(importOtherBackup);
      }
    }
    final Object? counts = doc['counts'];
    if (counts is! Map<String, dynamic>) {
      throw const InvalidBackupException(importOtherBackup);
    }
    for (final String key in <String>[
      'items',
      'tags',
      'collections',
      'collectionItems',
      'syncUnits'
    ]) {
      final Object? list = doc[key];
      if (list is! List<dynamic>) {
        throw const InvalidBackupException(importOtherBackup);
      }
      if (counts[key] != list.length) {
        throw const InvalidBackupException(importOtherBackup);
      }
    }
    if (doc['settings'] is! Map<String, dynamic>) {
      throw const InvalidBackupException(importOtherBackup);
    }
    _validateItems(doc);
    _validateReferences(doc);
  }

  /// E6 / E7 / E9：逐条校验条目字段、类型与文件内重复 id。
  ///
  /// 顺序照 #169 §7.2：先逐条字段校验（E6、E7、E9），再关联完整性（E10）。
  void _validateItems(Map<String, dynamic> doc) {
    final List<dynamic> items = doc['items'] as List<dynamic>;
    final Set<String> seenIds = <String>{};
    for (int index = 0; index < items.length; index++) {
      final Object? raw = items[index];
      if (raw is! Map<String, dynamic>) {
        throw InvalidBackupException(importItemFormat(index + 1, '条目'));
      }
      final Map<String, dynamic> item = raw;

      // E9：文件内重复 id。
      final String id = '${item['id']}';
      if (!seenIds.add(id)) {
        throw InvalidBackupException(importDuplicateItem(id));
      }

      // E6：缺 schema 必填字段。
      for (final String field in requiredItemFields) {
        if (!item.containsKey(field) || item[field] == null) {
          throw InvalidBackupException(importItemMissing(index + 1, field));
        }
      }

      // E7：字段类型/取值不对。
      if (item['tags'] is! List<dynamic>) {
        throw InvalidBackupException(importItemFormat(index + 1, 'tags'));
      }
      if (item['status'] is! String ||
          !itemStatusValues.contains(item['status'])) {
        throw InvalidBackupException(importItemFormat(index + 1, 'status'));
      }
      if (item['timeConfidence'] is! String ||
          !itemTimeConfidenceValues.contains(item['timeConfidence'])) {
        throw InvalidBackupException(
            importItemFormat(index + 1, 'timeConfidence'));
      }
      if (item['sourceType'] is! String ||
          !itemSourceTypeValues.contains(item['sourceType'])) {
        throw InvalidBackupException(importItemFormat(index + 1, 'sourceType'));
      }
      if (item['collectedAt'] is! String && item['collectedAt'] != null) {
        throw InvalidBackupException(
            importItemFormat(index + 1, 'collectedAt'));
      }
      if (item['title'] is! String || '${item['title']}'.isEmpty) {
        throw InvalidBackupException(importItemFormat(index + 1, 'title'));
      }
    }
  }

  /// E10：集合关联指向不存在的条目。
  void _validateReferences(Map<String, dynamic> doc) {
    final Set<String> itemIds = <String>{
      for (final Object? raw in doc['items'] as List<dynamic>)
        '${(raw as Map<String, dynamic>)['id']}',
    };
    for (final Object? raw in doc['collectionItems'] as List<dynamic>) {
      final Map<String, dynamic> link = raw as Map<String, dynamic>;
      final String itemId = '${link['item']}';
      if (!itemIds.contains(itemId)) {
        throw const InvalidBackupException(importDanglingLink);
      }
    }
  }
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

// ── 页面控制器（测试可注入）────────────────────────────────────────

abstract class DataPrivacyController {
  Future<LibraryStats> loadStats();

  Future<ExportResult> exportBackup();

  Future<ImportSummary> importBackup();
}

class InMemoryDataPrivacyController implements DataPrivacyController {
  InMemoryDataPrivacyController({
    LibraryStats? stats,
    this.exportResult,
    this.importResult,
    this.exportError,
    this.importError,
  }) : stats = stats ??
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

// ── 真实库版页面控制器 ─────────────────────────────────────────────

/// 真实库版的数据与隐私控制器：导出落真实文件、导入写真实库、统计走真实表。
class SqliteDataPrivacyController implements DataPrivacyController {
  SqliteDataPrivacyController({
    required this.db,
    required this.backupDirectory,
    this.dbPath,
    this.now,
  });

  final Database db;

  /// 导出目录。
  final Directory backupDirectory;

  /// 库文件路径（导入前拿来做文件级备份）。
  final String? dbPath;

  final DateTime Function()? now;

  /// 导入前生成的备份文件路径（最近一次）。
  String? lastBackupPath;

  @override
  Future<LibraryStats> loadStats() async {
    // 四格都从真实表 count(*) 读；**回收站不计入条目数**（#157 §2）。
    final int items = await _count('items');
    final int tags = await _count('tags');
    final int collections = await _count('collections');
    final int trash = await _count('trash_items');
    return LibraryStats(
      items: items,
      tags: tags,
      collections: collections,
      trash: trash,
    );
  }

  Future<int> _count(String table) async {
    final List<Map<String, Object?>> rows =
        await db.rawQuery('SELECT COUNT(*) AS n FROM $table');
    return (rows.first['n'] as int?) ?? 0;
  }

  @override
  Future<ExportResult> exportBackup() async {
    final BackupSnapshot snapshot = await SqliteBackupSnapshot(db).build();
    final BackupService service = BackupService(
      snapshot: () async => snapshot,
      now: now,
    );
    return service.exportTo(backupDirectory);
  }

  @override
  Future<ImportSummary> importBackup() async {
    final File? file = await _pickBackupFile();
    if (file == null) {
      throw const InvalidBackupException(importOtherBackup);
    }
    // 导入前自动备份：把现有库复制一份，失败时可回滚（#201 第 3 条）。
    await _backupLibrary();
    final BackupService service = BackupService(
      snapshot: () async => const BackupSnapshot(),
      now: now,
    );
    return service.importFrom(PathFileReader(file.path), SqliteImportSink(db));
  }

  /// 导入前把库文件复制一份备份。
  Future<void> _backupLibrary() async {
    final String? path = dbPath;
    if (path == null) return;
    final File source = File(path);
    if (!await source.exists()) return;
    final File backup =
        File('$path.bak-${DateTime.now().millisecondsSinceEpoch}');
    await source.copy(backup.path);
    lastBackupPath = backup.path;
  }

  /// 选要导入的备份文件（取目录里最新的一份）。
  ///
  /// **「最新」是靠文件名 `backup-YYYYMMDD-HHmmss.json` 的字典序成立的**
  /// （时间戳定长且随时间递增，所以路径倒序取第一个就是最新）。
  /// **文件名规则一变，这个「取最新」就会悄悄取错文件**——所以下面用
  /// [backupFileNamePattern] 断言文件名形状：规则变了当场红，而不是悄悄失效。
  Future<File?> _pickBackupFile() async {
    if (!await backupDirectory.exists()) return null;
    final List<FileSystemEntity> entries =
        await backupDirectory.list().toList();
    final List<File> files = entries
        .whereType<File>()
        .where((File file) => file.path.endsWith('.json'))
        .toList()
      ..sort((File a, File b) => b.path.compareTo(a.path));
    if (files.isEmpty) return null;
    final File newest = files.first;
    // 断言：文件名必须匹配 backup-YYYYMMDD-HHmmss.json ——「取最新」依赖这个形状。
    assert(
      backupFileNamePattern.hasMatch(p.basename(newest.path)),
      '备份文件名必须匹配 backup-YYYYMMDD-HHmmss.json（「取最新」依赖这个形状）',
    );
    return newest;
  }
}

// ── 数据与隐私页 ───────────────────────────────────────────────────

class DataPrivacyPage extends StatefulWidget {
  const DataPrivacyPage({
    super.key,
    required this.controller,
    this.onRelogin,
  });

  final DataPrivacyController controller;
  final VoidCallback? onRelogin;

  @override
  State<DataPrivacyPage> createState() => _DataPrivacyPageState();
}

class _DataPrivacyPageState extends State<DataPrivacyPage> {
  LibraryStats? _stats;
  bool _loading = true;
  bool _exporting = false;
  bool _importing = false;
  String? _exportError;
  String? _importMessage;
  ImportSummary? _importSummary;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    final LibraryStats stats = await widget.controller.loadStats();
    if (!mounted) return;
    setState(() {
      _stats = stats;
      _loading = false;
    });
  }

  Future<void> _export() async {
    if (_exporting) return;
    setState(() {
      _exporting = true;
      _exportError = null;
    });
    try {
      final ExportResult result = await widget.controller.exportBackup();
      if (!mounted) return;
      setState(() => _exporting = false);
      final List<String> messages = <String>[
        exportDone(result.itemCount, result.path),
        dataFileSize.replaceAll('{bytes}', '${result.bytes}'),
        if (result.trashCount > 0) exportRecycleNote(result.trashCount),
        exportPrivacyNote,
      ];
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: messages.map((String line) => Text(line)).toList(),
          ),
        ),
      );
    } on ExportFailure catch (error) {
      if (!mounted) return;
      setState(() {
        _exporting = false;
        _exportError = error.reason;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _exporting = false;
        _exportError = exportFailInterrupted;
      });
    }
  }

  Future<void> _import() async {
    if (_importing) return;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text(btnImportBackup),
        content: const Text(dataImportMergeNote),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(btnCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(btnStartImport),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _importing = true;
      _importMessage = null;
      _importSummary = null;
    });
    try {
      final ImportSummary summary = await widget.controller.importBackup();
      if (!mounted) return;
      setState(() {
        _importing = false;
        _importSummary = summary;
        _importMessage = null;
      });
      await _loadStats();
    } on BackupTooNewException {
      if (!mounted) return;
      setState(() {
        _importing = false;
        _importMessage = importTooNew;
      });
    } on InvalidBackupException {
      if (!mounted) return;
      setState(() {
        _importing = false;
        _importMessage = importOtherBackup;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _importing = false;
        _importMessage = failImport(importRolledBack);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _stats == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final CmpPalette p = cmpPaletteOf(context);
    return Scaffold(
      appBar: AppBar(title: const Text(navDataPrivacy)),
      body: CmpPageBody(
        maxWidth: 760,
        child: ListView(
          children: <Widget>[
            const CmpSectionLabel(dataOverview),
            CmpSurface(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s2, vertical: AppSpacing.s4),
              child: Row(
                children: <Widget>[
                  _statCell(dataStatItems, _stats!.items),
                  _statCell(dataStatTags, _stats!.tags),
                  _statCell(dataStatCollections, _stats!.collections),
                  _statCell(dataStatRecycle, _stats!.trash),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s3),
            const CmpBanner(message: dataPrivacyBody, tone: CmpTone.info),
            const SizedBox(height: AppSpacing.s4),
            Wrap(
              spacing: AppSpacing.s3,
              runSpacing: AppSpacing.s2,
              children: <Widget>[
                FilledButton.icon(
                  onPressed:
                      _stats!.items == 0 || _exporting ? null : _export,
                  icon: const Icon(Icons.file_download_outlined, size: 18),
                  label: Text(_exporting ? exportRunning : btnExportData),
                ),
                OutlinedButton.icon(
                  onPressed: _importing ? null : _import,
                  icon: const Icon(Icons.file_upload_outlined, size: 18),
                  label: const Text(btnImportBackup),
                ),
              ],
            ),
            if (_stats!.items == 0)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.s3),
                child: Text(
                  exportEmpty,
                  style: TextStyle(fontSize: AppTextSize.bodySm, color: p.muted),
                ),
              ),
            if (_exportError != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.s3),
                child: CmpBanner(
                  message: failExport(_exportError!),
                  tone: CmpTone.danger,
                ),
              ),
            if (_importMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.s3),
                child: CmpBanner(
                  message: _importMessage!,
                  tone: CmpTone.danger,
                ),
              ),
            if (_importSummary != null) ...<Widget>[
              const SizedBox(height: AppSpacing.s3),
              CmpSurface(
                padding: const EdgeInsets.all(AppSpacing.s4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      importResultSummary(
                        added: _importSummary!.added,
                        skipped: _importSummary!.skipped,
                      ),
                      style: TextStyle(
                        fontSize: AppTextSize.body,
                        fontWeight: FontWeight.w600,
                        color: p.text,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s2),
                    Text(
                      importReloginNote,
                      style: TextStyle(
                        fontSize: AppTextSize.bodySm,
                        color: p.muted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s1),
                    TextButton(
                      onPressed: widget.onRelogin,
                      child: const Text(btnRelogin),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statCell(String label, int value) => Expanded(
        child: CmpStatBlock(label: label, value: formatStat(value)),
      );
}
