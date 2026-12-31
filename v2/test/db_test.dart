import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'drift_test_compat.dart';

import 'package:bookmarkhub_android/data/platform/adapters.dart';
import 'package:bookmarkhub_android/data/db/database.dart';
import 'package:bookmarkhub_android/data/db/item_repository.dart';
import 'package:bookmarkhub_android/data/db/sync_item_store.dart';
import 'package:bookmarkhub_android/data/db/trash_repository.dart';
import 'package:bookmarkhub_android/data/db/sync_unit_store.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit_service.dart';
import 'package:bookmarkhub_android/domain/auth/credential_store.dart';
import 'package:bookmarkhub_android/domain/trash/trash_models.dart';

class _MemoryCredentials implements CredentialStore {
  @override
  Future<String?> loadCookie(String platform) async => 'cookie';
}

class _XiaoheiheFakeAdapter extends PlatformAdapter {
  @override
  String get platform => 'xiaoheihe';

  @override
  String get label => '小黑盒';

  @override
  List<String> get requiredCookieKeys => const <String>['cookie'];

  @override
  Future<LoginStatus> checkLogin() async => LoginStatus.valid;

  @override
  Future<List<RemoteFolder>> listFolders() async => const <RemoteFolder>[
    RemoteFolder(id: 'all', name: '全部收藏'),
  ];

  @override
  Future<FetchPage> fetchPage(RemoteFolder folder, int page) async {
    if (page > 1) return const FetchPage(items: <PlatformItem>[]);
    return const FetchPage(
      items: <PlatformItem>[
        PlatformItem(
          platform: 'xiaoheihe',
          nativeId: 'h1',
          sourceType: 'favorite',
          title: '小黑盒同步条目',
          url: 'https://api.xiaoheihe.cn/v3/bbs/app/api/web/share?link_id=h1',
          jumpUrl: 'heybox://link/h1',
          sourceFolderId: 'all',
          sourceFolderName: '全部收藏',
        ),
      ],
    );
  }
}

/// 从仓库里找 docs/item.schema.json，读出 schema 的 25 个字段名。
Future<Set<String>> _schemaItemFields() async {
  Directory dir = Directory.current;
  for (int i = 0; i < 8; i++) {
    final File candidate = File(p.join(dir.path, 'docs', 'item.schema.json'));
    if (await candidate.exists()) {
      final Map<String, dynamic> json =
          jsonDecode(await candidate.readAsString()) as Map<String, dynamic>;
      final Map<String, dynamic> properties =
          json['properties'] as Map<String, dynamic>;
      return properties.keys.toSet();
    }
    dir = dir.parent;
  }
  fail('未找到 docs/item.schema.json');
}

const String _legacyItemsSql = '''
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
  importBatchId TEXT NOT NULL
)
''';

const String _legacySyncUnitsSql = '''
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
''';

Future<String> _tempPath() async {
  sqfliteFfiInit();
  final Directory dir = await Directory.systemTemp.createTemp('bh_db_test');
  return p.join(dir.path, 'library.db');
}

Future<AppDatabase> _open(String path) =>
    openLibraryWithBackup(path, factory: databaseFactoryFfi);

/// 造一个 v1 旧库（只有条目与同步单元两张表）。
Future<void> _createLegacyV1(String path) async {
  final Database db = await databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: 1,
      onCreate: (Database db, int version) async {
        await db.execute(_legacyItemsSql);
        await db.execute(_legacySyncUnitsSql);
      },
    ),
  );
  await db.insert('items', <String, Object?>{
    'id': 'bilibili:BV1:favorite',
    'contentKey': 'bilibili:BV1',
    'sourceType': 'favorite',
    'platform': 'bilibili',
    'nativeId': 'BV1',
    'title': '旧库条目',
    'url': 'https://www.bilibili.com/video/BV1',
    'jumpUrl': 'https://www.bilibili.com/video/BV1',
    'timeConfidence': 'exact',
    'importedAt': '2026-12-01T00:00:00.000',
    'lastSeenAt': '2026-12-01T00:00:00.000',
    'importBatchId': 'legacy',
  });
  await db.close();
}

FavEntry _entry(String id, String title) => FavEntry(
  id: id,
  title: title,
  platform: 'B站',
  authorName: '作者',
  sourceFolderName: '学习夹',
  collectedAt: DateTime(2026, 12, 1, 9, 30),
  coverUrl: null,
);

void main() {
  test('建库后有条目/同步单元/回收站/标签四张表，条目字段与 schema 对齐', () async {
    final String path = await _tempPath();
    final AppDatabase db = await _open(path);
    final List<Map<String, Object?>> tables = await db.query(
      'sqlite_master',
      where: 'type = ?',
      whereArgs: <Object?>['table'],
    );
    final Set<String> names = tables
        .map((Map<String, Object?> row) => row['name'] as String)
        .toSet();
    expect(
      names.containsAll(<String>['items', 'sync_units', 'trash_items', 'tags']),
      isTrue,
    );

    final List<Map<String, Object?>> info = await db.rawQuery(
      'PRAGMA table_info(items)',
    );
    final Set<String> columns = info
        .map((Map<String, Object?> row) => row['name'] as String)
        .toSet();
    // 与 schema 的字段名「完全一致」，不只是包含：少一个 extra 也会被拦下。
    final Set<String> schemaFields = await _schemaItemFields();
    expect(schemaFields, hasLength(25));
    expect(columns, schemaFields);
    expect(itemTableColumns.toSet(), schemaFields);
    await db.close();
  });

  test('写入条目后关库，重新打开数据仍在（模拟重启）', () async {
    final String path = await _tempPath();
    AppDatabase db = await _open(path);
    final SqliteItemRepository repo = SqliteItemRepository(db);
    await repo.saveAll(<FavEntry>[_entry('BV1', '重启后还在')]);
    await db.close();

    db = await _open(path);
    final List<FavEntry> entries = await SqliteItemRepository(db).loadAll();
    expect(entries, hasLength(1));
    expect(entries.single.id, 'BV1');
    expect(entries.single.title, '重启后还在');
    expect(entries.single.platform, 'B站');
    await db.close();
  });

  test('回收站删除时间与 30 天字段落库，重启后倒计时仍正确', () async {
    final String path = await _tempPath();
    final DateTime now = DateTime(2026, 12, 11, 10);
    final DateTime deletedAt = now.subtract(const Duration(days: 29));
    AppDatabase db = await _open(path);
    await SqliteTrashRepository(db, clock: () => now).add(
      TrashItem(
        id: 't1',
        title: '最后一天',
        platform: 'B站',
        deletedAt: deletedAt,
        expiresAt: deletedAt.add(const Duration(days: 30)),
      ),
    );
    await db.close();

    db = await _open(path);
    final SqliteTrashRepository repo = SqliteTrashRepository(
      db,
      clock: () => now,
    );
    final List<TrashItem> items = await repo.loadItems();
    expect(items, hasLength(1));
    expect(items.single.deletedAt, deletedAt);
    expect(items.single.expiresAt.difference(deletedAt).inDays, 30);
    // 未到期：清理不删。
    expect(await repo.cleanupExpired(), 0);
    expect(await repo.loadItems(), hasLength(1));
    await db.close();

    // 过期后（同一库、时钟前进）再清理，条目被彻底清除。
    db = await _open(path);
    final SqliteTrashRepository later = SqliteTrashRepository(
      db,
      clock: () => now.add(const Duration(days: 2)),
    );
    expect(await later.cleanupExpired(), 1);
    expect(await later.loadItems(), isEmpty);
    await db.close();
  });

  test('同步单元唯一约束在落库后仍生效（同库重开 + 数据库唯一索引）', () async {
    final String path = await _tempPath();
    AppDatabase db = await _open(path);
    SqliteSyncUnitStore repo = SqliteSyncUnitStore(db);
    final SaveUnitsResult first = await repo.saveUnits(<UnitDraft>[
      const UnitDraft(
        platform: SyncPlatform.bilibili,
        folderId: '101',
        folderName: '学习夹',
        name: '学习单元',
      ),
    ], expectedVersion: repo.version);
    expect(first.units, hasLength(1));
    await db.close();

    db = await _open(path);
    repo = SqliteSyncUnitStore(db);
    expect(await repo.loadUnits(), hasLength(1));
    final SaveUnitsResult again = await repo.saveUnits(<UnitDraft>[
      const UnitDraft(
        platform: SyncPlatform.bilibili,
        folderId: '101',
        folderName: '学习夹',
        name: '另一个名字',
      ),
    ], expectedVersion: repo.version);
    expect(again.conflicts, hasLength(1));
    expect(again.units, isEmpty);

    // 数据库层唯一索引兜底：直接插入重复行应当失败。
    await expectLater(
      db.insert('sync_units', <String, Object?>{
        'id': 'dup',
        'platform': 'bilibili',
        'folder_id': '101',
        'folder_name': '学习夹',
        'name': '直接插入',
        'item_count': 0,
        'status': 'normal',
        'created_at': '2026-12-01T00:00:00.000',
      }),
      throwsA(isA<DatabaseException>()),
    );
    await db.close();
  });

  test('旧版本库能打开并升级，数据保留，新增回收站/标签表', () async {
    final String path = await _tempPath();
    await _createLegacyV1(path);

    final AppDatabase db = await _open(path);
    final List<Map<String, Object?>> version = await db.rawQuery(
      'PRAGMA user_version',
    );
    expect(version.single['user_version'], librarySchemaVersion);
    final List<Map<String, Object?>> tables = await db.query(
      'sqlite_master',
      where: 'type = ?',
      whereArgs: <Object?>['table'],
    );
    final Set<String> names = tables
        .map((Map<String, Object?> row) => row['name'] as String)
        .toSet();
    expect(names.containsAll(<String>['trash_items', 'tags']), isTrue);
    // v1 → v3 迁移要给旧 items 表补上 extra 列。
    final List<Map<String, Object?>> itemInfo = await db.rawQuery(
      'PRAGMA table_info(items)',
    );
    expect(
      itemInfo.map((Map<String, Object?> row) => row['name']).toSet(),
      contains('extra'),
    );

    final List<Map<String, Object?>> rows = await db.query(
      'items',
      where: 'nativeId = ?',
      whereArgs: <Object?>['BV1'],
    );
    expect(rows, hasLength(1));
    expect(rows.single['title'], '旧库条目');
    await db.close();
  });

  test('迁移失败时回退旧库，旧数据仍能读到', () async {
    final String path = await _tempPath();
    await _createLegacyV1(path);

    await expectLater(
      openLibraryWithBackup(
        path,
        factory: databaseFactoryFfi,
        onUpgradeHook: (AppDatabase db, int oldVersion) async {
          throw StateError('模拟迁移失败');
        },
      ),
      throwsA(isA<LibraryMigrationException>()),
    );

    // 回退后旧库版本仍是 1，旧数据仍可读。
    final Database db = await databaseFactoryFfi.openDatabase(path);
    final List<Map<String, Object?>> version = await db.rawQuery(
      'PRAGMA user_version',
    );
    expect(version.single['user_version'], 1);
    final List<Map<String, Object?>> rows = await db.query('items');
    expect(rows, hasLength(1));
    expect(rows.single['title'], '旧库条目');
    await db.close();
  });

  test('已同步条目会自动补登记成同步单元，并回写真实条目数', () async {
    final String path = await _tempPath();
    final AppDatabase db = await _open(path);
    await db.insert('items', <String, Object?>{
      'id': 'xiaoheihe:h1:link',
      'contentKey': 'xiaoheihe:h1',
      'sourceType': 'link',
      'platform': 'xiaoheihe',
      'nativeId': 'h1',
      'title': '小黑盒条目',
      'url': 'https://api.xiaoheihe.cn/v3/bbs/app/api/web/share?link_id=h1',
      'jumpUrl': 'heybox://link/h1',
      'timeConfidence': 'unknown',
      'sourceFolderId': 'all',
      'sourceFolderName': '全部收藏',
      'importedAt': '2026-12-30T00:00:00.000Z',
      'lastSeenAt': '2026-12-30T00:00:00.000Z',
      'importBatchId': 'b1',
      'extra': '{}',
    });

    final SqliteSyncUnitStore repo = SqliteSyncUnitStore(db);
    final SyncUnitService service = SyncUnitService(
      store: repo,
      credentials: _MemoryCredentials(),
      adapterFactories: const <String, AdapterFactory>{},
      pipelineStore: SqliteSyncItemStore(db),
    );
    final List<SyncUnit> units = await service.loadUnits();
    expect(units, hasLength(1));
    expect(units.single.platform, SyncPlatform.xiaoheihe);
    expect(units.single.folderId, 'all');
    expect(units.single.name, '全部收藏');
    expect(units.single.itemCount, 1);

    final List<SyncUnit> again = await service.loadUnits();
    expect(again, hasLength(1), reason: '重复加载不能重复插入自动单元');

    await repo.deleteUnit(again.single.id);
    final List<SyncUnit> afterDelete = await service.loadUnits();
    expect(afterDelete, isEmpty, reason: '用户删除的自动单元不应被下次加载补回');
    await db.close();
  });

  test('syncUnit 通过真实同步管线写入条目并回写条目数', () async {
    final String path = await _tempPath();
    final AppDatabase db = await _open(path);
    final SyncUnitService repo = SyncUnitService(
      store: SqliteSyncUnitStore(db),
      credentials: _MemoryCredentials(),
      adapterFactories: <String, AdapterFactory>{
        'xiaoheihe': (String cookie) => _XiaoheiheFakeAdapter(),
      },
      pipelineStore: SqliteSyncItemStore(db),
    );
    await db.insert('sync_units', <String, Object?>{
      'id': 'u1',
      'platform': 'xiaoheihe',
      'folder_id': 'all',
      'folder_name': '全部收藏',
      'name': '全部收藏',
      'item_count': 0,
      'status': 'normal',
      'created_at': '2026-12-30T00:00:00.000Z',
    });
    const SyncUnit unit = SyncUnit(
      id: 'u1',
      platform: SyncPlatform.xiaoheihe,
      folderId: 'all',
      folderName: '全部收藏',
      name: '全部收藏',
    );

    final SyncUnit updated = await repo.syncUnit(unit);
    expect(updated.status, SyncUnitStatus.normal);
    expect(updated.itemCount, 1);
    final List<Map<String, Object?>> rows = await db.query(
      'items',
      where: 'platform = ?',
      whereArgs: <Object?>['xiaoheihe'],
    );
    expect(rows, hasLength(1));
    expect(rows.single['title'], '小黑盒同步条目');
    await db.close();
  });
}
