import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'drift_test_compat.dart';

import 'package:bookmarkhub_android/data/platform/adapters.dart';
import 'package:bookmarkhub_android/data/db/database.dart';
import 'package:bookmarkhub_android/data/db/item_repository.dart';
import 'package:bookmarkhub_android/data/db/sync_item_store.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/domain/sync/sync_pipeline.dart';
import 'package:bookmarkhub_android/data/platform/default_adapter_factories.dart';
import 'package:bookmarkhub_android/features/inbox/collect_home_page.dart';

import 'fake_transport.dart';
import 'fixtures.dart';

Future<String> _tempPath() async {
  sqfliteFfiInit();
  final Directory dir = await Directory.systemTemp.createTemp('bh_sync_test');
  return p.join(dir.path, 'library.db');
}

Future<AppDatabase> _open(String path) =>
    openLibraryWithBackup(path, factory: databaseFactoryFfi);

/// 造一个 B 站取数假实现：`totalItems` 条，分页给。
FakeTransport _biliFake({
  required int totalItems,
  int pageSize = 20,
  String title = '【4K】城市夜景延时',
  String cover = 'https://i0.hdslb.com/cover.jpg',
  int attr = 0,
}) {
  final List<Map<String, Object?>> all = <Map<String, Object?>>[];
  for (int i = 0; i < totalItems; i++) {
    all.add(biliMedia(bvid: 'BV$i', title: title, cover: cover, attr: attr));
  }
  final List<(String, FakeResponse)> routes = <(String, FakeResponse)>[
    ('/x/web-interface/nav', biliNav()),
    (
      '/x/v3/fav/folder/created/list-all',
      biliFolders(<Map<String, Object?>>[
        <String, Object?>{
          'id': 49185198,
          'title': '默认收藏夹',
          'media_count': totalItems,
        },
      ]),
    ),
  ];
  final int pageCount = (totalItems / pageSize).ceil();
  for (int page = 1; page <= pageCount; page++) {
    final int start = (page - 1) * pageSize;
    final int end = (start + pageSize) > totalItems
        ? totalItems
        : start + pageSize;
    routes.add((
      'pn=$page&',
      biliPage(all.sublist(start, end), hasMore: end < totalItems),
    ));
  }
  return FakeTransport(routes);
}

/// 造一个知乎取数假实现。
FakeTransport _zhihuFake(List<Map<String, Object?>> items) {
  return FakeTransport(<(String, FakeResponse)>[
    ('/api/v4/me', FakeResponse.json(<String, Object?>{'url_token': 'tok-11'})),
    (
      '/api/v4/members/',
      FakeResponse.json(<String, Object?>{
        'data': <Object?>[
          <String, Object?>{
            'id': 1001,
            'title': '我的收藏',
            'item_count': items.length,
            'is_public': true,
          },
        ],
      }),
    ),
    (
      '/api/v4/collections/1001/items',
      FakeResponse.json(<String, Object?>{
        'data': items,
        'paging': <String, Object?>{'is_end': true},
      }),
    ),
  ]);
}

Future<Map<String, Object?>> _row(AppDatabase db, String id) async {
  final List<Map<String, Object?>> rows = await db.query(
    'items',
    where: 'id = ?',
    whereArgs: <Object?>[id],
    limit: 1,
  );
  expect(rows, hasLength(1));
  return rows.first;
}

Future<int> _itemCount(AppDatabase db) async {
  final List<Map<String, Object?>> rows = await db.rawQuery(
    'SELECT COUNT(*) AS n FROM items',
  );
  return (rows.first['n'] as int?) ?? 0;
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

void main() {
  group('增量幂等（#159 §2.4）', () {
    test('连跑两次：第二次全是「跳过重复」，条目总数不变', () async {
      final String path = await _tempPath();
      final AppDatabase db = await _open(path);
      final SqliteSyncItemStore store = SqliteSyncItemStore(db);

      // 第一轮：全量（首次同步）。
      final BilibiliAdapter first = BilibiliAdapter(
        transport: _biliFake(totalItems: 45),
        cookie: 'SESSDATA=x',
        isAndroid: false,
      );
      final SyncBatch batch1 = await SyncPipeline(
        store: store,
      ).run(sources: <SyncSource>[SyncSource.allFolders(first)]);
      expect(batch1.fetched, 45);
      expect(batch1.added, 45);
      expect(batch1.updated, 0);
      expect(batch1.skipped, 0);
      expect(batch1.failed, 0);
      expect(batch1.countsBalanced, isTrue);
      expect(await _itemCount(db), 45);

      // 第二轮：整轮都扫完（把增量停止页数放大），仍然是零新增。
      final BilibiliAdapter second = BilibiliAdapter(
        transport: _biliFake(totalItems: 45),
        cookie: 'SESSDATA=x',
        isAndroid: false,
      );
      final SyncBatch batch2 = await SyncPipeline(
        store: store,
        incrementalStopPages: 999,
      ).run(sources: <SyncSource>[SyncSource.allFolders(second)]);
      expect(batch2.fetched, 45);
      expect(batch2.added, 0);
      expect(batch2.updated, 0);
      expect(batch2.skipped, 45);
      expect(batch2.skippedDuplicate, 45);
      expect(batch2.skippedIncomplete, 0);
      expect(batch2.failed, 0);
      expect(batch2.countsBalanced, isTrue);
      // 条目总数不变，也没有第二条同 contentKey 的记录。
      expect(await _itemCount(db), 45);
      final List<Map<String, Object?>> dupes = await db.rawQuery(
        'SELECT contentKey, COUNT(*) AS n FROM items GROUP BY contentKey '
        'HAVING n > 1',
      );
      expect(dupes, isEmpty);
      await db.close();
    });

    test('增量扫描按 #159 §4.1 停：连续 2 页无变更就停，条目数仍不变', () async {
      final String path = await _tempPath();
      final AppDatabase db = await _open(path);
      final SqliteSyncItemStore store = SqliteSyncItemStore(db);

      await SyncPipeline(store: store).run(
        sources: <SyncSource>[
          SyncSource.allFolders(
            BilibiliAdapter(
              transport: _biliFake(totalItems: 45),
              cookie: 'SESSDATA=x',
              isAndroid: false,
            ),
          ),
        ],
      );
      expect(await _itemCount(db), 45);

      final FakeTransport transport = _biliFake(totalItems: 45);
      final SyncBatch batch = await SyncPipeline(store: store).run(
        sources: <SyncSource>[
          SyncSource.allFolders(
            BilibiliAdapter(
              transport: transport,
              cookie: 'SESSDATA=x',
              isAndroid: false,
            ),
          ),
        ],
      );
      expect(batch.added, 0);
      expect(batch.updated, 0);
      expect(batch.skipped, batch.fetched);
      expect(batch.skippedDuplicate, batch.fetched);
      // 只扫了前两页（每页 20 条），比全量少 —— 这就是增量停止规则。
      expect(batch.fetched, 40);
      expect(await _itemCount(db), 45);
      await db.close();
    });
  });

  group('字段所有权（#179 §4）', () {
    test('用户改过的标题不被覆盖；用户所有字段永不覆盖；平台覆盖其余字段', () async {
      final String path = await _tempPath();
      final AppDatabase db = await _open(path);
      final SqliteSyncItemStore store = SqliteSyncItemStore(db);

      await SyncPipeline(store: store).run(
        sources: <SyncSource>[
          SyncSource.allFolders(
            BilibiliAdapter(
              transport: _biliFake(totalItems: 1, title: '平台原标题'),
              cookie: 'SESSDATA=x',
              isAndroid: false,
            ),
          ),
        ],
      );
      Map<String, Object?> row = await _row(db, 'bilibili:BV0:favorite');
      expect(row['title'], '平台原标题');
      expect(row['note'], isNull);
      expect(row['tags'], '[]');

      // 用户改了标题、写了备注、加了标签。
      await db.rawUpdate(
        'items',
        <String, Object?>{
          'title': '我改过的标题',
          'note': '我的备注',
          'tags': jsonEncode(<String>['工作']),
        },
        where: 'id = ?',
        whereArgs: <Object?>['bilibili:BV0:favorite'],
      );

      // 平台侧把标题与封面都改了。
      final SyncBatch batch =
          await SyncPipeline(store: store, incrementalStopPages: 999).run(
            sources: <SyncSource>[
              SyncSource.allFolders(
                BilibiliAdapter(
                  transport: _biliFake(
                    totalItems: 1,
                    title: '平台新标题',
                    cover: 'https://new/cover.jpg',
                  ),
                  cookie: 'SESSDATA=x',
                  isAndroid: false,
                ),
              ),
            ],
          );

      row = await _row(db, 'bilibili:BV0:favorite');
      // 用户改过的标题：保留本地值。
      expect(row['title'], '我改过的标题');
      // 用户所有：备注与标签永不覆盖。
      expect(row['note'], '我的备注');
      expect(row['tags'], jsonEncode(<String>['工作']));
      // 平台所有且用户没有编辑入口的字段：平台覆盖。
      expect(row['coverUrl'], 'https://new/cover.jpg');
      // 平台侧确实变了 → 批次计 updated（#179 §4.4）。
      expect(batch.updated, 1);
      expect(batch.added, 0);
      expect(batch.countsBalanced, isTrue);

      // 快照表记的是「上次从平台写进来的值」：平台新标题。
      final List<Map<String, Object?>> snapshot = await db.query(
        'platform_value_snapshot',
        where: 'item_id = ? AND field = ?',
        whereArgs: <Object?>['bilibili:BV0:favorite', 'title'],
      );
      expect(snapshot, hasLength(1));
      expect(snapshot.single['value'], '平台新标题');
      await db.close();
    });

    test('系统维护字段：importedAt 首次写入后不变，lastSeenAt 每次刷新', () async {
      final String path = await _tempPath();
      final AppDatabase db = await _open(path);
      final SqliteSyncItemStore store = SqliteSyncItemStore(db);

      DateTime clock = DateTime.utc(2026, 12, 11, 10);
      final SyncPipeline pipeline = SyncPipeline(
        store: store,
        now: () => clock,
      );
      await pipeline.run(
        sources: <SyncSource>[
          SyncSource.allFolders(
            BilibiliAdapter(
              transport: _biliFake(totalItems: 1),
              cookie: 'SESSDATA=x',
              isAndroid: false,
            ),
          ),
        ],
      );
      Map<String, Object?> row = await _row(db, 'bilibili:BV0:favorite');
      final Object? importedAt = row['importedAt'];
      expect(importedAt, '2026-12-11T10:00:00.000Z');

      clock = DateTime.utc(2026, 12, 11, 18);
      await SyncPipeline(
        store: store,
        now: () => clock,
        incrementalStopPages: 999,
      ).run(
        sources: <SyncSource>[
          SyncSource.allFolders(
            BilibiliAdapter(
              transport: _biliFake(totalItems: 1),
              cookie: 'SESSDATA=x',
              isAndroid: false,
            ),
          ),
        ],
      );
      row = await _row(db, 'bilibili:BV0:favorite');
      expect(row['importedAt'], importedAt);
      expect(row['lastSeenAt'], '2026-12-11T18:00:00.000Z');
      // 身份字段不变。
      expect(row['id'], 'bilibili:BV0:favorite');
      expect(row['contentKey'], 'bilibili:BV0');
      expect(row['platform'], 'bilibili');
      expect(row['nativeId'], 'BV0');
      expect(row['sourceType'], 'favorite');
      await db.close();
    });
  });

  group('空壳规则（#179 §6）', () {
    test('title 与 url 都为空 → 不写库，计入 skipped', () async {
      final String path = await _tempPath();
      final AppDatabase db = await _open(path);
      final SqliteSyncItemStore store = SqliteSyncItemStore(db);

      final SyncBatch batch = await SyncPipeline(store: store).run(
        sources: <SyncSource>[
          SyncSource.allFolders(
            ZhihuAdapter(
              transport: _zhihuFake(<Map<String, Object?>>[
                zhihuAnswer(id: 1, questionId: null),
              ]),
              cookie: 'z_c0=x',
              isAndroid: false,
            ),
          ),
        ],
      );
      expect(batch.fetched, 1);
      expect(batch.added, 0);
      expect(batch.skipped, 1);
      expect(batch.skippedIncomplete, 1);
      expect(batch.failed, 0);
      expect(batch.countsBalanced, isTrue);
      expect(await _itemCount(db), 0);
      await db.close();
    });

    test('url 为空但 title 非空 → 不写库（点不开），计入 skipped', () async {
      final String path = await _tempPath();
      final AppDatabase db = await _open(path);
      final SqliteSyncItemStore store = SqliteSyncItemStore(db);

      final SyncBatch batch = await SyncPipeline(store: store).run(
        sources: <SyncSource>[
          SyncSource.allFolders(
            ZhihuAdapter(
              transport: _zhihuFake(<Map<String, Object?>>[
                zhihuAnswer(id: 2, title: '有标题没链接', questionId: null),
              ]),
              cookie: 'z_c0=x',
              isAndroid: false,
            ),
          ),
        ],
      );
      expect(batch.added, 0);
      expect(batch.skipped, 1);
      expect(batch.skippedIncomplete, 1);
      expect(await _itemCount(db), 0);
      await db.close();
    });

    test('title 为空但 url 非空 → 写入占位标题，并在 extra 打标记', () async {
      final String path = await _tempPath();
      final AppDatabase db = await _open(path);
      final SqliteSyncItemStore store = SqliteSyncItemStore(db);

      final SyncBatch batch = await SyncPipeline(store: store).run(
        sources: <SyncSource>[SyncSource.allFolders(_TitleAdapter(title: ''))],
      );
      expect(batch.added, 1);
      expect(batch.skipped, 0);
      expect(batch.countsBalanced, isTrue);

      final Map<String, Object?> row = await _row(db, 'zhihu:3:favorite');
      expect(row['title'], placeholderTitle);
      expect(row['url'], 'https://www.zhihu.com/question/555/answer/3');
      final Map<String, dynamic> extra =
          jsonDecode(row['extra'] as String) as Map<String, dynamic>;
      expect(extra['titleMissing'], isTrue);
      await db.close();
    });

    test('旧库占位标题在下一次同步拿到真标题后自动回填，无需手动改', () async {
      final String path = await _tempPath();
      final AppDatabase db = await _open(path);
      final SqliteSyncItemStore store = SqliteSyncItemStore(db);

      await SyncPipeline(store: store).run(
        sources: <SyncSource>[SyncSource.allFolders(_TitleAdapter(title: ''))],
      );
      expect((await _row(db, 'zhihu:3:favorite'))['title'], placeholderTitle);

      final SyncBatch second = await SyncPipeline(store: store).run(
        sources: <SyncSource>[
          SyncSource.allFolders(_TitleAdapter(title: '自动回填的标题')),
        ],
      );
      expect(second.updated, 1);
      final Map<String, Object?> row = await _row(db, 'zhihu:3:favorite');
      expect(row['title'], '自动回填的标题');
      final Map<String, dynamic> extra =
          jsonDecode(row['extra'] as String) as Map<String, dynamic>;
      expect(extra['titleMissing'], isNull);
      await db.close();
    });
  });

  group('批次记录（#179 §3.2）', () {
    test('一批一记录，四类计数之和等于 fetched', () async {
      final String path = await _tempPath();
      final AppDatabase db = await _open(path);
      final SqliteSyncItemStore store = SqliteSyncItemStore(db);

      final SyncBatch batch = await SyncPipeline(store: store).run(
        sources: <SyncSource>[
          SyncSource.allFolders(
            BilibiliAdapter(
              transport: _biliFake(totalItems: 3),
              cookie: 'SESSDATA=x',
              isAndroid: false,
            ),
          ),
        ],
      );
      final List<Map<String, Object?>> rows = await db.query('import_batches');
      expect(rows, hasLength(1));
      final Map<String, Object?> row = rows.single;
      expect(row['id'], batch.id);
      expect(row['kind'], 'sync');
      expect(row['status'], 'succeeded');
      expect(row['fetched'], 3);
      expect(row['added'], 3);
      expect(row['updated'], 0);
      expect(row['skipped'], 0);
      expect(row['failed'], 0);
      expect(row['truncated'], 0);
      expect(row['error_code'], isNull);
      expect(row['started_at'], isNotNull);
      expect(row['finished_at'], isNotNull);
      await db.close();
    });

    test('登录态失效：批次记 aborted，不写任何条目', () async {
      final String path = await _tempPath();
      final AppDatabase db = await _open(path);
      final SqliteSyncItemStore store = SqliteSyncItemStore(db);

      final FakeTransport transport = FakeTransport(<(String, FakeResponse)>[
        (
          '/x/web-interface/nav',
          FakeResponse.json(<String, Object?>{'code': -101}),
        ),
      ]);
      final SyncBatch batch = await SyncPipeline(store: store).run(
        sources: <SyncSource>[
          SyncSource.allFolders(
            BilibiliAdapter(
              transport: transport,
              cookie: 'SESSDATA=x',
              isAndroid: false,
            ),
          ),
        ],
      );
      expect(batch.status, BatchStatus.aborted);
      expect(batch.fetched, 0);
      expect(batch.added, 0);
      expect(batch.errorCode, isNotNull);
      expect(await _itemCount(db), 0);
      await db.close();
    });
  });

  group('凭证来源', () {
    test('只从应用自己的凭证存储读；没登录的平台不发请求', () async {
      final String path = await _tempPath();
      final AppDatabase db = await _open(path);
      final SqliteSyncItemStore store = SqliteSyncItemStore(db);
      final FakeCredentialStore credentials = FakeCredentialStore(
        <String, String>{platformBilibili: 'SESSDATA=from-app-store'},
      );
      final FakeTransport transport = _biliFake(totalItems: 2);

      final SyncCoordinator coordinator = SyncCoordinator(
        credentials: credentials,
        store: store,
        adapterFactories: defaultAdapterFactories(transport),
      );
      final List<PlatformAdapter> adapters = await coordinator
          .loggedInAdapters();
      expect(adapters, hasLength(1));
      expect(adapters.single.platform, platformBilibili);
      // 四个平台都问过，但只有 B 站有 Cookie。
      expect(credentials.readPlatforms, <String>[
        platformBilibili,
        platformZhihu,
        platformXiaohongshu,
        platformXiaoheihe,
      ]);

      final SyncBatch? batch = await coordinator.runAll();
      expect(batch, isNotNull);
      expect(batch!.added, 2);
      // 请求里带的 Cookie 就是凭证存储里那一份。
      expect(transport.headers.first['Cookie'], 'SESSDATA=from-app-store');
      // 没登录的平台一个请求都不发。
      expect(
        transport.requests
            .where((Uri u) => u.toString().contains('zhihu.com'))
            .isEmpty,
        isTrue,
      );
      await db.close();
    });

    test('源码里不出现人工验收用的凭证目录（生产路径不读它）', () async {
      final Directory lib = Directory(p.join(Directory.current.path, 'lib'));
      expect(await lib.exists(), isTrue);
      final List<File> files = lib
          .listSync(recursive: true)
          .whereType<File>()
          .where((File f) => f.path.endsWith('.dart'))
          .toList();
      expect(files, isNotEmpty);
      for (final File file in files) {
        final String content = await file.readAsString();
        expect(
          content.contains('chuchuang-secrets'),
          isFalse,
          reason: '${file.path} 不该引用人工验收用的凭证目录',
        );
      }
    });
  });

  group('结果在收藏箱看得见', () {
    test('写入后收藏箱读到条目：标题/作者/来源夹/收藏时间都对得上', () async {
      final String path = await _tempPath();
      final AppDatabase db = await _open(path);
      final SqliteSyncItemStore store = SqliteSyncItemStore(db);

      await SyncPipeline(store: store).run(
        sources: <SyncSource>[
          SyncSource.allFolders(
            BilibiliAdapter(
              transport: _biliFake(totalItems: 3),
              cookie: 'SESSDATA=x',
              isAndroid: false,
            ),
          ),
          SyncSource.allFolders(
            ZhihuAdapter(
              transport: _zhihuFake(<Map<String, Object?>>[
                zhihuAnswer(id: 1987230940272013480),
              ]),
              cookie: 'z_c0=x',
              isAndroid: false,
            ),
          ),
        ],
      );

      final List<FavEntry> entries = await SqliteItemRepository(db).loadAll();
      expect(entries, hasLength(4));
      final FavEntry bili = entries.firstWhere(
        (FavEntry e) => e.platform == 'B站',
      );
      expect(bili.title, '【4K】城市夜景延时');
      expect(bili.authorName, '城市影像');
      expect(bili.sourceFolderName, '默认收藏夹');
      expect(bili.collectedAt, isNotNull);
      final FavEntry zhihu = entries.firstWhere(
        (FavEntry e) => e.platform == '知乎',
      );
      expect(zhihu.title, '如何看待「e分之1」这种说法？');
      expect(zhihu.titleMissing, isFalse);
      expect(zhihu.authorName, '17岁亚当');
      expect(zhihu.sourceFolderName, '我的收藏');
      await db.close();
    });

    testWidgets('收藏箱页面显示同步进来的条目', (WidgetTester tester) async {
      // 真实 SQLite 在 widget 测试的假时钟里跑不完，所以库相关的部分放进 runAsync。
      late final List<FavEntry> entries;
      await tester.runAsync(() async {
        final String path = await _tempPath();
        final AppDatabase db = await _open(path);
        final SqliteSyncItemStore store = SqliteSyncItemStore(db);
        await SyncPipeline(store: store).run(
          sources: <SyncSource>[
            SyncSource.allFolders(
              BilibiliAdapter(
                transport: _biliFake(totalItems: 1),
                cookie: 'SESSDATA=x',
                isAndroid: false,
              ),
            ),
          ],
        );
        entries = await SqliteItemRepository(db).loadAll();
        await db.close();
      });
      expect(entries, hasLength(1));

      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        FluentApp(
          theme: buildFluentLightTheme(),
          home: CollectHomePage(loadEntries: () async => entries),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('【4K】城市夜景延时'), findsOneWidget);
      expect(find.textContaining('B站 · 默认收藏夹'), findsOneWidget);
    }, timeout: const Timeout(Duration(seconds: 90)));
  });

  group('表结构', () {
    test('items 表列集合仍与 docs/item.schema.json 完全一致（25 列）', () async {
      final String path = await _tempPath();
      final AppDatabase db = await _open(path);
      final List<Map<String, Object?>> info = await db.rawQuery(
        'PRAGMA table_info(items)',
      );
      final Set<String> columns = info
          .map((Map<String, Object?> row) => row['name'] as String)
          .toSet();
      final Set<String> schemaFields = await _schemaItemFields();
      expect(schemaFields, hasLength(25));
      expect(columns, schemaFields);
      expect(itemTableColumns.toSet(), schemaFields);

      final List<Map<String, Object?>> tables = await db.query(
        'sqlite_master',
        where: 'type = ?',
        whereArgs: <Object?>['table'],
      );
      final Set<String> names = tables
          .map((Map<String, Object?> row) => row['name'] as String)
          .toSet();
      expect(
        names.containsAll(<String>[
          'items',
          'sync_units',
          'trash_items',
          'tags',
          'settings',
          'platform_value_snapshot',
          'import_batches',
        ]),
        isTrue,
      );
      await db.close();
    });
  });
}

/// 测试用适配器：可控制标题是否为空，用来验证标题占位与自动回填。
class _TitleAdapter extends PlatformAdapter {
  _TitleAdapter({required this.title});

  final String title;

  @override
  String get platform => 'zhihu';

  @override
  String get label => '知乎';

  @override
  List<String> get requiredCookieKeys => const <String>['z_c0'];

  @override
  Future<LoginStatus> checkLogin() async => LoginStatus.valid;

  @override
  Future<List<RemoteFolder>> listFolders() async => const <RemoteFolder>[
    RemoteFolder(id: '1001', name: '我的收藏'),
  ];

  @override
  Future<FetchPage> fetchPage(RemoteFolder folder, int page) async {
    if (page > 1) return const FetchPage(items: <PlatformItem>[]);
    return FetchPage(
      items: <PlatformItem>[
        PlatformItem(
          platform: platform,
          nativeId: '3',
          sourceType: 'favorite',
          title: title,
          url: 'https://www.zhihu.com/question/555/answer/3',
          jumpUrl: 'https://www.zhihu.com/question/555/answer/3',
          sourceFolderId: folder.id,
          sourceFolderName: folder.name,
        ),
      ],
    );
  }
}
