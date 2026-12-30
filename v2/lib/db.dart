import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'adapters.dart';
import 'content/content_cache.dart';
import 'http_transport.dart';
import 'link_add.dart';
import 'models.dart';
import 'search.dart';
import 'sync_pipeline.dart';
import 'sync_units.dart';
import 'trash.dart';

/// 书库数据库 schema 版本。v1：条目 + 同步单元；v2：新增回收站 + 标签；
/// v3：items 补 `extra`（与 docs/item.schema.json 的第 25 个字段对齐）；
/// v4：新增 settings 键值表（通知开关等应用设置落库）；
/// v5：新增 platform_value_snapshot 表（#179 B 方案：判断用户是否改过平台字段）；
/// v6：新增 import_batches 表（#179 §3 的批次记录）；
/// v7：新增 collections 与 collection_items 表（#169 备份格式里的集合与集合关联）；
/// v8：新增 item_content 表（知乎正文按需抓取后的离线缓存）。
const int librarySchemaVersion = 8;
const String libraryFileName = 'bookmarkhub.db';

// ── #252：带占位符的文案常量（值逐字等于 copy/ui-strings.json 的登记文案）──

/// `fail.db_version_newer`：库版本比应用新，拒绝降级。
const String failDbVersionNewer =
    '数据库版本比应用新（库 v{oldVersion} / 应用 v{newVersion}），已拒绝降级以免丢数据。';

/// `fail.db_upgrade_rolled_back`：升级失败已回退。
const String failDbUpgradeRolledBack = '数据库升级失败，已回退到旧库（备份：{backupPath}）。';

/// 条目表字段，与 `docs/item.schema.json` 的字段名逐一对齐。
const List<String> itemTableColumns = <String>[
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
  'importBatchId',
  'extra',
];

/// 迁移失败异常：已回退到旧库，调用方可以明确告知用户。
class LibraryMigrationException implements Exception {
  LibraryMigrationException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => 'LibraryMigrationException: $message';
}

/// 选择数据库驱动：Android/iOS 走 sqflite 平台实现，桌面与测试走 FFI。
DatabaseFactory libraryDatabaseFactory() {
  if (Platform.isAndroid || Platform.isIOS) {
    return sqflite.databaseFactory;
  }
  sqfliteFfiInit();
  return databaseFactoryFfi;
}

Future<Database> openLibraryDatabase(
  String path, {
  DatabaseFactory? factory,
  Future<void> Function(Database db, int oldVersion)? onUpgradeHook,
}) async {
  final DatabaseFactory dbFactory = factory ?? libraryDatabaseFactory();
  return dbFactory.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: librarySchemaVersion,
      onConfigure: (Database db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (Database db, int version) => _createAll(db),
      onUpgrade: (Database db, int oldVersion, int newVersion) async {
        // 迁移前先备份由 openLibraryWithBackup 负责；这里只做版本升级。
        if (oldVersion < 2) {
          await _createTrashAndTags(db);
        }
        if (oldVersion < 3) {
          await _addExtraIfMissing(db);
        }
        if (oldVersion < 4) {
          await _createSettingsTable(db);
        }
        if (oldVersion < 5) {
          await _createPlatformSnapshotTable(db);
        }
        if (oldVersion < 6) {
          await _createImportBatchesTable(db);
        }
        if (oldVersion < 7) {
          await _createCollectionsTables(db);
        }
        if (oldVersion < 8) {
          await createItemContentTable(db);
        }
        if (onUpgradeHook != null) {
          await onUpgradeHook(db, oldVersion);
        }
      },
      onDowngrade: (Database db, int oldVersion, int newVersion) async {
        throw LibraryMigrationException(
          failDbVersionNewer
              .replaceAll('{oldVersion}', '$oldVersion')
              .replaceAll('{newVersion}', '$newVersion'),
        );
      },
    ),
  );
}

/// 打开（必要时先备份再升级）书库；升级失败回退旧库并抛 [LibraryMigrationException]。
Future<Database> openLibraryWithBackup(
  String path, {
  DatabaseFactory? factory,
  Future<void> Function(Database db, int oldVersion)? onUpgradeHook,
}) async {
  final File file = File(path);
  if (!await file.exists()) {
    return openLibraryDatabase(
      path,
      factory: factory,
      onUpgradeHook: onUpgradeHook,
    );
  }
  final String backupPath =
      '$path.bak.${DateTime.now().millisecondsSinceEpoch}';
  await file.copy(backupPath);
  try {
    final Database db = await openLibraryDatabase(
      path,
      factory: factory,
      onUpgradeHook: onUpgradeHook,
    );
    // 升级成功，清掉本次备份。
    try {
      await File(backupPath).delete();
    } catch (_) {
      // 备份清理失败不影响使用。
    }
    return db;
  } catch (error) {
    // 升级失败：丢掉半成品，恢复备份，保证旧数据仍可读。
    try {
      await file.delete();
    } catch (_) {}
    await File(backupPath).copy(path);
    throw LibraryMigrationException(
      failDbUpgradeRolledBack.replaceAll('{backupPath}', backupPath),
      cause: error,
    );
  }
}

Future<void> _createAll(Database db) async {
  await db.execute('''
    CREATE TABLE items (
      id TEXT PRIMARY KEY,
      contentKey TEXT NOT NULL,
      sourceType TEXT NOT NULL,
      platform TEXT NOT NULL,
      nativeId TEXT NOT NULL,
      title TEXT NOT NULL,
      summary TEXT,
      url TEXT NOT NULL,
      jumpUrl TEXT NOT NULL,
      coverUrl TEXT,
      authorName TEXT,
      authorUrl TEXT,
      collectedAt TEXT,
      timeConfidence TEXT NOT NULL,
      sourceFolderId TEXT,
      sourceFolderName TEXT,
      tags TEXT NOT NULL DEFAULT '[]',
      note TEXT,
      status TEXT NOT NULL DEFAULT 'available',
      favoriteState TEXT NOT NULL DEFAULT 'unknown',
      likeState TEXT NOT NULL DEFAULT 'unknown',
      importedAt TEXT NOT NULL,
      lastSeenAt TEXT NOT NULL,
      importBatchId TEXT NOT NULL,
      extra TEXT
    )
  ''');
  await db.execute('''
    CREATE TABLE sync_units (
      id TEXT PRIMARY KEY,
      platform TEXT NOT NULL,
      folder_id TEXT NOT NULL,
      folder_name TEXT NOT NULL,
      name TEXT NOT NULL,
      item_count INTEGER NOT NULL DEFAULT 0,
      status TEXT NOT NULL DEFAULT 'normal',
      created_at TEXT NOT NULL,
      UNIQUE (platform, folder_id)
    )
  ''');
  await _createTrashAndTags(db);
  await _createSettingsTable(db);
  await _createPlatformSnapshotTable(db);
  await _createImportBatchesTable(db);
  await _createCollectionsTables(db);
  await createItemContentTable(db);
}

/// v5：平台值快照表（#179 §4.3 的 B 方案）。
///
/// 记「上次从平台写进来的值」：同步时本地值 ≠ 快照值 ⇒ 用户改过 ⇒ 不覆盖。
/// 没有快照的行表示「还没从平台写过」，判不了改过与否。
Future<void> _createPlatformSnapshotTable(Database db) async {
  await db.execute('''
    CREATE TABLE IF NOT EXISTS platform_value_snapshot (
      item_id TEXT NOT NULL,
      field TEXT NOT NULL,
      value TEXT,
      updated_at TEXT NOT NULL,
      PRIMARY KEY (item_id, field)
    )
  ''');
}

/// v6：批次记录表（#179 §3.2；字段照模型 ImportBatch）。
Future<void> _createImportBatchesTable(Database db) async {
  await db.execute('''
    CREATE TABLE IF NOT EXISTS import_batches (
      id TEXT PRIMARY KEY,
      kind TEXT NOT NULL,
      account_id TEXT NOT NULL,
      started_at TEXT NOT NULL,
      finished_at TEXT NOT NULL,
      status TEXT NOT NULL,
      fetched INTEGER NOT NULL DEFAULT 0,
      added INTEGER NOT NULL DEFAULT 0,
      updated INTEGER NOT NULL DEFAULT 0,
      skipped INTEGER NOT NULL DEFAULT 0,
      failed INTEGER NOT NULL DEFAULT 0,
      truncated INTEGER NOT NULL DEFAULT 0,
      error_code TEXT,
      error_message TEXT,
      skipped_incomplete INTEGER NOT NULL DEFAULT 0,
      skipped_duplicate INTEGER NOT NULL DEFAULT 0
    )
  ''');
}

Future<void> _createTrashAndTags(Database db) async {
  await db.execute('''
    CREATE TABLE trash_items (
      id TEXT PRIMARY KEY,
      title TEXT NOT NULL,
      platform TEXT NOT NULL,
      tags TEXT NOT NULL DEFAULT '[]',
      note TEXT,
      collection_name TEXT,
      collection_available INTEGER NOT NULL DEFAULT 1,
      deleted_at TEXT NOT NULL,
      expires_at TEXT NOT NULL
    )
  ''');
  await db.execute('''
    CREATE TABLE tags (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL UNIQUE
    )
  ''');
}

/// v3：items 补 `extra` 列（schema 的第 25 个字段）；旧库升级时补，已有则跳过。
Future<void> _addExtraIfMissing(Database db) async {
  final List<Map<String, Object?>> info =
      await db.rawQuery('PRAGMA table_info(items)');
  final Set<String> columns =
      info.map((Map<String, Object?> row) => row['name'] as String).toSet();
  if (!columns.contains('extra')) {
    await db.execute('ALTER TABLE items ADD COLUMN extra TEXT');
  }
}

/// v4：应用设置的键值表（通知开关、是否申请过权限等）。
Future<void> _createSettingsTable(Database db) async {
  await db.execute('''
    CREATE TABLE IF NOT EXISTS settings (
      key TEXT PRIMARY KEY,
      value TEXT NOT NULL
    )
  ''');
}

/// v7：集合与集合关联（#169 的备份格式里有这两个数组，导入要能落库）。
///
/// **只新建表，不动 `items`**——`test/db_test.dart` 断言 `items` 的列集合与
/// `docs/item.schema.json` 逐字相等，给它加列会直接破掉那条断言。
Future<void> _createCollectionsTables(Database db) async {
  await db.execute('''
    CREATE TABLE IF NOT EXISTS collections (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      description TEXT,
      sort_order INTEGER NOT NULL DEFAULT 0
    )
  ''');
  await db.execute('''
    CREATE TABLE IF NOT EXISTS collection_items (
      collection_id TEXT NOT NULL,
      item_id TEXT NOT NULL,
      PRIMARY KEY (collection_id, item_id)
    )
  ''');
}

/// 键值存储：设置项与开关落库用。
abstract class KeyValueStore {
  Future<String?> read(String key);

  Future<void> write(String key, String value);
}

class SqliteKeyValueStore implements KeyValueStore {
  SqliteKeyValueStore(this.db);

  final Database db;

  @override
  Future<String?> read(String key) async {
    final List<Map<String, Object?>> rows = await db.query(
      'settings',
      where: 'key = ?',
      whereArgs: <Object?>[key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  @override
  Future<void> write(String key, String value) async {
    await db.insert(
      'settings',
      <String, Object?>{'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}

// ── 条目仓库 ───────────────────────────────────────────────────────

abstract class ItemRepository {
  Future<List<FavEntry>> loadAll();

  Future<void> saveAll(List<FavEntry> entries);

  Future<void> delete(String id);

  /// 更新一条条目的标题（#232：详情页「改标题」入口的落点）。
  ///
  /// 返回**受影响行数**。调用方必须判 `affected != 1` 为失败——命中 0 行
  /// （`rowId` 为空串、或库行已被删）**不算改成功**，不能静默当作成功。
  ///
  /// 同时清掉该行 `extra.titleMissing`：改标题是「标题待补」这个标记的出口
  /// （#231 §2.1 第 3 条）。
  Future<int> updateItemTitle(String rowId, String newTitle);
}

const Map<String, String> _platformKeys = <String, String>{
  'B站': 'bilibili',
  '知乎': 'zhihu',
  '小红书': 'xiaohongshu',
  '小黑盒': 'xiaoheihe',
  '贴吧': 'tieba',
  '浏览器': 'browser',
};

class SqliteItemRepository implements ItemRepository {
  SqliteItemRepository(this.db);

  final Database db;

  @override
  Future<List<FavEntry>> loadAll() async {
    final List<Map<String, Object?>> rows = await db.query('items');
    return rows.map(favEntryFromRow).toList();
  }

  @override
  Future<void> saveAll(List<FavEntry> entries) async {
    final String now = DateTime.now().toIso8601String();
    await db.transaction((Transaction txn) async {
      for (final FavEntry entry in entries) {
        final String platformKey =
            _platformKeys[entry.platform] ?? entry.platform;
        final String nativeId = entry.id;
        final String contentKey = '$platformKey:$nativeId';
        final String id = '$platformKey:$nativeId:favorite';
        final String url = platformKey == 'bilibili'
            ? 'https://www.bilibili.com/video/$nativeId'
            : '';
        await txn.insert(
          'items',
          <String, Object?>{
            'id': id,
            'contentKey': contentKey,
            'sourceType': 'favorite',
            'platform': platformKey,
            'nativeId': nativeId,
            'title': entry.title.isEmpty ? itemPlaceholderTitle : entry.title,
            'summary': entry.summary,
            'url': url,
            'jumpUrl': url,
            'coverUrl': entry.coverUrl,
            'authorName': entry.authorName,
            'authorUrl': null,
            'collectedAt': entry.collectedAt?.toIso8601String(),
            'timeConfidence': entry.collectedAt == null ? 'unknown' : 'exact',
            'sourceFolderId': null,
            'sourceFolderName': entry.sourceFolderName,
            'tags': '[]',
            'note': null,
            'status': entry.available ? 'available' : 'gone',
            'favoriteState': 'on',
            'likeState': 'unknown',
            'importedAt': now,
            'lastSeenAt': now,
            'importBatchId': 'local',
            // 补过默认标题的条目在 extra 里留标记，界面据此区分「平台真名」与「我们补的」。
            'extra': entry.title.isEmpty
                ? jsonEncode(<String, Object?>{'titleMissing': true})
                : null,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  @override
  Future<void> delete(String id) async {
    await db.delete('items', where: 'nativeId = ?', whereArgs: <Object?>[id]);
  }

  @override
  Future<int> updateItemTitle(String rowId, String newTitle) async {
    final String now = DateTime.now().toIso8601String();
    return db.transaction((Transaction txn) async {
      final List<Map<String, Object?>> rows = await txn.query(
        'items',
        where: 'id = ?',
        whereArgs: <Object?>[rowId],
        limit: 1,
      );
      if (rows.isEmpty) return 0;
      // 改标题是「标题待补」这个标记的出口（#231 §2.1 第 3 条）：把该行的
      // extra.titleMissing 清掉，**extra 里其余字段原样保留**（如手动添加的
      // `manual: true`）。清完为空就写 null。
      final Map<String, Object?> extra = decodeExtraMap(rows.first['extra'])
        ..remove('titleMissing');
      return await txn.update(
        'items',
        <String, Object?>{
          'title': newTitle,
          'extra': extra.isEmpty ? null : jsonEncode(extra),
          'lastSeenAt': now,
        },
        where: 'id = ?',
        whereArgs: <Object?>[rowId],
      );
    });
  }
}

// ── 同步写入仓库（#179 写入管线）────────────────────────────────────

/// SQLite 版的同步写入存储。
///
/// 三条规则在这里落地：
/// - **用户改过的内容不被覆盖**：`tags` / `note` 是用户所有，更新时根本不碰；
///   `title` / `summary` 靠 `platform_value_snapshot` 快照判定（#179 §4.3 B 方案）；
/// - **不写半成品**：一条的写入与快照更新放在同一个事务里；
/// - **一批一记录**：批次写 `import_batches`。
class SqliteSyncItemStore implements SyncItemStore {
  SqliteSyncItemStore(this.db);

  final Database db;

  @override
  Future<ExistingItem?> find(String id) async {
    final List<Map<String, Object?>> rows = await db.query(
      'items',
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final List<Map<String, Object?>> snapshotRows = await db.query(
      'platform_value_snapshot',
      where: 'item_id = ?',
      whereArgs: <Object?>[id],
    );
    final Map<String, Object?> snapshot = <String, Object?>{};
    for (final Map<String, Object?> row in snapshotRows) {
      snapshot[row['field'] as String] = row['value'];
    }
    return ExistingItem(values: rows.first, snapshot: snapshot);
  }

  @override
  Future<void> upsert(SyncWrite write) async {
    await db.transaction((Transaction txn) async {
      if (write.isNew) {
        await txn.insert('items', <String, Object?>{
          'id': write.id,
          'contentKey': write.contentKey,
          'sourceType': write.sourceType,
          'platform': write.platform,
          'nativeId': write.nativeId,
          'title': write.fields['title'] ?? placeholderTitle,
          'summary': write.fields['summary'],
          'url': write.fields['url'],
          'jumpUrl': write.fields['jumpUrl'],
          'coverUrl': write.fields['coverUrl'],
          'authorName': write.fields['authorName'],
          'authorUrl': write.fields['authorUrl'],
          'collectedAt': write.fields['collectedAt'],
          'timeConfidence': write.fields['timeConfidence'] ?? 'unknown',
          'sourceFolderId': write.fields['sourceFolderId'],
          'sourceFolderName': write.fields['sourceFolderName'],
          // 用户所有：首次写入给默认空值，之后永不覆盖。
          'tags': '[]',
          'note': null,
          'status': write.fields['status'] ?? 'available',
          'favoriteState': write.fields['favoriteState'] ?? 'unknown',
          'likeState': write.fields['likeState'] ?? 'unknown',
          'importedAt': write.importedAt,
          'lastSeenAt': write.lastSeenAt,
          'importBatchId': write.importBatchId,
          'extra': write.fields['extra'],
        });
      } else {
        // 只写这次真正要改的字段；tags / note 不在 SET 里，永不被覆盖。
        final Map<String, Object?> values = <String, Object?>{
          for (final MapEntry<String, Object?> entry in write.fields.entries)
            entry.key: entry.value,
          'lastSeenAt': write.lastSeenAt,
        };
        // 平台侧什么都没变时，importBatchId 保持原样（它记的是「写入这条内容的那一批」）。
        if (write.fields.isNotEmpty) {
          values['importBatchId'] = write.importBatchId;
        }
        await txn.update(
          'items',
          values,
          where: 'id = ?',
          whereArgs: <Object?>[write.id],
        );
      }
      // 快照：记「上次从平台写进来的值」，供下一次判定用户改没改过。
      for (final MapEntry<String, Object?> entry in write.snapshot.entries) {
        await txn.insert(
          'platform_value_snapshot',
          <String, Object?>{
            'item_id': write.id,
            'field': entry.key,
            'value': entry.value == null ? null : '${entry.value}',
            'updated_at': write.lastSeenAt,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  @override
  Future<void> saveBatch(SyncBatch batch) async {
    await db.insert(
      'import_batches',
      batch.toRow(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<bool> hasSyncedFolder(String platform, String folderId) async {
    final List<Map<String, Object?>> rows = await db.query(
      'items',
      where: 'platform = ? AND sourceFolderId = ?',
      whereArgs: <Object?>[platform, folderId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }
}

// ── 检索数据层（#221 / #181 §3.1 的 LIKE 兜底路径）───────────────────

/// 七类检索字段各对应 `items` 表的哪一列 / 哪个表达式（#181 §2.1 的七行，
/// **顺序照文档**）。交单里这张对照表就是验收要的「七类分别对应哪一列」。
///
/// | #181 §2.1 | items 表 |
/// | --- | --- |
/// | 标题 | `title` |
/// | 正文/简介 | `summary`（文档写明「平台的简介或摘要，模型里没有独立 body 字段」） |
/// | 作者 | `authorName` |
/// | 备注 | `note` |
/// | 标签名 | `tags`（JSON 数组，按元素比，见 [_tagsExpression]） |
/// | 来源收藏夹 | `sourceFolderName` |
/// | 平台 | `platform` 经 [platformLabels] 还原的**显示名**（不是 `bilibili` 标识串） |
const Map<String, String> searchFieldSources = <String, String>{
  '标题': 'title',
  '正文/简介': 'summary',
  '作者': 'authorName',
  '备注': 'note',
  '标签名': 'tags',
  '来源收藏夹': 'sourceFolderName',
  '平台': 'platform（显示名）',
};

/// 在库里按关键词检索（#181 §3.1 的 LIKE 兜底路径）。
///
/// - **大小写不敏感**：每处 LIKE **显式写 `NOCASE`**（#181 §3.1 第 55 行要求，
///   **不靠 SQLite 碰巧成立的默认行为**——V1 没写，ASCII 上才碰巧成立）；
/// - **正文中间命中可查**：`%词%` 子串匹配（#212 实测确认的行为）；
/// - **多词 AND**：每个词都要命中参与字段之一（#181 §3.4）；
/// - 参与字段：见 [searchableColumns] 的七类（#181 §2.1）。其中**平台按显示名
///   比对**（§2.1 第 32 行「按平台显示名命中（如搜『B站』）」），所以查的是
///   [platformLabels] 里该行的显示名，**不查 `bilibili` 这类平台标识串**；
/// - **V2 的 `tags` 列存的是标签名的 JSON 数组**，子串匹配能命中其中的标签名；
///   **没有另建 `tags_text` 列**——建列要升 schema 版本，而升版本要动备份逻辑，
///   而 LIKE 本来也用不上普通索引（取舍见交单）。
Future<SearchOutcome> searchItems(Database db, String rawKeyword) async {
  final List<String> words = splitSearchKeywords(rawKeyword);
  if (words.isEmpty) {
    return const SearchOutcome(
      entries: <FavEntry>[],
      totalCount: 0,
      returnedCount: 0,
      truncatedByResultLimit: false,
      truncatedByScanLimit: false,
    );
  }

  // 每个词一组条件：词与字段之间「任一字段命中即可」，词与词之间 AND。
  final List<String> wordClauses = <String>[];
  final List<Object?> likeArgs = <Object?>[];
  for (final String word in words) {
    final String like = _likeSubstringPattern(word);
    final List<String> parts = <String>[];
    for (final String source in searchFieldSources.values) {
      if (source == 'tags') {
        // 标签：逐个元素比，而不是比 `["甲","乙"]` 这整串 JSON。
        // 整串比会让「甲」「乙」这种跨引号边界的词误命中。
        parts.add('EXISTS (SELECT 1 FROM json_each(s.tags) AS t '
            "WHERE t.value LIKE ? COLLATE NOCASE ESCAPE '\\')");
      } else if (source.startsWith('platform')) {
        parts.add("${_platformLabelCase('platform')} "
            "LIKE ? COLLATE NOCASE ESCAPE '\\'");
      } else {
        parts.add("$source LIKE ? COLLATE NOCASE ESCAPE '\\'");
      }
      likeArgs.add(like);
    }
    wordClauses.add('(${parts.join(' OR ')})');
  }
  final String where = wordClauses.join(' AND ');

  // 兜底扫描：单次最多扫 searchScanLimit 行（#181 §3.1 兜底行）。
  // 子查询要带别名 `s`：标签那一路要在 EXISTS 里引用这一行的 `tags`；
  // 同时把 `rowid` 作为 `_seq` 带出来，外层才能按同一顺序取前 N 行。
  const String scanned =
      '(SELECT *, rowid AS _seq FROM items ORDER BY rowid LIMIT ?) AS s';

  // 全表（不设扫描上限）用同一个别名 `s`，让 $where 里的 `s.tags` 在两处都能解析。
  const String wholeTable = '(SELECT *, rowid AS _seq FROM items) AS s';

  // ① 扫描上限内的命中数（前 searchScanLimit 行里数出来）。
  final List<Map<String, Object?>> countRows = await db.rawQuery(
    'SELECT COUNT(*) AS n FROM $scanned WHERE $where',
    <Object?>[searchScanLimit, ...likeArgs],
  );
  final int totalCount = (countRows.first['n'] as int?) ?? 0;

  // 外层按 `_seq` 排序再取前 searchResultLimit 行：内层排序不保证透到外层。
  final List<Map<String, Object?>> rows = await db.rawQuery(
    'SELECT * FROM $scanned WHERE $where ORDER BY _seq LIMIT ?',
    <Object?>[searchScanLimit, ...likeArgs, searchResultLimit],
  );

  // ② 全表命中数（**不设扫描上限**）——用来判断「扫描有没有真的漏掉命中」。
  //
  // 扫描上限真正生效 ⇔ 有命中被挡在扫描上限之外，即「全表命中数 > 前 N 行内
  // 命中数」。**不能判「库里总行数 > 扫描上限」**：那样库里条目一多、结果其实
  // 是完整的，也会冒出「结果可能不完整」（#230 的口径是「只在真触到上限时出现」）。
  final List<Map<String, Object?>> fullRows = await db.rawQuery(
    'SELECT COUNT(*) AS n FROM $wholeTable WHERE $where',
    <Object?>[...likeArgs],
  );
  final int fullCount = (fullRows.first['n'] as int?) ?? 0;
  final bool truncatedByScanLimit = fullCount > totalCount;

  final List<FavEntry> entries = rows.map(favEntryFromRow).toList();
  return SearchOutcome(
    entries: entries,
    totalCount: totalCount,
    returnedCount: entries.length,
    // 「结果条数被截断」是对**扫描范围内那批命中**说的：上限挡掉的是看得见的
    // 那部分。扫描本身漏掉的条数，由 truncatedByScanLimit 那条单独表达。
    truncatedByResultLimit: totalCount > entries.length,
    truncatedByScanLimit: truncatedByScanLimit,
  );
}

/// LIKE 模式里的转义字符（配合每处 `LIKE … ESCAPE '\'` 使用）。
///
/// 反斜杠在 Dart 与 SQL 两个字面量里都要转义，所以单独提成常量，
/// 免得某处漏写变成「没有 ESCAPE 的裸通配符」。
const String _likeEscape = r'\';

/// 把用户搜索词转成「按字面比」的 LIKE 子串模式：`%词%`。
///
/// **`%`、`_`、`\` 必须转义**：它们在 LIKE 里分别是「任意串」「任意单字符」
/// 「转义字符本身」。不转义时用户搜 `_` 会把库里所有条目都命中（`_` 匹配任意
/// 一个字符），搜 `\` 也找不到真正含反斜杠的条目——**子串匹配应当按字面比**
/// （白砚 #221 第 1 轮验收退回的那一处）。
///
/// 转义顺序要紧：**先转 `\` 再转 `%` 与 `_`**，否则会把刚加进去的转义符又转一遍。
String _likeSubstringPattern(String word) {
  // 用 `${_likeEscape}_` 而不是 `$_likeEscape_`：后者会被当成标识符 `_likeEscape_`。
  final String escaped = word
      .replaceAll(_likeEscape, '$_likeEscape$_likeEscape')
      .replaceAll('%', '$_likeEscape%')
      .replaceAll('_', '${_likeEscape}_');
  return '%$escaped%';
}

/// 平台标识列 → 显示名的 CASE 表达式（`bilibili` → `B站`，同 [platformLabels]）。
///
/// 直接查 `platform` 列只能命中 `bilibili` 这类内部标识，而 #181 §2.2 明确
/// 「内部标识串不参与匹配」、§2.1 要求「按平台显示名命中」。显示名只存在于
/// Dart 侧的 [platformLabels]，所以在 SQL 里用 CASE 还原成显示名再比。
///
/// **映射没有第二份**：CASE 的分支直接由 [platformLabels] 生成，改一处两边都变。
String _platformLabelCase(String column) {
  String quoted(String value) => "'${value.replaceAll("'", "''")}'";
  final StringBuffer buffer = StringBuffer('CASE $column');
  for (final MapEntry<String, String> entry in platformLabels.entries) {
    buffer.write(
      ' WHEN ${quoted(entry.key)} THEN ${quoted(entry.value)}',
    );
  }
  buffer.write(' ELSE $column END');
  return buffer.toString();
}

// ── 手动添加链接的存储（#199）──────────────────────────────────────

/// 真实库版的手动添加：按内容去重键 / 规范化 URL 查重，写入一条 `sourceType=bookmark` 的条目。
class SqliteLinkAddRepository implements LinkAddRepository {
  SqliteLinkAddRepository(this.db);

  final Database db;

  @override
  Future<FavEntry?> findByContentKey(String contentKey) async {
    final List<Map<String, Object?>> rows = await db.query(
      'items',
      where: 'contentKey = ?',
      whereArgs: <Object?>[contentKey],
      limit: 1,
    );
    return rows.isEmpty ? null : favEntryFromRow(rows.first);
  }

  @override
  Future<FavEntry?> findByUrl(String url) async {
    final List<Map<String, Object?>> rows = await db.query(
      'items',
      where: 'url = ?',
      whereArgs: <Object?>[url],
      limit: 1,
    );
    return rows.isEmpty ? null : favEntryFromRow(rows.first);
  }

  @override
  Future<FavEntry> insertBookmark(LinkAddDraft draft) async {
    final DateTime now = DateTime.now();
    final String batchId = 'manual-${now.microsecondsSinceEpoch}';
    // 标题只有两档来源（#199 §4.1 的 ① 与 ③），两者都算「待补」：
    // ① 是从分享文本里猜的，③ 是占位。所以 extra.titleMissing 一律为 true。
    final bool missing = draft.title == null || draft.title!.isEmpty;
    final String title = missing ? itemPlaceholderTitle : draft.title!;
    final String extra = jsonEncode(<String, Object?>{
      'titleMissing': true,
      'manual': true,
    });

    await db.transaction((Transaction txn) async {
      await txn.insert('items', <String, Object?>{
        'id': draft.id,
        'contentKey': draft.contentKey,
        'sourceType': 'bookmark',
        'platform': draft.platform,
        'nativeId': draft.nativeId,
        'title': title,
        'summary': null,
        'url': draft.url,
        'jumpUrl': draft.url,
        'coverUrl': null,
        'authorName': null,
        'authorUrl': null,
        // 用户没说收藏时间，不编一个（#199 §4.4）。
        'collectedAt': null,
        'timeConfidence': 'unknown',
        'sourceFolderId': null,
        'sourceFolderName': null,
        'tags': '[]',
        'note': null,
        'status': 'available',
        // 平台侧状态未验证，不能假设「已收藏」。
        'favoriteState': 'unknown',
        'likeState': 'unknown',
        'importedAt': now.toIso8601String(),
        'lastSeenAt': now.toIso8601String(),
        'importBatchId': batchId,
        'extra': extra,
      });
      // 批次 kind=manual（#199 §7 的扩充）。
      await txn.insert(
        'import_batches',
        SyncBatch(
          id: batchId,
          kind: 'manual',
          accountId: 'manual',
          startedAt: now,
          finishedAt: now,
          status: BatchStatus.succeeded,
          fetched: 1,
          added: 1,
          updated: 0,
          skipped: 0,
          failed: 0,
          truncated: false,
        ).toRow(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });

    final List<Map<String, Object?>> rows = await db.query(
      'items',
      where: 'id = ?',
      whereArgs: <Object?>[draft.id],
      limit: 1,
    );
    return favEntryFromRow(rows.first);
  }
}

// ── 回收站仓库 ─────────────────────────────────────────────────────

class SqliteTrashRepository implements TrashRepository {
  SqliteTrashRepository(this.db, {this.clock});

  final Database db;
  final DateTime Function()? clock;

  @override
  DateTime now() => clock?.call() ?? DateTime.now();

  @override
  Future<List<TrashItem>> loadItems() async {
    final List<Map<String, Object?>> rows = await db.query(
      'trash_items',
      orderBy: 'deleted_at DESC',
    );
    return rows.map(_fromRow).toList();
  }

  TrashItem _fromRow(Map<String, Object?> row) {
    final List<Object?> rawTags =
        (jsonDecode((row['tags'] as String?) ?? '[]') as List<dynamic>);
    return TrashItem(
      id: row['id'] as String,
      title: row['title'] as String,
      platform: row['platform'] as String,
      deletedAt: DateTime.parse(row['deleted_at'] as String),
      expiresAt: DateTime.parse(row['expires_at'] as String),
      tags: rawTags.map((Object? tag) => '$tag').toList(),
      note: (row['note'] as String?) ?? '',
      collectionName: (row['collection_name'] as String?) ?? '',
      collectionAvailable: (row['collection_available'] as int?) == 1,
    );
  }

  /// 删除条目时写入回收站（快照，含标签与备注）。
  Future<void> add(TrashItem item) async {
    await db.insert(
      'trash_items',
      <String, Object?>{
        'id': item.id,
        'title': item.title,
        'platform': item.platform,
        'tags': jsonEncode(item.tags),
        'note': item.note,
        'collection_name': item.collectionName,
        'collection_available': item.collectionAvailable ? 1 : 0,
        'deleted_at': item.deletedAt.toIso8601String(),
        'expires_at': item.expiresAt.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<int> cleanupExpired() async {
    return db.delete(
      'trash_items',
      where: 'expires_at <= ?',
      whereArgs: <Object?>[now().toIso8601String()],
    );
  }

  @override
  Future<TrashItem?> restore(String id) async {
    final List<Map<String, Object?>> rows = await db.query(
      'trash_items',
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final TrashItem item = _fromRow(rows.first);
    await db.delete('trash_items', where: 'id = ?', whereArgs: <Object?>[id]);
    return item;
  }

  @override
  Future<void> purge(String id) async {
    await db.delete('trash_items', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  @override
  Future<void> empty() async {
    await db.delete('trash_items');
  }
}

// ── 同步单元仓库 ───────────────────────────────────────────────────

class SqliteSyncUnitRepository implements SyncUnitRepository {
  SqliteSyncUnitRepository(
    this.db, {
    CredentialStore? credentials,
    PlatformAdapterProvider? adapterProvider,
    HttpTransport? transport,
  })  : _credentials = credentials,
        _adapterProvider = adapterProvider,
        _transport = transport ?? const RealHttpTransport();

  final Database db;
  final CredentialStore? _credentials;
  final PlatformAdapterProvider? _adapterProvider;
  final HttpTransport _transport;
  int _version = 1;

  @override
  int get version => _version;

  SyncUnit _fromRow(Map<String, Object?> row) => SyncUnit(
        id: row['id'] as String,
        platform: SyncPlatform.values.firstWhere(
          (SyncPlatform value) => value.name == row['platform'],
          orElse: () => SyncPlatform.bilibili,
        ),
        folderId: row['folder_id'] as String,
        folderName: row['folder_name'] as String,
        name: row['name'] as String,
        itemCount: (row['item_count'] as int?) ?? 0,
        status: SyncUnitStatus.values.firstWhere(
          (SyncUnitStatus value) => value.name == row['status'],
          orElse: () => SyncUnitStatus.normal,
        ),
      );

  @override
  Future<List<SyncUnit>> loadUnits() async {
    await _registerSyncedFolders();
    await _refreshUnitCounts();
    final List<Map<String, Object?>> rows = await db.query(
      'sync_units',
      orderBy: 'created_at ASC',
    );
    return rows.map(_fromRow).toList();
  }

  /// 把已经同步进库的收藏夹补登记为同步单元。
  ///
  /// 登录后收藏箱会自动同步全部收藏夹，但此前不会在同步单元表留痕，
  /// 导致条目详情与同步单元页都看不到真实来源。这里按条目里的
  /// `platform + sourceFolderId` 补建单元（已有则跳过），后续同步、
  /// 条目数与详情展示都以此为同一份事实。
  Future<void> _registerSyncedFolders() async {
    await db.execute(
      'CREATE TABLE IF NOT EXISTS dismissed_sync_folders ('
      'platform TEXT NOT NULL, '
      'folder_id TEXT NOT NULL, '
      'PRIMARY KEY (platform, folder_id)'
      ')',
    );
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT platform, sourceFolderId AS folderId, '
      'MAX(sourceFolderName) AS folderName, COUNT(*) AS itemCount '
      'FROM items '
      "WHERE sourceFolderId IS NOT NULL AND sourceFolderId != '' "
      'GROUP BY platform, sourceFolderId',
    );
    for (final Map<String, Object?> row in rows) {
      final String platform = (row['platform'] as String?) ?? '';
      final String folderId = (row['folderId'] as String?) ?? '';
      if (platform.isEmpty || folderId.isEmpty) continue;
      final List<Map<String, Object?>> dismissed = await db.query(
        'dismissed_sync_folders',
        where: 'platform = ? AND folder_id = ?',
        whereArgs: <Object?>[platform, folderId],
        limit: 1,
      );
      if (dismissed.isNotEmpty) continue;
      final List<Map<String, Object?>> existing = await db.query(
        'sync_units',
        where: 'platform = ? AND folder_id = ?',
        whereArgs: <Object?>[platform, folderId],
        limit: 1,
      );
      if (existing.isNotEmpty) continue;
      final String folderName = ((row['folderName'] as String?) ?? '').trim();
      final String name = folderName.isNotEmpty ? folderName : folderId;
      await db.insert('sync_units', <String, Object?>{
        'id': 'unit-auto-$platform-$folderId-'
            '${DateTime.now().microsecondsSinceEpoch}',
        'platform': platform,
        'folder_id': folderId,
        'folder_name': folderName.isNotEmpty ? folderName : folderId,
        'name': name,
        'item_count': (row['itemCount'] as int?) ?? 0,
        'status': SyncUnitStatus.normal.name,
        'created_at': DateTime.now().toIso8601String(),
      });
    }
  }

  /// 按条目表里的真实来源夹回写每个同步单元的条目数。
  Future<void> _refreshUnitCounts() async {
    final List<Map<String, Object?>> units = await db.query(
      'sync_units',
      columns: <String>['id', 'platform', 'folder_id', 'item_count'],
    );
    for (final Map<String, Object?> unit in units) {
      final int count = await _countFolderItems(
        (unit['platform'] as String?) ?? '',
        (unit['folder_id'] as String?) ?? '',
      );
      if (count == ((unit['item_count'] as int?) ?? 0)) continue;
      await db.update(
        'sync_units',
        <String, Object?>{'item_count': count},
        where: 'id = ?',
        whereArgs: <Object?>[unit['id']],
      );
    }
  }

  Future<int> _countFolderItems(String platform, String folderId) async {
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT COUNT(*) AS n FROM items '
      'WHERE platform = ? AND sourceFolderId = ?',
      <Object?>[platform, folderId],
    );
    return (rows.isEmpty ? 0 : (rows.first['n'] as int?) ?? 0);
  }

  @override
  Future<FolderLoadResult> loadFolders(SyncPlatform platform) =>
      loadFoldersWithAdapters(
        platform,
        credentials: _credentials,
        provider: _provider,
      );

  PlatformAdapter? _provider(SyncPlatform platform, String cookie) =>
      _adapterProvider?.call(platform, cookie) ??
      defaultAdapterProvider(platform, cookie, _transport);

  @override
  Future<SaveUnitsResult> saveUnits(
    List<UnitDraft> drafts, {
    required int expectedVersion,
  }) async {
    if (expectedVersion != _version) {
      return const SaveUnitsResult.lockChanged();
    }
    // 保存前拦截：不可用档一律**不创建单元**（#195 §4.2）。
    for (final UnitDraft draft in drafts) {
      if (!draft.platform.selectable) {
        return SaveUnitsResult.unavailable(draft.platform);
      }
    }
    final List<UniqueConflict> conflicts = <UniqueConflict>[];
    for (final UnitDraft draft in drafts) {
      final List<Map<String, Object?>> rows = await db.query(
        'sync_units',
        where: 'platform = ? AND folder_id = ?',
        whereArgs: <Object?>[draft.platform.name, draft.folderId],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        conflicts.add(UniqueConflict(
          folderName: draft.folderName,
          unitName: rows.first['name'] as String,
        ));
      }
    }
    if (conflicts.isNotEmpty) {
      return SaveUnitsResult.conflicts(conflicts);
    }
    final List<SyncUnit> created = <SyncUnit>[];
    await db.execute(
      'CREATE TABLE IF NOT EXISTS dismissed_sync_folders ('
      'platform TEXT NOT NULL, '
      'folder_id TEXT NOT NULL, '
      'PRIMARY KEY (platform, folder_id)'
      ')',
    );
    try {
      await db.transaction((Transaction txn) async {
        for (final UnitDraft draft in drafts) {
          final String id =
              'unit-${DateTime.now().microsecondsSinceEpoch}-${created.length}';
          final SyncUnit unit = SyncUnit(
            id: id,
            platform: draft.platform,
            folderId: draft.folderId,
            folderName: draft.folderName,
            name: draft.name,
          );
          await txn.delete(
            'dismissed_sync_folders',
            where: 'platform = ? AND folder_id = ?',
            whereArgs: <Object?>[draft.platform.name, draft.folderId],
          );
          await txn.insert('sync_units', <String, Object?>{
            'id': id,
            'platform': draft.platform.name,
            'folder_id': draft.folderId,
            'folder_name': draft.folderName,
            'name': draft.name,
            'item_count': 0,
            'status': SyncUnitStatus.normal.name,
            'created_at': DateTime.now().toIso8601String(),
          });
          created.add(unit);
        }
      });
    } on DatabaseException {
      // 数据库唯一索引兜底（并发下 query 检查可能漏，靠 UNIQUE 兜住）。
      return SaveUnitsResult.conflicts(<UniqueConflict>[
        for (final UnitDraft draft in drafts)
          UniqueConflict(folderName: draft.folderName, unitName: ''),
      ]);
    }
    _version++;
    return SaveUnitsResult.saved(created);
  }

  @override
  Future<void> deleteUnit(String unitId) async {
    final List<Map<String, Object?>> rows = await db.query(
      'sync_units',
      columns: <String>['platform', 'folder_id'],
      where: 'id = ?',
      whereArgs: <Object?>[unitId],
      limit: 1,
    );
    if (rows.isNotEmpty) {
      // 用户删掉的收藏夹来源不再自动补回，避免下次刷新又冒出来。
      await db.execute(
        'CREATE TABLE IF NOT EXISTS dismissed_sync_folders ('
        'platform TEXT NOT NULL, '
        'folder_id TEXT NOT NULL, '
        'PRIMARY KEY (platform, folder_id)'
        ')',
      );
      await db.insert(
        'dismissed_sync_folders',
        <String, Object?>{
          'platform': rows.first['platform'],
          'folder_id': rows.first['folder_id'],
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await db
        .delete('sync_units', where: 'id = ?', whereArgs: <Object?>[unitId]);
    _version++;
  }

  @override
  Future<SyncUnit> renameUnit(String unitId, String name) async {
    await db.update(
      'sync_units',
      <String, Object?>{'name': name},
      where: 'id = ?',
      whereArgs: <Object?>[unitId],
    );
    _version++;
    final List<Map<String, Object?>> rows = await db.query(
      'sync_units',
      where: 'id = ?',
      whereArgs: <Object?>[unitId],
      limit: 1,
    );
    return _fromRow(rows.first);
  }

  @override
  Future<SyncUnit> syncUnit(SyncUnit unit) async {
    await db.update(
      'sync_units',
      <String, Object?>{'status': SyncUnitStatus.syncing.name},
      where: 'id = ?',
      whereArgs: <Object?>[unit.id],
    );
    bool failed = false;
    try {
      final String? cookie = await _credentials?.loadCookie(unit.platform.name);
      if (cookie == null || cookie.isEmpty) {
        failed = true;
      } else {
        final PlatformAdapter? adapter = _provider(unit.platform, cookie);
        if (adapter == null) {
          failed = true;
        } else {
          final SyncPipeline pipeline =
              SyncPipeline(store: SqliteSyncItemStore(db));
          final SyncBatch batch = await pipeline.run(
            sources: <SyncSource>[
              SyncSource(
                adapter: adapter,
                folder: RemoteFolder(
                  id: unit.folderId,
                  name: unit.folderName,
                ),
              ),
            ],
            accountId: unit.platform.name,
          );
          failed = batch.status != BatchStatus.succeeded;
        }
      }
    } catch (_) {
      failed = true;
    }
    final int count = await _countFolderItems(
      unit.platform.name,
      unit.folderId,
    );
    await db.update(
      'sync_units',
      <String, Object?>{
        'status': failed
            ? SyncUnitStatus.failed.name
            : SyncUnitStatus.normal.name,
        'item_count': count,
      },
      where: 'id = ?',
      whereArgs: <Object?>[unit.id],
    );
    final List<Map<String, Object?>> rows = await db.query(
      'sync_units',
      where: 'id = ?',
      whereArgs: <Object?>[unit.id],
      limit: 1,
    );
    return rows.isEmpty ? unit.copyWith(status: SyncUnitStatus.failed) : _fromRow(rows.first);
  }
}

// ── 书库装配 ───────────────────────────────────────────────────────

class Library {
  Library._(this.db, this.path, {CredentialStore? credentials})
      : items = SqliteItemRepository(db),
        trash = SqliteTrashRepository(db),
        syncUnits = SqliteSyncUnitRepository(db, credentials: credentials),
        syncStore = SqliteSyncItemStore(db),
        linkAdd = SqliteLinkAddRepository(db),
        contentCache = SqliteContentCache(db),
        settings = SqliteKeyValueStore(db);

  final Database db;

  /// 库文件路径（导入前拿来做文件级备份）。
  final String path;
  final ItemRepository items;
  final SqliteTrashRepository trash;
  final SqliteSyncUnitRepository syncUnits;

  /// 同步写入存储（#179 写入管线）。
  final SqliteSyncItemStore syncStore;

  /// 手动添加链接的存储（#199）。
  final SqliteLinkAddRepository linkAdd;

  /// 平台正文离线缓存（v8）。
  final SqliteContentCache contentCache;

  final KeyValueStore settings;

  /// 打开书库。
  ///
  /// [credentials] 是应用自己的凭证存储：同步单元页要靠它读各平台的 Cookie
  /// 才能列出收藏夹（不注入的话，页面会显示「没有收藏夹」这种假话）。
  static Future<Library> open(String path,
      {CredentialStore? credentials}) async {
    final Database db = await openLibraryWithBackup(path);
    return Library._(db, path, credentials: credentials);
  }

  static Future<Library> openDefault({CredentialStore? credentials}) async {
    final Directory dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    final String path = p.join(dir.path, libraryFileName);
    return open(path, credentials: credentials);
  }

  Future<void> close() => db.close();
}
