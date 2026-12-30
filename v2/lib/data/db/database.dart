import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift_sqflite/drift_sqflite.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:bookmarkhub_android/data/db/tables.dart';
import 'package:bookmarkhub_android/domain/tags/tag.dart';

export 'package:bookmarkhub_android/data/db/tables.dart';

part 'database.g.dart';

/// 书库数据库 schema 版本。v1：条目 + 同步单元；v2：新增回收站 + 标签；
/// v3：items 补 `extra`（与 docs/item.schema.json 的第 25 个字段对齐）；
/// v4：新增 settings 键值表（通知开关等应用设置落库）；
/// v5：新增 platform_value_snapshot 表（#179 B 方案：判断用户是否改过平台字段）；
/// v6：新增 import_batches 表（#179 §3 的批次记录）；
/// v7：新增 collections 与 collection_items 表（#169 备份格式里的集合与集合关联）；
/// v8：新增 item_content 表（知乎正文按需抓取后的离线缓存）；
/// v9：tags 表新增 color 列（标签预设色落库）。
const int librarySchemaVersion = 9;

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

/// Drift 数据库：schema、迁移与类型化查询入口。
@DriftDatabase(
  tables: <Type>[
    Items,
    SyncUnits,
    TrashItems,
    Tags,
    Settings,
    PlatformValueSnapshots,
    ImportBatches,
    Collections,
    CollectionItems,
    ItemContents,
    DismissedSyncFolders,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e, {this.onUpgradeHook});

  /// 测试注入的迁移失败钩子；在生产路径为空。
  final Future<void> Function(AppDatabase db, int oldVersion)? onUpgradeHook;

  @override
  int get schemaVersion => librarySchemaVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) => m.createAll(),
        onUpgrade: (Migrator m, int oldVersion, int newVersion) async {
          if (oldVersion > newVersion) {
            throw LibraryMigrationException(
              failDbVersionNewer
                  .replaceAll('{oldVersion}', '$oldVersion')
                  .replaceAll('{newVersion}', '$newVersion'),
            );
          }
          // 迁移前先备份由 openLibraryWithBackup 负责；这里只做版本升级。
          if (oldVersion < 2) {
            await m.createTable(trashItems);
            await m.createTable(tags);
          }
          if (oldVersion < 3) {
            final List<QueryRow> info =
                await customSelect('PRAGMA table_info(items)').get();
            final Set<String> columns = info
                .map((QueryRow row) => row.read<String>('name'))
                .toSet();
            if (!columns.contains('extra')) {
              await customStatement('ALTER TABLE items ADD COLUMN extra TEXT');
            }
          }
          if (oldVersion < 4) {
            await m.createTable(settings);
          }
          if (oldVersion < 5) {
            await m.createTable(platformValueSnapshots);
          }
          if (oldVersion < 6) {
            await m.createTable(importBatches);
          }
          if (oldVersion < 7) {
            await m.createTable(collections);
            await m.createTable(collectionItems);
          }
          if (oldVersion < 8) {
            await m.createTable(itemContents);
          }
          if (oldVersion < 9) {
            final List<QueryRow> info =
                await customSelect('PRAGMA table_info(tags)').get();
            final Set<String> columns = info
                .map((QueryRow row) => row.read<String>('name'))
                .toSet();
            if (!columns.contains('color')) {
              await customStatement(
                'ALTER TABLE tags ADD COLUMN color INTEGER NOT NULL '
                'DEFAULT $defaultTagColorValue',
              );
            }
          }
          if (onUpgradeHook != null) {
            await onUpgradeHook!(this, oldVersion);
          }
        },
        beforeOpen: (OpeningDetails details) async {
          await customStatement('PRAGMA foreign_keys = ON');
          // 运行期表，不随 schema 版本递增；旧库首次打开时补建。
          await customStatement(
            'CREATE TABLE IF NOT EXISTS dismissed_sync_folders ('
            'platform TEXT NOT NULL, '
            'folder_id TEXT NOT NULL, '
            'PRIMARY KEY (platform, folder_id)'
            ')',
          );
        },
      );
}

Future<AppDatabase> openLibraryDatabase(
  String path, {
  DatabaseFactory? factory,
  Future<void> Function(AppDatabase db, int oldVersion)? onUpgradeHook,
}) async {
  final DatabaseFactory dbFactory = factory ?? libraryDatabaseFactory();
  // drift_sqflite 通过 sqflite 的全局 factory 打开数据库。
  if (!identical(sqflite.databaseFactoryOrNull, dbFactory)) {
    sqflite.databaseFactory = dbFactory;
  }
  final AppDatabase db = AppDatabase(
    SqfliteQueryExecutor(path: path),
    onUpgradeHook: onUpgradeHook,
  );
  try {
    // drift 打开是惰性的；这里主动触发，确保建库/迁移失败在返回前暴露。
    await db.customSelect('SELECT 1').get();
    return db;
  } catch (_) {
    try {
      await db.close();
    } catch (_) {}
    rethrow;
  }
}

/// 打开（必要时先备份再升级）书库；升级失败回退旧库并抛 [LibraryMigrationException]。
Future<AppDatabase> openLibraryWithBackup(
  String path, {
  DatabaseFactory? factory,
  Future<void> Function(AppDatabase db, int oldVersion)? onUpgradeHook,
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
    final AppDatabase db = await openLibraryDatabase(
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
