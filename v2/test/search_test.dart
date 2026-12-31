import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'drift_test_compat.dart';

import 'package:bookmarkhub_android/data/db/database.dart';
import 'package:bookmarkhub_android/data/db/search_store.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/domain/search/search.dart';
import 'package:bookmarkhub_android/features/inbox/collect_home_page.dart';

Future<AppDatabase> _openDb() async {
  sqfliteFfiInit();
  final Directory dir = await Directory.systemTemp.createTemp('bh_221');
  return openLibraryWithBackup(
    p.join(dir.path, 'library.db'),
    factory: databaseFactoryFfi,
  );
}

/// 造一条条目（字段名照 items 表）。
Future<void> _insert(
  AppDatabase db, {
  required String id,
  required String title,
  String summary = '',
  String note = '',
  String tags = '[]',
  String authorName = '',
  String sourceFolderName = '',
  String platform = 'bilibili',
}) async {
  await _insertMany(db, <Map<String, Object?>>[
    _row(
      id: id,
      title: title,
      summary: summary,
      note: note,
      tags: tags,
      authorName: authorName,
      sourceFolderName: sourceFolderName,
      platform: platform,
    ),
  ]);
}

/// 造一条条目的行数据。
Map<String, Object?> _row({
  required String id,
  required String title,
  String summary = '',
  String note = '',
  String tags = '[]',
  String authorName = '',
  String sourceFolderName = '',
  String platform = 'bilibili',
}) {
  return <String, Object?>{
    'id': id,
    'contentKey': 'k-$id',
    'sourceType': 'favorite',
    'platform': platform,
    'nativeId': id,
    'title': title,
    'summary': summary,
    'url': 'https://example.com/$id',
    'jumpUrl': 'https://example.com/$id',
    'coverUrl': null,
    'authorName': authorName,
    'authorUrl': null,
    'collectedAt': null,
    'timeConfidence': 'unknown',
    'sourceFolderId': null,
    'sourceFolderName': sourceFolderName,
    'tags': tags,
    'note': note,
    'status': 'available',
    'favoriteState': 'on',
    'likeState': 'unknown',
    'importedAt': '2026-12-11T00:00:00+08:00',
    'lastSeenAt': '2026-12-11T00:00:00+08:00',
    'importBatchId': 'b',
  };
}

/// 批量插入（**一个事务里插完**——逐条 insert 会慢到跑不动）。
Future<void> _insertMany(
  AppDatabase db,
  List<Map<String, Object?>> rows,
) async {
  await db.transaction(() async {
    for (final Map<String, Object?> row in rows) {
      await db.insert('items', row);
    }
  });
}

void main() {
  group('关键词拆分（#181 §3.3 / §3.4）', () {
    test('去首尾空白；半角与全角空格都算分隔符', () {
      expect(splitSearchKeywords('  夜景   城市  '), <String>['夜景', '城市']);
      expect(splitSearchKeywords('夜景　城市'), <String>['夜景', '城市']);
    });

    test('纯空白等于未输入；最多取前 5 个词', () {
      expect(splitSearchKeywords('   '), isEmpty);
      expect(splitSearchKeywords(''), isEmpty);
      expect(splitSearchKeywords('a b c d e f g'), <String>[
        'a',
        'b',
        'c',
        'd',
        'e',
      ]);
    });

    test('长度上限 64（超出即为过长）', () {
      expect(isSearchKeywordTooLong('a' * 64), isFalse);
      expect(isSearchKeywordTooLong('a' * 65), isTrue);
    });
  });

  group('LIKE 兜底检索（#181 §3.1）', () {
    test('大小写不敏感：LIKE 显式 NOCASE', () async {
      final AppDatabase db = await _openDb();
      await _insert(db, id: 'a', title: 'ZZZ 教程');

      // 期望值是**写死的具体值**（不是实现返回的字段）。
      final SearchOutcome lower = await searchItems(db, 'zzz');
      expect(lower.totalCount, 1);
      expect(lower.returnedCount, 1);
      expect(lower.entries.single.title, 'ZZZ 教程');

      final SearchOutcome upper = await searchItems(db, 'ZZZ');
      expect(upper.totalCount, 1);
      expect(upper.returnedCount, 1);
      await db.close();
    });

    test('正文中间命中可查（子串匹配）', () async {
      final AppDatabase db = await _openDb();
      await _insert(db, id: 'a', title: '城市夜景延时摄影');

      // 「夜景」在「城市夜景延时摄影」中间 → 应命中。
      final SearchOutcome outcome = await searchItems(db, '夜景');
      expect(outcome.totalCount, 1);
      expect(outcome.returnedCount, 1);
      expect(outcome.entries.single.title, '城市夜景延时摄影');
      await db.close();
    });

    test('参与字段：标题 / 摘要 / 备注 / 标签各都能命中', () async {
      final AppDatabase db = await _openDb();
      await _insert(db, id: 't', title: '标题里有甲', summary: '摘要里有乙');
      await _insert(db, id: 'n', title: '别的', note: '备注里有丙');
      await _insert(db, id: 'g', title: '别的', tags: '["标签里有丁"]');

      expect((await searchItems(db, '甲')).totalCount, 1);
      expect((await searchItems(db, '乙')).totalCount, 1);
      expect((await searchItems(db, '丙')).totalCount, 1);
      expect((await searchItems(db, '丁')).totalCount, 1);
      await db.close();
    });

    test('多词 AND：每个词都要命中', () async {
      final AppDatabase db = await _openDb();
      await _insert(db, id: 'both', title: '城市 夜景 摄影');
      await _insert(db, id: 'one', title: '只有城市');

      final SearchOutcome both = await searchItems(db, '城市 夜景');
      // 期望值写死：两条都含「城市」，但只有一条含「夜景」→ AND 只留一条。
      expect(both.totalCount, 1);
      expect(both.entries.single.id, 'both');
      await db.close();
    });

    test('空关键词不检索', () async {
      final AppDatabase db = await _openDb();
      await _insert(db, id: 'a', title: '随便什么');
      final SearchOutcome outcome = await searchItems(db, '   ');
      expect(outcome.totalCount, 0);
      expect(outcome.returnedCount, 0);
      expect(outcome.notice, isNull);
      await db.close();
    });
  });

  group('两个上限与截断可感知（#221 第 2/3/5 条）', () {
    test('结果条数上限 500：超出被截断，命中总数仍正确', () async {
      final AppDatabase db = await _openDb();
      // 造 520 条命中（超过 500）——一个事务里插完。
      await _insertMany(
        db,
        List<Map<String, Object?>>.generate(
          520,
          (int i) => _row(id: 'i$i', title: '命中词 条$i'),
        ),
      );
      final SearchOutcome outcome = await searchItems(db, '命中词');
      // 期望值是**测试自己数出来的**：库里命中 520 条，返回上限 500 条。
      final List<Map<String, Object?>> counted = await db.rawQuery(
        'SELECT COUNT(*) AS n FROM items WHERE title LIKE ? COLLATE NOCASE',
        <Object?>['%命中词%'],
      );
      expect(counted.first['n'], 520);
      expect(outcome.totalCount, 520);
      expect(outcome.returnedCount, 500);
      expect(outcome.entries, hasLength(500));
      expect(outcome.truncatedByResultLimit, isTrue);
      // 520 条命中全部落在前 2,000 行内 → 扫描没截断。
      expect(outcome.truncatedByScanLimit, isFalse);
      // 截断时才出现提示，且是 search.limit_note 那句（**不含**兜底那句）。
      expect(outcome.notice, searchLimitNote);
      expect(outcome.notices, <String>[searchLimitNote]);
      expect(outcome.notice, contains('500'));
      await db.close();
    });

    test('未超上限：结果完整、命中总数等于返回条数、不出现提示', () async {
      final AppDatabase db = await _openDb();
      for (int i = 0; i < 3; i++) {
        await _insert(db, id: 'i$i', title: '命中词 条$i');
      }
      final SearchOutcome outcome = await searchItems(db, '命中词');
      expect(outcome.totalCount, 3);
      expect(outcome.returnedCount, 3);
      expect(outcome.truncatedByResultLimit, isFalse);
      expect(outcome.truncatedByScanLimit, isFalse);
      // **没被截断就一句提示都不该有**。
      expect(outcome.notices, isEmpty);
      expect(outcome.notice, isNull);
      await db.close();
    });
  });

  group('扫描上限的判据（#221 墨渊口径：全表命中数 > 前 N 行内命中数）', () {
    // 这两条是同一个判据的两面，**期望值都用具体条数构造**，不看实现的返回值。
    test('库里 2,100 条但命中都在前 2,000 行内 → 扫描没截断，不出现「结果可能不完整」', () async {
      final AppDatabase db = await _openDb();
      // 2,100 行 > 扫描上限 2,000；命中的 10 条全在 rowid 0..9，落在扫描范围内。
      await _insertMany(
        db,
        List<Map<String, Object?>>.generate(
          2100,
          (int i) => _row(id: 'i$i', title: i < 10 ? '命中词 条$i' : '别的 条$i'),
        ),
      );
      final SearchOutcome outcome = await searchItems(db, '命中词');

      // 期望值写死：库里命中 10 条，全部落在前 2,000 行内。
      expect(outcome.totalCount, 10);
      expect(outcome.returnedCount, 10);
      // **修复前这里返回 true**——判的是「库里有多少条」，不是「扫描漏没漏」。
      expect(outcome.truncatedByScanLimit, isFalse);
      expect(outcome.notices, isEmpty);
      expect(outcome.notice, isNull);
      await db.close();
    });

    test('命中落在前 2,000 行之外 → 扫描真的截断了，出现「结果可能不完整」', () async {
      final AppDatabase db = await _openDb();
      // 2,100 行；命中的 50 条全在 rowid 2,050..2,099，**整段在扫描上限之外**。
      await _insertMany(
        db,
        List<Map<String, Object?>>.generate(
          2100,
          (int i) => _row(id: 'i$i', title: i >= 2050 ? '命中词 条$i' : '别的 条$i'),
        ),
      );
      final SearchOutcome outcome = await searchItems(db, '命中词');

      // 期望值写死：全表命中 50 条，前 2,000 行里 0 条 → 有命中被挡在外面。
      expect(outcome.totalCount, 0);
      expect(outcome.returnedCount, 0);
      expect(outcome.truncatedByResultLimit, isFalse);
      expect(outcome.truncatedByScanLimit, isTrue);
      expect(outcome.notices, <String>[searchLikeFallbackNote]);
      await db.close();
    });
  });

  group('七类字段（#181 §2.1 / 墨渊口径：库层补齐到七类）', () {
    test('七类各造一条：作者 / 备注 / 标签 / 来源夹 / 平台显示名都能命中', () async {
      final AppDatabase db = await _openDb();
      // 每条条目的标题都固定，命中只可能来自被测的那一类字段。
      // 平台那条单独用 `zhihu`：`bilibili` 的标识串里含 `bi li`，搜英文词时会
      // 连带命中别的行，测「作者」这类英文写法时会把结果搅浑。
      await _insert(db, id: 'summary', title: '别的', summary: '摘要里有乙');
      await _insert(db, id: 'author', title: '别的', authorName: '老王爱拍片');
      await _insert(db, id: 'note', title: '别的', note: '适合做夜景片头');
      await _insert(db, id: 'tags', title: '别的', tags: '["风景摄影"]');
      await _insert(db, id: 'folder', title: '别的', sourceFolderName: '默认收藏夹');
      await _insert(db, id: 'platform', title: '别的', platform: 'zhihu');

      // 每条断言写死「命中的是哪一条」——不从实现返回值里拼期望。
      expect(
        (await searchItems(db, '乙')).entries.map((FavEntry e) => e.id),
        <String>['summary'],
      );
      expect(
        (await searchItems(db, '老王')).entries.map((FavEntry e) => e.id),
        <String>['author'],
      );
      expect(
        (await searchItems(db, '夜景片头')).entries.map((FavEntry e) => e.id),
        <String>['note'],
      );
      expect(
        (await searchItems(db, '风景')).entries.map((FavEntry e) => e.id),
        <String>['tags'],
      );
      expect(
        (await searchItems(db, '收藏夹')).entries.map((FavEntry e) => e.id),
        <String>['folder'],
      );
      // 平台按**显示名**命中（#181 §2.1）；`platform` 列存的是 `zhihu`。
      expect(
        (await searchItems(db, '知乎')).entries.map((FavEntry e) => e.id),
        <String>['platform'],
      );
      await db.close();
    });

    test('平台标识串不参与匹配（#181 §2.2）：搜「bilibili」命中 0 条', () async {
      final AppDatabase db = await _openDb();
      await _insert(db, id: 'p', title: '别的', platform: 'bilibili');
      // 期望值写死：标识串是内部串，§2.2 明确不参与匹配。
      expect((await searchItems(db, 'bilibili')).totalCount, 0);
      expect((await searchItems(db, 'B站')).totalCount, 1);
      await db.close();
    });

    test('标签按元素比对：跨引号边界的词不该命中', () async {
      final AppDatabase db = await _openDb();
      await _insert(db, id: 't', title: '别的', tags: '["甲","乙"]');
      // 命中单个标签名 → 1 条。
      expect((await searchItems(db, '甲')).totalCount, 1);
      // 期望值写死：`甲","乙` 这串只存在于 JSON 语法里，不是任何标签名 → 0 条。
      expect((await searchItems(db, '甲","乙')).totalCount, 0);
      await db.close();
    });
  });

  group('内存过滤与库层一致（#221 墨渊口径 ④）', () {
    test('FavEntry.matches 与库层同口径：七类都能命中', () {
      FavEntry entry({
        String title = '别的',
        String summary = '',
        String authorName = '',
        String note = '',
        List<String> tags = const <String>[],
        String sourceFolderName = '',
        String platform = 'B站',
      }) => FavEntry(
        id: 'x',
        title: title,
        platform: platform,
        summary: summary,
        authorName: authorName,
        note: note,
        tags: tags,
        sourceFolderName: sourceFolderName,
      );

      expect(entry(title: '标题甲').matches('标题甲'), isTrue);
      expect(entry(summary: '摘要乙').matches('摘要乙'), isTrue);
      expect(entry(authorName: '老王').matches('老王'), isTrue);
      expect(entry(note: '夜景片头').matches('夜景片头'), isTrue);
      expect(entry(tags: <String>['风景']).matches('风景'), isTrue);
      expect(entry(sourceFolderName: '默认收藏夹').matches('收藏夹'), isTrue);
      expect(entry(platform: '小红书').matches('小红书'), isTrue);
    });

    test('FavEntry.matches 与库层同口径：多词 AND，不是整串子串匹配', () {
      const FavEntry entry = FavEntry(
        id: 'x',
        title: '城市 夜景 摄影',
        platform: 'B站',
      );
      // 旧实现是整串 contains('城市 夜景')，这里两词分开写在中间 → 旧实现 false。
      expect(entry.matches('城市 夜景'), isTrue);
      // 只含一个词的那条不该被 AND 带出来。
      expect(
        const FavEntry(id: 'y', title: '只有城市', platform: 'B站').matches('城市 夜景'),
        isFalse,
      );
    });
  });

  group('LIKE 通配符按字面比（白砚 #221 第 1 轮退回的那一处）', () {
    // 四条造数：普通标题 / 有下划线 / 含百分号 / 很多反斜杠。
    Future<AppDatabase> seeded() async {
      final AppDatabase db = await _openDb();
      await _insertMany(db, <Map<String, Object?>>[
        _row(id: 'plain', title: '普通标题'),
        _row(id: 'under', title: '有_下线'),
        _row(id: 'percent', title: '含百分号100%'),
        _row(id: 'slash', title: r'很多\符号\\'),
      ]);
      return db;
    }

    test('搜「_」只命中含下划线那一条（不是库里全部）', () async {
      final AppDatabase db = await seeded();
      final SearchOutcome outcome = await searchItems(db, '_');
      // 命中 id 写死：修复前这里会把四条全带出来（`_` 匹配任意单个字符）。
      expect(outcome.entries.map((FavEntry e) => e.id), <String>['under']);
      expect(outcome.totalCount, 1);
      await db.close();
    });

    test('搜「%」只命中含百分号那一条（不是库里全部）', () async {
      final AppDatabase db = await seeded();
      final SearchOutcome outcome = await searchItems(db, '%');
      expect(outcome.entries.map((FavEntry e) => e.id), <String>['percent']);
      expect(outcome.totalCount, 1);
      await db.close();
    });

    test('搜「\\」能找到本身含反斜杠的那一条', () async {
      final AppDatabase db = await seeded();
      final SearchOutcome outcome = await searchItems(db, r'\');
      expect(outcome.entries.map((FavEntry e) => e.id), <String>['slash']);
      expect(outcome.totalCount, 1);
      await db.close();
    });

    test('通配符也走标签那一路：标签里的「_」按字面比', () async {
      final AppDatabase db = await _openDb();
      await _insertMany(db, <Map<String, Object?>>[
        _row(id: 'tag-under', title: '别的', tags: '["甲_乙"]'),
        _row(id: 'tag-plain', title: '别的', tags: '["甲乙"]'),
      ]);
      // 期望值写死：只有标签名里真有下划线的那条命中。
      expect(
        (await searchItems(db, '_')).entries.map((FavEntry e) => e.id),
        <String>['tag-under'],
      );
      await db.close();
    });
  });

  group('界面提示不是常驻（#221 第 4 条）', () {
    testWidgets('未截断时界面上搜不到那两句提示；截断时才出现', (WidgetTester tester) async {
      // 组件测试里**不碰真实数据库**（真实 I/O 在假时钟里不会完成，会把
      // pumpAndSettle 拖死）——查询层由上面那些非组件测试覆盖，
      // 这里只验证「提示出现与否」的界面行为，用假检索回调。
      SearchOutcome outcome = const SearchOutcome(
        entries: <FavEntry>[],
        totalCount: 0,
        returnedCount: 0,
        truncatedByResultLimit: false,
        truncatedByScanLimit: false,
      );

      tester.view.physicalSize = const Size(900, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        FluentApp(
          theme: buildFluentLightTheme(),
          home: CollectHomePage(
            loadEntries: () async => <FavEntry>[
              const FavEntry(id: 'a', title: '夜景 教程', platform: 'B站'),
            ],
            searchEntries: (String keyword) async => outcome,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 正常搜索（没截断）→ 两句提示都不出现。
      await tester.enterText(
        find.byKey(const ValueKey<String>('inbox-search-box')),
        '夜景',
      );
      await tester.pumpAndSettle();
      expect(find.text(searchLimitNote), findsNothing);
      expect(find.text(searchLikeFallbackNote), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('search-limit-notice')),
        findsNothing,
      );

      // 换成被截断的结果 → limit_note 出现。
      outcome = const SearchOutcome(
        entries: <FavEntry>[],
        totalCount: 520,
        returnedCount: 500,
        truncatedByResultLimit: true,
        truncatedByScanLimit: false,
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('inbox-search-box')),
        '夜景 ',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('search-limit-notice')),
        findsOneWidget,
      );
      expect(find.text(searchLimitNote), findsOneWidget);

      // 换成触到扫描上限的结果 → like_fallback_note 出现。
      outcome = const SearchOutcome(
        entries: <FavEntry>[],
        totalCount: 30,
        returnedCount: 30,
        truncatedByResultLimit: false,
        truncatedByScanLimit: true,
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('inbox-search-box')),
        '夜景  ',
      );
      await tester.pumpAndSettle();
      expect(find.text(searchLikeFallbackNote), findsOneWidget);
      expect(find.text(searchLimitNote), findsNothing);
    });

    testWidgets('截断提示能关：点「清除」提示消失；提示条内有可点的关闭按钮', (WidgetTester tester) async {
      // 墨渊 seq 3：提示「能关或自动消失」，不许一直挂着。
      const SearchOutcome outcome = SearchOutcome(
        entries: <FavEntry>[],
        totalCount: 520,
        returnedCount: 500,
        truncatedByResultLimit: true,
        truncatedByScanLimit: false,
      );

      tester.view.physicalSize = const Size(900, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        FluentApp(
          theme: buildFluentLightTheme(),
          home: CollectHomePage(
            loadEntries: () async => <FavEntry>[
              const FavEntry(id: 'a', title: '夜景 教程', platform: 'B站'),
            ],
            searchEntries: (String keyword) async => outcome,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // ① 截断后提示出现。
      await tester.enterText(
        find.byKey(const ValueKey<String>('inbox-search-box')),
        '夜景',
      );
      await tester.pumpAndSettle();
      expect(find.text(searchLimitNote), findsOneWidget);

      // ② 提示条内有关闭按钮，点掉后提示消失（**不是靠断言某个布尔**）。
      final Finder noticeClose = find.byKey(
        const ValueKey<String>('search-notice-close'),
      );
      expect(noticeClose, findsOneWidget);
      await tester.tap(noticeClose);
      await tester.pumpAndSettle();
      expect(find.text(searchLimitNote), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('search-limit-notice')),
        findsNothing,
      );

      // ③ 再截断一次，这次用搜索框的「清除」——提示也要一起消失。
      await tester.enterText(
        find.byKey(const ValueKey<String>('inbox-search-box')),
        '夜景 ',
      );
      await tester.pumpAndSettle();
      expect(find.text(searchLimitNote), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('inbox-search-clear')),
      );
      await tester.pumpAndSettle();
      expect(find.text(searchLimitNote), findsNothing);
      // 清除后关键词也没了（两条状态一起回到初始）。
      expect(
        find.byKey(const ValueKey<String>('search-limit-notice')),
        findsNothing,
      );
    });
  });
}

/// 不打网络的客户端替身。
