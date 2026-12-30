import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:bookmarkhub_android/data/backup/data_privacy_controller.dart';
import 'package:bookmarkhub_android/data/content/sqlite_content_cache.dart';
import 'package:bookmarkhub_android/data/db/database.dart';
import 'package:bookmarkhub_android/data/db/item_repository.dart';
import 'package:bookmarkhub_android/data/db/key_value_store.dart';
import 'package:bookmarkhub_android/data/db/link_add_repository.dart';
import 'package:bookmarkhub_android/data/db/search_store.dart' as search_store;
import 'package:bookmarkhub_android/data/db/sync_item_store.dart';
import 'package:bookmarkhub_android/data/db/sync_unit_store.dart';
import 'package:bookmarkhub_android/data/db/tag_repository.dart';
import 'package:bookmarkhub_android/data/db/trash_repository.dart';
import 'package:bookmarkhub_android/domain/backup/data_privacy_controller.dart';
import 'package:bookmarkhub_android/domain/search/search.dart';
import 'package:bookmarkhub_android/domain/tags/tag.dart';

// ── 书库装配 ───────────────────────────────────────────────────────

/// 书库门面：对外只暴露仓储与用例，不泄漏 [AppDatabase]。
class Library {
  Library._(this._db, this.path)
      : items = SqliteItemRepository(_db),
        trash = SqliteTrashRepository(_db),
        syncUnitStore = SqliteSyncUnitStore(_db),
        syncStore = SqliteSyncItemStore(_db),
        linkAdd = SqliteLinkAddRepository(_db),
        contentCache = SqliteContentCache(_db),
        settings = SqliteKeyValueStore(_db),
        tagRepository = SqliteTagRepository(_db),
        dataPrivacy = SqliteDataPrivacyController(
          db: _db,
          backupDirectory: Directory(p.join(p.dirname(path), 'backups')),
          dbPath: path,
        );

  final AppDatabase _db;

  /// 库文件路径（导入前拿来做文件级备份）。
  final String path;
  final ItemRepository items;
  final SqliteTrashRepository trash;

  /// 同步单元纯持久化仓储；同步编排由 SyncUnitService 负责。
  final SqliteSyncUnitStore syncUnitStore;

  /// 同步写入存储（#179 写入管线）。
  final SqliteSyncItemStore syncStore;

  /// 手动添加链接的存储（#199）。
  final SqliteLinkAddRepository linkAdd;

  /// 平台正文离线缓存（v8）。
  final SqliteContentCache contentCache;

  final KeyValueStore settings;

  /// 标签仓储（v9：颜色落库，关联走 items.tags）。
  final TagRepository tagRepository;

  /// 数据与隐私控制器（真实库实现）。
  final DataPrivacyController dataPrivacy;

  /// 按关键词查库（#221）。
  Future<SearchOutcome> searchItems(String keyword) =>
      search_store.searchItems(_db, keyword);

  /// 打开书库。
  static Future<Library> open(String path) async {
    final AppDatabase db = await openLibraryWithBackup(path);
    return Library._(db, path);
  }

  static Future<Library> openDefault() async {
    final Directory dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    final String path = p.join(dir.path, libraryFileName);
    return open(path);
  }

  Future<void> close() => _db.close();
}
