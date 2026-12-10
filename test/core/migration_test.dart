/// 迁移测试（#70）：v1 旧库打开后平滑加集合表，原条目/标签数据不丢。
library;

import 'dart:io';

import 'package:bookmark_hub/core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDir;
  late String dbPath;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('bookmark_hub_migration_');
    dbPath = '${tempDir.path}/legacy.db';
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  /// 用 v1 语句直接建一个旧库（不含集合表），并写入一条条目与一个标签。
  Future<void> createLegacyV1Database() async {
    final Database legacy = await databaseFactoryFfi.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (Database db, int version) async {
          for (final String statement in kCreateStatements) {
            await db.execute(statement);
          }
        },
      ),
    );
    await legacy.insert('items', <String, Object?>{
      'id': 'bilibili:BVlegacy:favorite',
      'content_key': 'bilibili:BVlegacy',
      'source_type': 'favorite',
      'platform': 'bilibili',
      'native_id': 'BVlegacy',
      'title': '旧库条目',
      'url': 'https://www.bilibili.com/video/BVlegacy',
      'jump_url': 'bilibili://video/BVlegacy',
      'collected_at': '2026-12-07T04:00:00.000Z',
      'time_confidence': 'exact',
      'status': 'available',
      'favorite_state': 'on',
      'like_state': 'unknown',
      'imported_at': '2026-12-07T04:00:00.000Z',
      'last_seen_at': '2026-12-07T04:00:00.000Z',
      'import_batch_id': 'batch-legacy',
    });
    await legacy.insert('tags', <String, Object?>{
      'id': 'tag_legacy',
      'name': '旧标签',
    });
    await legacy.insert('item_tags', <String, Object?>{
      'item_id': 'bilibili:BVlegacy:favorite',
      'tag_id': 'tag_legacy',
    });
    await legacy.close();
  }

  test('v1 旧库打开：集合表补齐、版本升到 2、原条目与标签保留', () async {
    await createLegacyV1Database();

    final CoreDatabase core = await CoreDatabase.open(path: dbPath);
    addTearDown(core.close);

    // 版本已升级。
    final int version =
        (await core.db.rawQuery('PRAGMA user_version')).first.values.first!
            as int;
    expect(version, kSchemaVersion);

    // 新表建好。
    final Set<String> collectionColumns = (await core.db.rawQuery(
      'PRAGMA table_info(collections)',
    )).map((Map<String, Object?> r) => r['name']! as String).toSet();
    expect(
      collectionColumns,
      containsAll(<String>[
        'id',
        'name',
        'description',
        'cover_item_id',
        'sort_order',
        'created_at',
        'updated_at',
      ]),
    );
    final Set<String> linkColumns = (await core.db.rawQuery(
      'PRAGMA table_info(item_collections)',
    )).map((Map<String, Object?> r) => r['name']! as String).toSet();
    expect(
      linkColumns,
      containsAll(<String>['item_id', 'collection_id', 'position', 'added_at']),
    );

    // 原数据不丢：条目、标签、关系都在。
    final SqliteItemRepository items = SqliteItemRepository(core);
    final Item? legacy = await items.getById('bilibili:BVlegacy:favorite');
    expect(legacy, isNotNull);
    expect(legacy!.title, '旧库条目');
    expect(legacy.tags, <String>['旧标签']);
    final List<TagCount> tagCounts = await SqliteTagRepository(
      core,
      items,
    ).listWithCounts();
    expect(tagCounts.single.name, '旧标签');
    expect(tagCounts.single.count, 1);

    // 升级后的库可以正常用集合仓储。
    final SqliteCollectionRepository collections = SqliteCollectionRepository(
      core,
      items,
    );
    final Collection created = await collections.create(name: '迁移后集合');
    await collections.addItem(created.id, legacy.id);
    expect((await collections.listItems(created.id)).single.id, legacy.id);
  });
}
