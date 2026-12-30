import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'drift_test_compat.dart';

import 'package:bookmarkhub_android/data/db/database.dart';
import 'package:bookmarkhub_android/data/db/tag_repository.dart';
import 'package:bookmarkhub_android/domain/tags/tag.dart';

Future<String> _tempPath() async {
  sqfliteFfiInit();
  final Directory dir = await Directory.systemTemp.createTemp('bh_tag_test');
  return p.join(dir.path, 'library.db');
}

Future<AppDatabase> _open(String path) =>
    openLibraryWithBackup(path, factory: databaseFactoryFfi);

Future<void> _insertItem(AppDatabase db, String id, List<String> tags) async {
  await db.insert('items', <String, Object?>{
    'id': id,
    'contentKey': 'key-$id',
    'sourceType': 'favorite',
    'platform': 'bilibili',
    'nativeId': id,
    'title': '条目 $id',
    'url': 'https://example.com/$id',
    'jumpUrl': 'https://example.com/$id',
    'timeConfidence': 'exact',
    'tags': jsonEncode(tags),
    'importedAt': '2026-12-01T00:00:00.000',
    'lastSeenAt': '2026-12-01T00:00:00.000',
    'importBatchId': 'test',
  });
}

Future<List<String>> _itemTags(AppDatabase db, String id) async {
  final List<Map<String, Object?>> rows = await db.query(
    'items',
    where: 'id = ?',
    whereArgs: <Object?>[id],
  );
  return (jsonDecode(rows.single['tags'] as String) as List<dynamic>)
      .map((dynamic e) => '$e')
      .toList();
}

void main() {
  test('标签落库：颜色与名称跨重启保留，重名（大小写不敏感）被拒', () async {
    final String path = await _tempPath();
    AppDatabase db = await _open(path);
    SqliteTagRepository repo = SqliteTagRepository(db);
    final Tag created = await repo.createTag('  摄影 ', 0xFFB42318);
    expect(created.name, '摄影');
    expect(created.colorValue, 0xFFB42318);
    await expectLater(
      () => repo.createTag('摄影', 0xFF15803D),
      throwsA(isA<TagDuplicateException>()),
    );
    await db.close();

    db = await _open(path);
    repo = SqliteTagRepository(db);
    final List<Tag> tags = await repo.loadTags();
    expect(tags, hasLength(1));
    expect(tags.single.name, '摄影');
    expect(tags.single.colorValue, 0xFFB42318);
    await db.close();
  });

  test('计数来自 items.tags；重命名同步改写条目并保留其他标签', () async {
    final String path = await _tempPath();
    final AppDatabase db = await _open(path);
    final SqliteTagRepository repo = SqliteTagRepository(db);
    final Tag tag = await repo.createTag('摄影', 0xFF1D4ED8);
    await repo.createTag('素材', 0xFF15803D);
    await _insertItem(db, 'i1', <String>['摄影']);
    await _insertItem(db, 'i2', <String>['摄影', '素材']);
    await _insertItem(db, 'i3', <String>['素材']);

    List<Tag> tags = await repo.loadTags();
    expect(
      tags.firstWhere((Tag t) => t.name == '摄影').itemCount,
      2,
    );

    final Tag renamed = await repo.renameTag(tag.id, '拍照');
    expect(renamed.name, '拍照');
    expect(renamed.itemCount, 2);
    expect(_itemTags(db, 'i1'), completion(<String>['拍照']));
    expect(_itemTags(db, 'i2'), completion(<String>['拍照', '素材']));
    expect(_itemTags(db, 'i3'), completion(<String>['素材']));

    tags = await repo.loadTags();
    expect(tags.map((Tag t) => t.name), <String>['拍照', '素材']);
    await db.close();
  });

  test('合并：源标签条目并入目标并去重，源标签删除，条目本身保留', () async {
    final String path = await _tempPath();
    final AppDatabase db = await _open(path);
    final SqliteTagRepository repo = SqliteTagRepository(db);
    final Tag from = await repo.createTag('摄影', 0xFFB42318);
    final Tag to = await repo.createTag('拍照', 0xFF15803D);
    await repo.createTag('素材', 0xFF1D4ED8);
    await _insertItem(db, 'i1', <String>['摄影']);
    await _insertItem(db, 'i2', <String>['摄影', '拍照']);
    await _insertItem(db, 'i3', <String>['拍照', '素材']);

    final TagMergeResult result = await repo.mergeTag(from.id, to.id);
    expect(result.target.name, '拍照');
    expect(result.target.colorValue, 0xFF15803D);
    expect(result.target.itemCount, 3);
    expect(result.movedItems, 3);

    expect(await _itemTags(db, 'i1'), <String>['拍照']);
    expect(await _itemTags(db, 'i2'), <String>['拍照']);
    expect(await _itemTags(db, 'i3'), <String>['拍照', '素材']);
    final List<Tag> tags = await repo.loadTags();
    expect(tags.map((Tag t) => t.name).toSet(), <String>{'拍照', '素材'});
    expect(await db.query('items'), hasLength(3));
    await db.close();
  });

  test('删除：只解除条目关联并删标签，条目保留', () async {
    final String path = await _tempPath();
    final AppDatabase db = await _open(path);
    final SqliteTagRepository repo = SqliteTagRepository(db);
    final Tag tag = await repo.createTag('摄影', 0xFFB42318);
    await _insertItem(db, 'i1', <String>['摄影', '素材']);
    await _insertItem(db, 'i2', <String>['素材']);

    await repo.deleteTag(tag.id);
    expect(await repo.loadTags(), isEmpty);
    expect(await _itemTags(db, 'i1'), <String>['素材']);
    expect(await _itemTags(db, 'i2'), <String>['素材']);
    expect(await db.query('items'), hasLength(2));
    await db.close();
  });

  test('v8 旧库升级到 v9：tags 补 color 列且旧标签使用默认色', () async {
    final String path = await _tempPath();
    final Database legacy = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 8,
        onCreate: (Database db, int version) async {
          await db.execute(
            'CREATE TABLE tags (id INTEGER PRIMARY KEY AUTOINCREMENT, '
            'name TEXT NOT NULL UNIQUE)',
          );
          await db.insert('tags', <String, Object?>{'name': '旧标签'});
        },
      ),
    );
    await legacy.close();

    final AppDatabase db = await _open(path);
    final List<Map<String, Object?>> info =
        await db.rawQuery('PRAGMA table_info(tags)');
    expect(
      info.map((Map<String, Object?> row) => row['name']),
      contains('color'),
    );
    final List<TagRow> rows = await db.select(db.tags).get();
    expect(rows, hasLength(1));
    expect(rows.single.name, '旧标签');
    expect(rows.single.color, defaultTagColorValue);
    await db.close();
  });
}
