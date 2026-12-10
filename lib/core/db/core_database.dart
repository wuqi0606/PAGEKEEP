/// 数据库句柄：负责打开、建表、迁移，并把 [Database] 暴露给仓储实现。
library;

import 'dart:io';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'database_factory.dart';
import 'schema.dart';

/// 核心数据库封装。
///
/// 用法：
/// ```dart
/// final coreDb = await CoreDatabase.openInMemory();
/// final items = SqliteItemRepository(coreDb);
/// ```
class CoreDatabase {
  CoreDatabase._(this._db, this.ftsAvailable);

  final Database _db;

  /// FTS5 是否可用（v0.1 不依赖；可用时 items_fts 已建好）。
  final bool ftsAvailable;

  /// 底层数据库句柄，仓储实现使用。
  Database get db => _db;

  /// 打开内存库（测试与冒烟用）。
  static Future<CoreDatabase> openInMemory({DatabaseFactory? factory}) {
    return open(path: inMemoryDatabasePath, factory: factory);
  }

  /// 打开指定路径的数据库；[factory] 默认按平台取（Android 用 sqflite
  /// 插件、桌面用 FFI，见 [defaultDatabaseFactory]），便于测试注入。
  ///
  /// 文件库会先建父目录（生产数据目录 `%APPDATA%\bookmark_hub` 首次启动
  /// 不存在）；`PRAGMA busy_timeout` 见 onConfigure。
  static Future<CoreDatabase> open({
    required String path,
    DatabaseFactory? factory,
  }) async {
    final DatabaseFactory effectiveFactory =
        factory ?? defaultDatabaseFactory();
    // 文件库：先建父目录，避免首次启动因目录不存在直接报错。
    if (path != inMemoryDatabasePath) {
      final Directory parent = File(path).parent;
      if (!await parent.exists()) {
        await parent.create(recursive: true);
      }
    }
    var ftsAvailable = false;
    final Database db = await effectiveFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: kSchemaVersion,
        onConfigure: (Database db) async {
          await db.execute('PRAGMA foreign_keys = ON');
          // 用户双击两次会起两个进程写同一个库：等锁 5 秒再报错，而不是
          // 立刻抛 "database is locked"（两个实例之一总会被排到后面）。
          await db.execute('PRAGMA busy_timeout = 5000');
        },
        onCreate: (Database db, int version) async {
          for (final String statement in kCreateStatements) {
            await db.execute(statement);
          }
          for (final String statement in kCollectionsCreateStatements) {
            await db.execute(statement);
          }
          ftsAvailable = await _tryCreateFts5(db);
        },
        onUpgrade: (Database db, int oldVersion, int newVersion) async {
          await migrate(db, oldVersion, newVersion);
        },
      ),
    );
    return CoreDatabase._(db, ftsAvailable);
  }

  static Future<bool> _tryCreateFts5(Database db) async {
    try {
      for (final String statement in kFts5Statements) {
        await db.execute(statement);
      }
      return true;
    } on Object {
      return false;
    }
  }

  /// 关闭连接。
  Future<void> close() => _db.close();

  /// 迁移入口：按版本号增量建表 / 改表，旧库打开时由 [open] 的 onUpgrade 调用。
  ///
  /// v1 → v2：新增 collections 与 item_collections 两张表（不影响既有 items /
  /// tags 等数据）。迁移不重建表、不删数据，已有条目、标签与写任务原样保留。
  /// FTS5 属于可选路径：旧库在 v1 时已建过就继续可用，没建过则保持不可用。
  static Future<void> migrate(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      for (final String statement in kCollectionsCreateStatements) {
        await db.execute(statement);
      }
    }
  }
}
