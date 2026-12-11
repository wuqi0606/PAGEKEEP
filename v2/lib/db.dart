import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'api.dart';
import 'models.dart';
import 'sync_units.dart';
import 'trash.dart';

/// 书库数据库 schema 版本。v1：条目 + 同步单元；v2：新增回收站 + 标签；
/// v3：items 补 `extra`（与 docs/item.schema.json 的第 25 个字段对齐）；
/// v4：新增 settings 键值表（通知开关等应用设置落库）。
const int librarySchemaVersion = 4;
const String libraryFileName = 'bookmarkhub.db';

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
        if (onUpgradeHook != null) {
          await onUpgradeHook(db, oldVersion);
        }
      },
      onDowngrade: (Database db, int oldVersion, int newVersion) async {
        throw LibraryMigrationException(
          '数据库版本比应用新（库 v$oldVersion / 应用 v$newVersion），已拒绝降级以免丢数据。',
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
      '数据库升级失败，已回退到旧库（备份：$backupPath）。',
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
}

const Map<String, String> _platformKeys = <String, String>{
  'B站': 'bilibili',
  '知乎': 'zhihu',
  '小红书': 'xiaohongshu',
  '小黑盒': 'xiaoheihe',
  '贴吧': 'tieba',
  '浏览器': 'browser',
};

const Map<String, String> _platformLabels = <String, String>{
  'bilibili': 'B站',
  'zhihu': '知乎',
  'xiaohongshu': '小红书',
  'xiaoheihe': '小黑盒',
  'tieba': '贴吧',
  'browser': '浏览器',
};

class SqliteItemRepository implements ItemRepository {
  SqliteItemRepository(this.db);

  final Database db;

  @override
  Future<List<FavEntry>> loadAll() async {
    final List<Map<String, Object?>> rows = await db.query('items');
    return rows
        .map((Map<String, Object?> row) => FavEntry(
              id: (row['nativeId'] as String?) ?? (row['id'] as String),
              title: (row['title'] as String?) ?? '',
              platform: _platformLabels[row['platform']] ?? '未知平台',
              summary: (row['summary'] as String?) ?? '',
              authorName: (row['authorName'] as String?) ?? '',
              sourceFolderName: (row['sourceFolderName'] as String?) ?? '',
              collectedAt: row['collectedAt'] == null
                  ? null
                  : DateTime.tryParse(row['collectedAt'] as String),
              coverUrl: row['coverUrl'] as String?,
              available: (row['status'] as String?) != 'gone',
            ))
        .toList();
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
            'title': entry.title.isEmpty ? '未命名内容' : entry.title,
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
  SqliteSyncUnitRepository(this.db, {ApiClient? client}) : _client = client;

  final Database db;
  final ApiClient? _client;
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
    final List<Map<String, Object?>> rows = await db.query(
      'sync_units',
      orderBy: 'created_at ASC',
    );
    return rows.map(_fromRow).toList();
  }

  @override
  Future<FolderLoadResult> loadFolders(SyncPlatform platform) async {
    if (platform == SyncPlatform.tieba) {
      return const FolderLoadResult.failed(FolderLoadFailure.noFolders);
    }
    if (platform.singleAllOnly) {
      return FolderLoadResult.folders(<PlatformFolder>[
        PlatformFolder(id: '', name: '${platform.label} 全部收藏'),
      ]);
    }
    if (platform != SyncPlatform.bilibili || _client == null) {
      return const FolderLoadResult.failed(FolderLoadFailure.noFolders);
    }
    try {
      final List<Folder> folders =
          await _client.folders().timeout(const Duration(seconds: 15));
      return FolderLoadResult.folders(folders
          .map((Folder folder) => PlatformFolder(
                id: '${folder.id}',
                name: folder.title,
                count: folder.mediaCount,
              ))
          .toList());
    } catch (_) {
      return const FolderLoadResult.failed(FolderLoadFailure.network);
    }
  }

  @override
  Future<SaveUnitsResult> saveUnits(
    List<UnitDraft> drafts, {
    required int expectedVersion,
  }) async {
    if (expectedVersion != _version) {
      return const SaveUnitsResult.lockChanged();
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
      <String, Object?>{'status': SyncUnitStatus.normal.name},
      where: 'id = ?',
      whereArgs: <Object?>[unit.id],
    );
    final List<Map<String, Object?>> rows = await db.query(
      'sync_units',
      where: 'id = ?',
      whereArgs: <Object?>[unit.id],
      limit: 1,
    );
    return rows.isEmpty ? unit : _fromRow(rows.first);
  }
}

// ── 书库装配 ───────────────────────────────────────────────────────

class Library {
  Library._(this.db)
      : items = SqliteItemRepository(db),
        trash = SqliteTrashRepository(db),
        syncUnits = SqliteSyncUnitRepository(db),
        settings = SqliteKeyValueStore(db);

  final Database db;
  final ItemRepository items;
  final SqliteTrashRepository trash;
  final SqliteSyncUnitRepository syncUnits;
  final KeyValueStore settings;

  static Future<Library> open(String path) async {
    final Database db = await openLibraryWithBackup(path);
    return Library._(db);
  }

  static Future<Library> openDefault() async {
    final Directory dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    final String path = p.join(dir.path, libraryFileName);
    return open(path);
  }

  Future<void> close() => db.close();
}
