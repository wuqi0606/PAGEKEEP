import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart';
import 'package:bookmarkhub_android/domain/backup/backup_models.dart';
import 'package:bookmarkhub_android/domain/tags/tag.dart';
import 'package:bookmarkhub_android/data/db/database.dart';
import 'package:bookmarkhub_android/data/db/mappers.dart';

// ── 真实库版：导出快照 / 导入合并 / 页面控制器 ─────────────────────

/// 从真实 SQLite 读出备份快照（#169 的字段口径）。
///
/// **不导出** `importBatchId` 与 `extra`（#169 §3.1：批次 ID 跨机无意义、
/// 平台原始字段仅本地排查用）。
class SqliteBackupSnapshot {
  SqliteBackupSnapshot(this.db);

  final AppDatabase db;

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
    final List<ItemRow> itemRows = await db.select(db.items).get();
    final List<Map<String, Object?>> items = <Map<String, Object?>>[];
    for (final ItemRow row in itemRows) {
      final Map<String, Object?> item = <String, Object?>{};
      final Map<String, Object?> values = row.toJson();
      for (final String field in itemFields) {
        item[field] = values[field];
      }
      // `tags` 列存的是 JSON 字符串，导出时还原成字符串数组（#169 §3.1）。
      item['tags'] = _decodeTags(row.tags);
      items.add(item);
    }

    final List<TagRow> tagRows = await db.select(db.tags).get();
    final List<Map<String, Object?>> tags = tagRows
        .map(
          (TagRow row) => <String, Object?>{
            'name': row.name,
            'color': row.color,
          },
        )
        .toList();

    final List<CollectionRow> collectionRows = await db
        .select(db.collections)
        .get();
    final List<Map<String, Object?>> collections = collectionRows
        .map(
          (CollectionRow row) => <String, Object?>{
            'id': row.id,
            'name': row.name,
            'description': row.description,
            'sortOrder': row.sortOrder,
          },
        )
        .toList();

    // 集合关联用集合**名字**引用（#169 §3.4：集合 ID 是本地主键，跨机会撞）。
    final List<CollectionItemRow> linkRows = await db
        .select(db.collectionItems)
        .get();
    final Map<String, String> collectionNames = <String, String>{
      for (final CollectionRow row in collectionRows) row.id: row.name,
    };
    final List<Map<String, Object?>> collectionItems = <Map<String, Object?>>[];
    for (final CollectionItemRow row in linkRows) {
      final String? name = collectionNames[row.collectionId];
      if (name == null) {
        // 引用悬空的关联不导出（#169 的 E10 同类：导不出指向不存在集合的行）。
        continue;
      }
      collectionItems.add(<String, Object?>{
        'collection': name,
        'item': row.itemId,
      });
    }

    final List<SyncUnitRow> unitRows = await db.select(db.syncUnits).get();
    final List<Map<String, Object?>> syncUnits = unitRows
        .map(
          (SyncUnitRow row) => <String, Object?>{
            'platform': row.platform,
            'folderId': row.folderId,
            'name': row.name,
            'createdAt': row.createdAt,
          },
        )
        .toList();

    final List<SettingRow> settingRows = await db.select(db.settings).get();
    final Map<String, Object?> settings = <String, Object?>{
      for (final SettingRow row in settingRows) row.key: row.value,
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

  final AppDatabase db;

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
    final List<CollectionRow> existingCollections = await db
        .select(db.collections)
        .get();
    for (final CollectionRow row in existingCollections) {
      localIdByBackupId[row.id] = row.id;
      localIdByName[row.name] = row.id;
    }

    final Map<String, int> backupTagColors = <String, int>{};
    for (final Object? raw
        in backup['tags'] as List<dynamic>? ?? const <dynamic>[]) {
      if (raw is Map<String, dynamic>) {
        final String name = '${raw['name']}';
        final Object? color = raw['color'];
        backupTagColors[name] = color is int ? color : defaultTagColorValue;
      }
    }

    await db.transaction(() async {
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
        await db
            .into(db.collections)
            .insert(
              CollectionsCompanion(
                id: Value<String>(finalId),
                name: Value<String>(finalName),
                description: Value<String?>(
                  collection['description'] as String?,
                ),
                sortOrder: Value<int>((collection['sortOrder'] as int?) ?? 0),
              ),
              mode: InsertMode.replace,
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
        final ItemRow? exists =
            await (db.select(db.items)
                  ..where((Items t) => t.id.equals(id))
                  ..limit(1))
                .getSingleOrNull();
        if (exists != null) {
          skipped++;
          continue;
        }
        final List<String> tagNames =
            (item['tags'] as List<dynamic>? ?? const <dynamic>[])
                .map((Object? tag) => '$tag')
                .toList();
        await db
            .into(db.items)
            .insert(
              itemCompanion(<String, Object?>{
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
              }),
            );
        // 标签表：同名复用，不新建。
        for (final String name in tagNames) {
          await db
              .into(db.tags)
              .insert(
                TagsCompanion(
                  name: Value<String>(name),
                  color: Value<int>(
                    backupTagColors[name] ?? defaultTagColorValue,
                  ),
                ),
                mode: InsertMode.insertOrIgnore,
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
        await db
            .into(db.collectionItems)
            .insert(
              CollectionItemsCompanion(
                collectionId: Value<String>(collectionId),
                itemId: Value<String>(itemId),
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }

      // 同步单元：同平台同收藏夹跳过。
      for (final Object? raw in backup['syncUnits'] as List<dynamic>) {
        final Map<String, dynamic> unit = raw as Map<String, dynamic>;
        final String platform = '${unit['platform']}';
        final String folderId = '${unit['folderId']}';
        final SyncUnitRow? exists =
            await (db.select(db.syncUnits)
                  ..where(
                    (SyncUnits t) =>
                        t.platform.equals(platform) &
                        t.folderId.equals(folderId),
                  )
                  ..limit(1))
                .getSingleOrNull();
        if (exists != null) continue;
        final String createdAt =
            (unit['createdAt'] as String?) ?? DateTime.now().toIso8601String();
        await db
            .into(db.syncUnits)
            .insert(
              SyncUnitsCompanion(
                id: Value<String>(
                  (unit['id'] as String?) ??
                      'unit-import-$platform-$folderId-'
                          '${DateTime.now().microsecondsSinceEpoch}',
                ),
                platform: Value<String>(platform),
                folderId: Value<String>(folderId),
                folderName: Value<String>((unit['name'] as String?) ?? ''),
                name: Value<String>((unit['name'] as String?) ?? ''),
                itemCount: const Value<int>(0),
                status: const Value<String>('normal'),
                createdAt: Value<String>(createdAt),
              ),
            );
      }

      // 设置：只补缺不覆盖。
      final Map<String, Object?> settings =
          backup['settings'] as Map<String, dynamic>;
      for (final MapEntry<String, Object?> entry in settings.entries) {
        await db
            .into(db.settings)
            .insert(
              SettingsCompanion(
                key: Value<String>(entry.key),
                value: Value<String>('${entry.value}'),
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
    });

    return ImportSummary(added: added, skipped: skipped);
  }
}

class BackupService {
  BackupService({required this.snapshot, this.now});

  final Future<BackupSnapshot> Function() snapshot;
  final DateTime Function()? now;

  /// 导出到指定目录（#157 §3.5 快照语义；文件名 backup-YYYYMMDD-HHmmss.json）。
  Future<ExportResult> exportTo(Directory dir) async {
    final BackupSnapshot data = await snapshot();
    final DateTime time = now?.call() ?? DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final String name =
        'backup-${time.year}${two(time.month)}${two(time.day)}-'
        '${two(time.hour)}${two(time.minute)}${two(time.second)}.json';
    final File file = File('${dir.path}${Platform.pathSeparator}$name');
    final String content = const JsonEncoder.withIndent(
      '  ',
    ).convert(data.toJson(time));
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
      'syncUnits',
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
          importItemFormat(index + 1, 'timeConfidence'),
        );
      }
      if (item['sourceType'] is! String ||
          !itemSourceTypeValues.contains(item['sourceType'])) {
        throw InvalidBackupException(importItemFormat(index + 1, 'sourceType'));
      }
      if (item['collectedAt'] is! String && item['collectedAt'] != null) {
        throw InvalidBackupException(
          importItemFormat(index + 1, 'collectedAt'),
        );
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
