import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'drift_test_compat.dart';

import 'package:bookmarkhub_android/domain/backup/backup_models.dart';
import 'package:bookmarkhub_android/data/backup/backup_service.dart';
import 'package:bookmarkhub_android/data/backup/data_privacy_controller.dart';
import 'package:bookmarkhub_android/data/db/database.dart';

/// 临时库与目录。
class _Env {
  _Env(this.db, this.dir, this.dbPath);

  final AppDatabase db;
  final Directory dir;
  final String dbPath;

  static Future<_Env> create() async {
    sqfliteFfiInit();
    final Directory dir = await Directory.systemTemp.createTemp('bh_201');
    final String dbPath = p.join(dir.path, 'library.db');
    final AppDatabase db = await openLibraryWithBackup(
      dbPath,
      factory: databaseFactoryFfi,
    );
    return _Env(db, dir, dbPath);
  }

  Future<void> dispose() async {
    await db.close();
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }
}

/// 造一条带完整字段的条目（按 #169 §3.1 的字段口径）。
Map<String, Object?> _item({
  String id = 'bilibili:BV1GJ411x7h7:favorite',
  String title = '城市夜景延时',
  String authorName = '光影研究所',
  String collectedAt = '2026-11-18T21:32:00+08:00',
  List<String> tags = const <String>['摄影', '素材'],
}) {
  return <String, Object?>{
    'id': id,
    'contentKey': 'bilibili:BV1GJ411x7h7',
    'sourceType': 'favorite',
    'platform': 'bilibili',
    'nativeId': 'BV1GJ411x7h7',
    'title': title,
    'summary': '简介',
    'url': 'https://www.bilibili.com/video/BV1GJ411x7h7',
    'jumpUrl': 'https://www.bilibili.com/video/BV1GJ411x7h7',
    'coverUrl': 'https://cover/1.jpg',
    'authorName': authorName,
    'authorUrl': 'https://space.bilibili.com/1',
    'collectedAt': collectedAt,
    'timeConfidence': 'exact',
    'sourceFolderId': '49185198',
    'sourceFolderName': '默认收藏夹',
    'tags': tags,
    'note': '我的备注',
    'status': 'available',
    'favoriteState': 'on',
    'likeState': 'unknown',
    'importedAt': '2026-11-18T21:32:00+08:00',
    'lastSeenAt': '2026-11-19T10:00:00+08:00',
  };
}

/// 一份合法的备份文档（#169 §8.1 的最小合法样例扩成有内容的）。
Map<String, Object?> _backup({
  List<Map<String, Object?>>? items,
  List<Map<String, Object?>>? collections,
  List<Map<String, Object?>>? collectionItems,
}) {
  final List<Map<String, Object?>> itemList =
      items ?? <Map<String, Object?>>[_item()];
  return <String, Object?>{
    'schemaVersion': 1,
    'appVersion': '2.0.10',
    'exportedAt': '2026-12-11T15:40:00+08:00',
    'generator': 'bookmark_hub',
    'counts': <String, Object?>{
      'items': itemList.length,
      'tags': 2,
      'collections': (collections ?? const <Map<String, Object?>>[]).length,
      'collectionItems':
          (collectionItems ?? const <Map<String, Object?>>[]).length,
      'syncUnits': 0,
    },
    'items': itemList,
    'tags': <Map<String, Object?>>[
      <String, Object?>{'name': '摄影'},
      <String, Object?>{'name': '素材'},
    ],
    'collections': collections ?? const <Map<String, Object?>>[],
    'collectionItems': collectionItems ?? const <Map<String, Object?>>[],
    'syncUnits': const <Map<String, Object?>>[],
    'settings': <String, Object?>{'theme': 'light'},
  };
}

/// 把一份备份写进临时文件。
///
/// 文件名用**真实导出用的形状** `backup-YYYYMMDD-HHmmss.json`
/// （`SqliteDataPrivacyController._pickBackupFile` 断言了这个形状——
/// 「取最新」依赖文件名的字典序）。
Future<File> _writeBackup(Directory dir, Map<String, Object?> doc) async {
  final File file = File(p.join(dir.path, 'backup-20261211-154000.json'));
  await file.writeAsString(jsonEncode(doc), encoding: utf8);
  return file;
}

void main() {
  group('导出落真实文件（#201 第 1 条）', () {
    test('从真实库读数据写文件；文件里不含任何凭证', () async {
      final _Env env = await _Env.create();
      // 造真实数据：一条带标签与集合关联的条目。
      await env.db.insert('items', <String, Object?>{
        'id': 'bilibili:BV1GJ411x7h7:favorite',
        'contentKey': 'bilibili:BV1GJ411x7h7',
        'sourceType': 'favorite',
        'platform': 'bilibili',
        'nativeId': 'BV1GJ411x7h7',
        'title': '城市夜景延时',
        'summary': '简介',
        'url': 'https://www.bilibili.com/video/BV1GJ411x7h7',
        'jumpUrl': 'https://www.bilibili.com/video/BV1GJ411x7h7',
        'coverUrl': 'https://cover/1.jpg',
        'authorName': '光影研究所',
        'authorUrl': null,
        'collectedAt': '2026-11-18T21:32:00+08:00',
        'timeConfidence': 'exact',
        'sourceFolderId': '49185198',
        'sourceFolderName': '默认收藏夹',
        'tags': jsonEncode(<String>['摄影', '素材']),
        'note': '我的备注',
        'status': 'available',
        'favoriteState': 'on',
        'likeState': 'unknown',
        'importedAt': '2026-11-18T21:32:00+08:00',
        'lastSeenAt': '2026-11-19T10:00:00+08:00',
        'importBatchId': 'batch-1',
        'extra': jsonEncode(<String, Object?>{'titleMissing': true}),
      });
      await env.db.insert('tags', <String, Object?>{'name': '摄影'});
      await env.db.insert('tags', <String, Object?>{'name': '素材'});
      await env.db.insert('collections', <String, Object?>{
        'id': 'c1',
        'name': '素材参考',
        'description': '做片头用',
        'sort_order': 0,
      });
      await env.db.insert('collection_items', <String, Object?>{
        'collection_id': 'c1',
        'item_id': 'bilibili:BV1GJ411x7h7:favorite',
      });
      await env.db.insert('settings', <String, Object?>{
        'key': 'theme',
        'value': 'light',
      });

      final Directory out = Directory(p.join(env.dir.path, 'backups'));
      await out.create(recursive: true);
      final SqliteDataPrivacyController controller =
          SqliteDataPrivacyController(
            db: env.db,
            backupDirectory: out,
            dbPath: env.dbPath,
          );
      final ExportResult result = await controller.exportBackup();

      expect(result.itemCount, 1);
      expect(result.bytes, greaterThan(0));
      final File file = File(result.path);
      expect(await file.exists(), isTrue);

      // 文件里不含任何凭证（凭证根本不在白名单里）。
      final String content = await file.readAsString();
      for (final String secret in <String>[
        'SESSDATA',
        'bili_jct',
        'z_c0',
        'Cookie',
        'cookie',
        'password',
        'secret',
      ]) {
        expect(content.contains(secret), isFalse, reason: '文件里不该出现 $secret');
      }

      // 导出内容按 #169 的口径：条目字段齐、集合关联用名字、批次与 extra 不导出。
      final Map<String, Object?> doc =
          jsonDecode(content) as Map<String, Object?>;
      expect(doc['generator'], 'bookmark_hub');
      final List<Object?> exportedItems = doc['items'] as List<Object?>;
      final Map<String, Object?> first =
          exportedItems.first as Map<String, Object?>;
      expect(first['title'], '城市夜景延时');
      expect(first['authorName'], '光影研究所');
      expect(first['collectedAt'], '2026-11-18T21:32:00+08:00');
      expect(first['note'], '我的备注');
      expect(first['coverUrl'], 'https://cover/1.jpg');
      // tags 导出成字符串数组（不是 JSON 串）。
      expect(first['tags'], <String>['摄影', '素材']);
      // 不导出批次 ID 与 extra（#169 §3.1）。
      expect(first.containsKey('importBatchId'), isFalse);
      expect(first.containsKey('extra'), isFalse);
      // 集合关联用集合**名字**。
      final List<Object?> links = doc['collectionItems'] as List<Object?>;
      expect((links.first as Map<String, Object?>)['collection'], '素材参考');
      expect(
        (links.first as Map<String, Object?>)['item'],
        'bilibili:BV1GJ411x7h7:favorite',
      );

      await env.dispose();
    });
  });

  group('导入写真实库（#201 第 2 条）', () {
    test('条目字段 + 条目↔标签关联 + 条目↔集合关联三样都落库；从库读回核对', () async {
      final _Env env = await _Env.create();
      final Map<String, Object?> doc = _backup(
        collections: <Map<String, Object?>>[
          <String, Object?>{
            'id': 'c1',
            'name': '素材参考',
            'description': '做片头用',
            'sortOrder': 0,
          },
        ],
        collectionItems: <Map<String, Object?>>[
          <String, Object?>{
            'collection': '素材参考',
            'item': 'bilibili:BV1GJ411x7h7:favorite',
          },
        ],
      );
      final ImportSummary summary = await SqliteImportSink(env.db).merge(doc);
      expect(summary.added, 1);
      expect(summary.skipped, 0);

      // ① 条目字段：从库里逐项读回核对（不只数条数）。
      final List<Map<String, Object?>> rows = await env.db.query('items');
      expect(rows, hasLength(1));
      final Map<String, Object?> row = rows.first;
      expect(row['title'], '城市夜景延时');
      expect(row['authorName'], '光影研究所');
      expect(row['collectedAt'], '2026-11-18T21:32:00+08:00');
      expect(row['note'], '我的备注');
      expect(row['coverUrl'], 'https://cover/1.jpg');
      expect(row['url'], 'https://www.bilibili.com/video/BV1GJ411x7h7');

      // ② 条目↔标签关联：条目的 tags 列 + tags 表。
      expect(jsonDecode(row['tags'] as String), <String>['摄影', '素材']);
      final List<Map<String, Object?>> tagRows = await env.db.query('tags');
      expect(
        tagRows.map((Map<String, Object?> r) => r['name']).toSet(),
        <String>{'摄影', '素材'},
      );

      // ③ 条目↔集合关联：集合表 + 关联表。
      final List<Map<String, Object?>> collectionRows = await env.db.query(
        'collections',
      );
      expect(collectionRows, hasLength(1));
      expect(collectionRows.first['name'], '素材参考');
      final List<Map<String, Object?>> linkRows = await env.db.query(
        'collection_items',
      );
      expect(linkRows, hasLength(1));
      expect(linkRows.first['item_id'], 'bilibili:BV1GJ411x7h7:favorite');
      expect(linkRows.first['collection_id'], collectionRows.first['id']);

      await env.dispose();
    });
  });

  group('重复导入幂等（#201 第 4 条）', () {
    test('同一份备份导两次：新增 0、跳过全部、集合数不变', () async {
      final _Env env = await _Env.create();
      final Map<String, Object?> doc = _backup(
        collections: <Map<String, Object?>>[
          <String, Object?>{'id': 'c1', 'name': '素材参考', 'sortOrder': 0},
        ],
        collectionItems: <Map<String, Object?>>[
          <String, Object?>{
            'collection': '素材参考',
            'item': 'bilibili:BV1GJ411x7h7:favorite',
          },
        ],
      );
      final SqliteImportSink sink = SqliteImportSink(env.db);
      final ImportSummary first = await sink.merge(doc);
      expect(first.added, 1);

      final ImportSummary second = await sink.merge(doc);
      expect(second.added, 0, reason: '第二次不该新增');
      expect(second.skipped, 1, reason: '第二次应全部跳过');
      // 集合数不变（**没有多出「（导入）」副本**）。
      final List<Map<String, Object?>> collections = await env.db.query(
        'collections',
      );
      expect(collections, hasLength(1));
      expect(collections.first['name'], '素材参考');
      final List<Map<String, Object?>> items = await env.db.query('items');
      expect(items, hasLength(1));

      await env.dispose();
    });

    test('不同 id 但同名 → 加「（导入）」后缀（#169 §6.1）', () async {
      final _Env env = await _Env.create();
      await env.db.insert('collections', <String, Object?>{
        'id': 'old',
        'name': '素材参考',
        'description': null,
        'sort_order': 0,
      });
      final Map<String, Object?> doc = _backup(
        collections: <Map<String, Object?>>[
          <String, Object?>{'id': 'new', 'name': '素材参考', 'sortOrder': 0},
        ],
      );
      await SqliteImportSink(env.db).merge(doc);
      final List<Map<String, Object?>> collections = await env.db.query(
        'collections',
      );
      expect(collections, hasLength(2));
      final Set<String> names = collections
          .map((Map<String, Object?> r) => '${r['name']}')
          .toSet();
      expect(names, containsAll(<String>['素材参考', '素材参考（导入）']));

      await env.dispose();
    });
  });

  group('导入校验补齐 E6/E7/E9/E10（#201 第 3 条）', () {
    Future<void> expectRejected(
      Map<String, Object?> doc,
      String expected,
    ) async {
      final _Env env = await _Env.create();
      final BackupService service = BackupService(
        snapshot: () async => const BackupSnapshot(),
      );
      await expectLater(
        service.importFrom(
          _StringReader(jsonEncode(doc)),
          SqliteImportSink(env.db),
        ),
        throwsA(isA<InvalidBackupException>()),
      );
      // 拒绝的坏文件**一条都不能写进库**。
      final List<Map<String, Object?>> rows = await env.db.query('items');
      expect(rows, isEmpty);
      await env.dispose();
    }

    test('E6：条目缺必填字段 → 拒绝', () async {
      final Map<String, Object?> item = _item()..remove('title');
      await expectRejected(
        _backup(items: <Map<String, Object?>>[item]),
        '第 1 条缺少「title」',
      );
    });

    test('E7：字段类型错（枚举越界）→ 拒绝', () async {
      final Map<String, Object?> item = _item()..['status'] = 'maybe';
      await expectRejected(
        _backup(items: <Map<String, Object?>>[item]),
        '第 1 条的「status」格式不对',
      );
    });

    test('E9：文件内重复 id → 拒绝', () async {
      await expectRejected(
        _backup(items: <Map<String, Object?>>[_item(), _item()]),
        '备份里有重复条目',
      );
    });

    test('E10：集合关联指向不存在的条目 → 拒绝', () async {
      await expectRejected(
        _backup(
          collectionItems: <Map<String, Object?>>[
            <String, Object?>{'collection': '素材参考', 'item': '不存在的条目'},
          ],
        ),
        '集合关联里有找不到的条目',
      );
    });
  });

  group('验收主线：导出 → 删一条 → 导入 → 那条回来', () {
    test('导回来的那条，标题/作者/收藏时间/标签/集合归属与导出前一致', () async {
      final _Env env = await _Env.create();
      // 造一条带标签与集合关联的真实数据。
      await env.db.insert('items', <String, Object?>{
        'id': 'bilibili:BV1GJ411x7h7:favorite',
        'contentKey': 'bilibili:BV1GJ411x7h7',
        'sourceType': 'favorite',
        'platform': 'bilibili',
        'nativeId': 'BV1GJ411x7h7',
        'title': '城市夜景延时',
        'summary': '简介',
        'url': 'https://www.bilibili.com/video/BV1GJ411x7h7',
        'jumpUrl': 'https://www.bilibili.com/video/BV1GJ411x7h7',
        'coverUrl': 'https://cover/1.jpg',
        'authorName': '光影研究所',
        'authorUrl': null,
        'collectedAt': '2026-11-18T21:32:00+08:00',
        'timeConfidence': 'exact',
        'sourceFolderId': '49185198',
        'sourceFolderName': '默认收藏夹',
        'tags': jsonEncode(<String>['摄影', '素材']),
        'note': '我的备注',
        'status': 'available',
        'favoriteState': 'on',
        'likeState': 'unknown',
        'importedAt': '2026-11-18T21:32:00+08:00',
        'lastSeenAt': '2026-11-19T10:00:00+08:00',
        'importBatchId': 'b',
        'extra': null,
      });
      await env.db.insert('tags', <String, Object?>{'name': '摄影'});
      await env.db.insert('tags', <String, Object?>{'name': '素材'});
      await env.db.insert('collections', <String, Object?>{
        'id': 'c1',
        'name': '素材参考',
        'description': '做片头用',
        'sort_order': 0,
      });
      await env.db.insert('collection_items', <String, Object?>{
        'collection_id': 'c1',
        'item_id': 'bilibili:BV1GJ411x7h7:favorite',
      });

      final Directory out = Directory(p.join(env.dir.path, 'backups'));
      await out.create(recursive: true);
      final SqliteDataPrivacyController controller =
          SqliteDataPrivacyController(
            db: env.db,
            backupDirectory: out,
            dbPath: env.dbPath,
          );

      // ① 导出。
      final ExportResult exported = await controller.exportBackup();
      expect(exported.itemCount, 1);

      // **期望值从导出侧独立读出来**（不拿导入侧算出来的变量自比）——
      // 墨渊 2026-12-11 特别点名：期望值要么写死具体值，要么从导出侧独立读出来再比，
      // 否则断言必然通过、漏掉真缺陷（#208 就栽在这上面）。
      final Map<String, Object?> exportedDoc =
          jsonDecode(await File(exported.path).readAsString())
              as Map<String, Object?>;
      final Map<String, Object?> expected =
          (exportedDoc['items'] as List<Object?>).first as Map<String, Object?>;
      final Map<String, Object?> expectedLink =
          (exportedDoc['collectionItems'] as List<Object?>).first
              as Map<String, Object?>;
      // 导出侧本身的值也写死核一次（期望值链的起点是具体值）。
      expect(expected['title'], '城市夜景延时');
      expect(expectedLink['collection'], '素材参考');

      // ② 删一条（连带它的关联）。
      await env.db.rawDelete(
        'items',
        where: 'id = ?',
        whereArgs: <Object?>['bilibili:BV1GJ411x7h7:favorite'],
      );
      await env.db.rawDelete('collection_items');
      expect(await _count(env.db, 'items'), 0);

      // ③ 导入。
      final ImportSummary imported = await controller.importBackup();
      expect(imported.added, 1);
      expect(imported.skipped, 0);

      // ④ 那条回来了，且**逐项**与导出侧独立读出的期望值一致。
      final List<Map<String, Object?>> rows = await env.db.query('items');
      expect(rows, hasLength(1));
      final Map<String, Object?> row = rows.first;
      for (final String field in <String>[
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
        'note',
        'status',
        'favoriteState',
        'likeState',
      ]) {
        expect(row[field], expected[field], reason: '$field 应与导出侧一致');
      }
      // 标签关联与导出侧一致。
      expect(
        jsonDecode(row['tags'] as String),
        expected['tags'],
        reason: '条目↔标签关联应与导出侧一致',
      );
      // 集合归属与导出侧一致。
      final List<Map<String, Object?>> links = await env.db.query(
        'collection_items',
      );
      expect(links, hasLength(1));
      expect(links.first['item_id'], expectedLink['item']);
      final List<Map<String, Object?>> collections = await env.db.query(
        'collections',
      );
      expect(collections, hasLength(1));
      expect(collections.first['name'], expectedLink['collection']);

      await env.dispose();
    });
  });

  group('四格统计走真实库（#201 第 4 条）', () {
    test('条目/标签/集合从真实表读；回收站数不计入条目数', () async {
      final _Env env = await _Env.create();
      await env.db.insert('items', <String, Object?>{
        'id': 'a:1:favorite',
        'contentKey': 'a:1',
        'sourceType': 'favorite',
        'platform': 'bilibili',
        'nativeId': '1',
        'title': '一',
        'url': 'https://x/1',
        'jumpUrl': 'https://x/1',
        'timeConfidence': 'unknown',
        'tags': '[]',
        'status': 'available',
        'favoriteState': 'on',
        'likeState': 'unknown',
        'importedAt': '2026-01-01T00:00:00+08:00',
        'lastSeenAt': '2026-01-01T00:00:00+08:00',
        'importBatchId': 'b',
      });
      await env.db.insert('tags', <String, Object?>{'name': '摄影'});
      await env.db.insert('collections', <String, Object?>{
        'id': 'c1',
        'name': '素材',
        'description': null,
        'sort_order': 0,
      });
      // 回收站里放一条：它**不该**计入条目数。
      await env.db.insert('trash_items', <String, Object?>{
        'id': 'gone:1',
        'title': '已删的',
        'platform': 'bilibili',
        'tags': '[]',
        'deleted_at': '2026-01-01T00:00:00+08:00',
        'expires_at': '2026-02-01T00:00:00+08:00',
      });

      final SqliteDataPrivacyController controller =
          SqliteDataPrivacyController(
            db: env.db,
            backupDirectory: Directory(p.join(env.dir.path, 'backups')),
            dbPath: env.dbPath,
          );
      final LibraryStats stats = await controller.loadStats();
      expect(stats.items, 1);
      expect(stats.tags, 1);
      expect(stats.collections, 1);
      expect(stats.trash, 1, reason: '回收站数单独统计');

      await env.dispose();
    });
  });

  group('导入前自动备份 + 失败回滚（#201 第 3 条）', () {
    test('导入前复制一份库备份文件', () async {
      final _Env env = await _Env.create();
      final Directory out = Directory(p.join(env.dir.path, 'backups'));
      await out.create(recursive: true);
      final File backupFile = await _writeBackup(out, _backup());
      final SqliteDataPrivacyController controller =
          SqliteDataPrivacyController(
            db: env.db,
            backupDirectory: out,
            dbPath: env.dbPath,
          );
      final ImportSummary summary = await controller.importBackup();
      expect(summary.added, 1);
      expect(controller.lastBackupPath, isNotNull);
      expect(await File(controller.lastBackupPath!).exists(), isTrue);
      expect(await backupFile.exists(), isTrue);

      await env.dispose();
    });

    test('导入中途失败 → 数据与导入前一致（事务回滚）', () async {
      final _Env env = await _Env.create();
      // 导入前先造一条既有数据，用来比对「失败后与导入前一致」。
      await env.db.insert('items', <String, Object?>{
        'id': 'existing:1:favorite',
        'contentKey': 'existing:1',
        'sourceType': 'favorite',
        'platform': 'bilibili',
        'nativeId': '1',
        'title': '导入前就在的',
        'url': 'https://x/1',
        'jumpUrl': 'https://x/1',
        'timeConfidence': 'unknown',
        'tags': '[]',
        'status': 'available',
        'favoriteState': 'on',
        'likeState': 'unknown',
        'importedAt': '2026-01-01T00:00:00+08:00',
        'lastSeenAt': '2026-01-01T00:00:00+08:00',
        'importBatchId': 'b',
      });
      final int before = await _count(env.db, 'items');

      // 用注入的失败点：写完第 1 条之后抛错 → 事务整体回滚。
      final Map<String, Object?> doc = _backup(
        items: <Map<String, Object?>>[
          _item(),
          _item(id: 'bilibili:BV2XX411x7h7:favorite'),
        ],
      );
      final BackupService service = BackupService(
        snapshot: () async => const BackupSnapshot(),
      );
      await expectLater(
        service.importFrom(
          _StringReader(jsonEncode(doc)),
          SqliteImportSink(env.db, failAfterItems: 1),
        ),
        throwsA(anything),
      );

      // 失败后数据与导入前一致（条数与关键字段都没变）。
      expect(await _count(env.db, 'items'), before);
      final List<Map<String, Object?>> rows = await env.db.query('items');
      expect(rows, hasLength(before));
      expect(rows.first['title'], '导入前就在的');
      // 集合与关联也没留下半截。
      expect(await _count(env.db, 'collections'), 0);
      expect(await _count(env.db, 'collection_items'), 0);

      await env.dispose();
    });
  });
}

/// 从字符串读文件（测试替身）。
class _StringReader implements FileReader {
  _StringReader(this.content);

  final String content;

  @override
  Future<String> read() async => content;
}

Future<int> _count(AppDatabase db, String table) async {
  final List<Map<String, Object?>> rows = await db.rawQuery(
    'SELECT COUNT(*) AS n FROM $table',
  );
  return (rows.first['n'] as int?) ?? 0;
}
