import 'package:drift/drift.dart';

import 'package:bookmarkhub_android/domain/tags/tag.dart';

/// 条目表（字段顺序、类型与约束对齐 `docs/item.schema.json` 的 25 个字段）。
@DataClassName('ItemRow')
class Items extends Table {
  @override
  String get tableName => 'items';

  TextColumn get id => text()();
  TextColumn get contentKey => text().named('contentKey')();
  TextColumn get sourceType => text().named('sourceType')();
  TextColumn get platform => text()();
  TextColumn get nativeId => text().named('nativeId')();
  TextColumn get title => text()();
  TextColumn get summary => text().nullable()();
  TextColumn get url => text()();
  TextColumn get jumpUrl => text().named('jumpUrl')();
  TextColumn get coverUrl => text().named('coverUrl').nullable()();
  TextColumn get authorName => text().named('authorName').nullable()();
  TextColumn get authorUrl => text().named('authorUrl').nullable()();
  TextColumn get collectedAt => text().named('collectedAt').nullable()();
  TextColumn get timeConfidence => text().named('timeConfidence')();
  TextColumn get sourceFolderId =>
      text().named('sourceFolderId').nullable()();
  TextColumn get sourceFolderName =>
      text().named('sourceFolderName').nullable()();
  TextColumn get tags => text().withDefault(const Constant('[]'))();
  TextColumn get note => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('available'))();
  TextColumn get favoriteState =>
      text().named('favoriteState').withDefault(const Constant('unknown'))();
  TextColumn get likeState =>
      text().named('likeState').withDefault(const Constant('unknown'))();
  TextColumn get importedAt => text().named('importedAt')();
  TextColumn get lastSeenAt => text().named('lastSeenAt')();
  TextColumn get importBatchId => text().named('importBatchId')();
  TextColumn get extra => text().nullable()();

  @override
  Set<Column> get primaryKey => <Column>{id};
}

@DataClassName('SyncUnitRow')
class SyncUnits extends Table {
  @override
  String get tableName => 'sync_units';

  TextColumn get id => text()();
  TextColumn get platform => text()();
  TextColumn get folderId => text().named('folder_id')();
  TextColumn get folderName => text().named('folder_name')();
  TextColumn get name => text()();
  IntColumn get itemCount =>
      integer().named('item_count').withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('normal'))();
  TextColumn get createdAt => text().named('created_at')();

  @override
  Set<Column> get primaryKey => <Column>{id};

  @override
  List<Set<Column>> get uniqueKeys => <Set<Column>>[
        <Column>{platform, folderId},
      ];
}

@DataClassName('TrashItemRow')
class TrashItems extends Table {
  @override
  String get tableName => 'trash_items';

  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get platform => text()();
  TextColumn get tags => text().withDefault(const Constant('[]'))();
  TextColumn get note => text().nullable()();
  TextColumn get collectionName => text().named('collection_name').nullable()();
  IntColumn get collectionAvailable => integer()
      .named('collection_available')
      .withDefault(const Constant(1))();
  TextColumn get deletedAt => text().named('deleted_at')();
  TextColumn get expiresAt => text().named('expires_at')();

  @override
  Set<Column> get primaryKey => <Column>{id};
}

@DataClassName('TagRow')
class Tags extends Table {
  @override
  String get tableName => 'tags';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
  IntColumn get color =>
      integer().withDefault(const Constant(defaultTagColorValue))();
}

@DataClassName('SettingRow')
class Settings extends Table {
  @override
  String get tableName => 'settings';

  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => <Column>{key};
}

@DataClassName('PlatformValueSnapshotRow')
class PlatformValueSnapshots extends Table {
  @override
  String get tableName => 'platform_value_snapshot';

  TextColumn get itemId => text().named('item_id')();
  TextColumn get field => text()();
  TextColumn get value => text().nullable()();
  TextColumn get updatedAt => text().named('updated_at')();

  @override
  Set<Column> get primaryKey => <Column>{itemId, field};
}

@DataClassName('ImportBatchRow')
class ImportBatches extends Table {
  @override
  String get tableName => 'import_batches';

  TextColumn get id => text()();
  TextColumn get kind => text()();
  TextColumn get accountId => text().named('account_id')();
  TextColumn get startedAt => text().named('started_at')();
  TextColumn get finishedAt => text().named('finished_at')();
  TextColumn get status => text()();
  IntColumn get fetched => integer().withDefault(const Constant(0))();
  IntColumn get added => integer().withDefault(const Constant(0))();
  IntColumn get updated => integer().withDefault(const Constant(0))();
  IntColumn get skipped => integer().withDefault(const Constant(0))();
  IntColumn get failed => integer().withDefault(const Constant(0))();
  IntColumn get truncated => integer().withDefault(const Constant(0))();
  TextColumn get errorCode => text().named('error_code').nullable()();
  TextColumn get errorMessage => text().named('error_message').nullable()();
  IntColumn get skippedIncomplete =>
      integer().named('skipped_incomplete').withDefault(const Constant(0))();
  IntColumn get skippedDuplicate =>
      integer().named('skipped_duplicate').withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => <Column>{id};
}

@DataClassName('CollectionRow')
class Collections extends Table {
  @override
  String get tableName => 'collections';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  IntColumn get sortOrder =>
      integer().named('sort_order').withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => <Column>{id};
}

@DataClassName('CollectionItemRow')
class CollectionItems extends Table {
  @override
  String get tableName => 'collection_items';

  TextColumn get collectionId => text().named('collection_id')();
  TextColumn get itemId => text().named('item_id')();

  @override
  Set<Column> get primaryKey => <Column>{collectionId, itemId};
}

@DataClassName('ItemContentRow')
class ItemContents extends Table {
  @override
  String get tableName => 'item_content';

  TextColumn get itemId => text().named('item_id')();
  TextColumn get platform => text()();
  TextColumn get contentType => text().named('content_type')();
  TextColumn get title => text().nullable()();
  TextColumn get payloadJson => text().named('payload_json')();
  TextColumn get fetchedAt => text().named('fetched_at')();
  TextColumn get contentStatus => text().named('content_status')();

  @override
  Set<Column> get primaryKey => <Column>{itemId};
}

/// 用户已删除的自动同步单元来源；运行期表，schema 版本不变，打开时兜底建表。
@DataClassName('DismissedSyncFolderRow')
class DismissedSyncFolders extends Table {
  @override
  String get tableName => 'dismissed_sync_folders';

  TextColumn get platform => text()();
  TextColumn get folderId => text().named('folder_id')();

  @override
  Set<Column> get primaryKey => <Column>{platform, folderId};
}
