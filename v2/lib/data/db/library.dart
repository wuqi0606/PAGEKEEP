import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:bookmarkhub_android/domain/auth/credential_store.dart';
import 'package:bookmarkhub_android/data/content/sqlite_content_cache.dart';
import 'package:bookmarkhub_android/data/db/database.dart';
import 'package:bookmarkhub_android/data/db/item_repository.dart';
import 'package:bookmarkhub_android/data/db/key_value_store.dart';
import 'package:bookmarkhub_android/data/db/link_add_repository.dart';
import 'package:bookmarkhub_android/data/db/sync_item_store.dart';
import 'package:bookmarkhub_android/data/db/sync_unit_repository.dart';
import 'package:bookmarkhub_android/data/db/trash_repository.dart';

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

  final AppDatabase db;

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
    final AppDatabase db = await openLibraryWithBackup(path);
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
