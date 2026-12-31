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
import 'package:bookmarkhub_android/data/db/link_add_repository.dart';
import 'package:bookmarkhub_android/features/inbox/entry_detail_page.dart';
import 'package:bookmarkhub_android/features/inbox/link_add_strings.dart';
import 'package:bookmarkhub_android/domain/link_add/link_add_url_utils.dart';
import 'package:bookmarkhub_android/domain/link_add/link_add_models.dart';
import 'package:bookmarkhub_android/domain/link_add/link_add_service.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/features/inbox/collect_home_page.dart';

Future<AppDatabase> _openDb() async {
  sqfliteFfiInit();
  final Directory dir = await Directory.systemTemp.createTemp('bh_link_add');
  return openLibraryWithBackup(
    p.join(dir.path, 'library.db'),
    factory: databaseFactoryFfi,
  );
}

void main() {
  group('链接提取与规范化（#199 §2 / §5.1）', () {
    test('从分享文本里取第一个链接：中文标点断点 + 末尾半角标点清理', () {
      expect(
        extractFirstUrl(
          '【4K】城市夜景延时摄影合集｜光影研究所 https://b23.tv/AbCdEf 复制此链接，打开【B站】App查看',
        ),
        'https://b23.tv/AbCdEf',
      );
      // 末尾的句号不是链接的一部分。
      expect(
        extractFirstUrl('看看这个 https://example.com/post。'),
        'https://example.com/post',
      );
      // 一段文字里多个链接只取第一个。
      expect(
        extractFirstUrl(
          '第一个 https://a.example.com/x 第二个 https://b.example.com/y',
        ),
        'https://a.example.com/x',
      );
      // 没有链接。
      expect(extractFirstUrl('复制口令¥abc¥打开App查看'), isNull);
    });

    test('规范化八步：去 www./锚点/追踪参数，参数按名升序', () {
      expect(
        normalizeUrl(
          'HTTPS://WWW.Example.com/post?id=42&utm_source=share&z=1&a=2#section2',
        ),
        'https://example.com/post?a=2&id=42&z=1',
      );
      // 路径末尾多余的斜杠去掉。
      expect(
        normalizeUrl('https://example.com/post/'),
        'https://example.com/post',
      );
    });

    test('SHA-1 对得上标准向量（书签 nativeId 用它）', () {
      expect(sha1Hex('abc'), 'a9993e364706816aba3e25717850c26c9cd0d89d');
      expect(sha1Hex(''), 'da39a3ee5e6b4b0d3255bfef95601890afd80709');
    });
  });

  group('平台识别（#199 §3.1）', () {
    test('五家按域名与路径取 id；认不出按 browser + URL 哈希', () {
      expect(
        detectPlatform('https://www.bilibili.com/video/BV1GJ411x7h7').platform,
        'bilibili',
      );
      expect(
        detectPlatform('https://www.bilibili.com/video/BV1GJ411x7h7').nativeId,
        'BV1GJ411x7h7',
      );
      expect(
        detectPlatform('https://www.zhihu.com/question/1/answer/2').nativeId,
        '2',
      );
      expect(
        detectPlatform('https://www.xiaohongshu.com/explore/65f0a1b2').nativeId,
        '65f0a1b2',
      );
      expect(
        detectPlatform('https://www.xiaoheihe.cn/app/link/12345').nativeId,
        '12345',
      );
      expect(
        detectPlatform('https://tieba.baidu.com/p/778899').nativeId,
        '778899',
      );
      final LinkPlatformMatch other = detectPlatform(
        'https://example.com/post?id=42',
      );
      expect(other.platform, 'browser');
      expect(
        other.nativeId,
        sha1Hex('https://example.com/post?id=42').substring(0, 16),
      );
    });

    test('识别结果用户可以改平台，改了按那个平台的 id 规则重算', () async {
      final AppDatabase db = await _openDb();
      final LinkAddService service = LinkAddService(
        SqliteLinkAddRepository(db),
      );
      final LinkAddDraft? draft = service.parse(
        '这个网站的教程写得不错 https://example.com/post?id=42',
      );
      expect(draft, isNotNull);
      expect(draft!.platform, 'browser');
      expect(draft.recognized, isFalse);

      // 用户改说「其实这是小红书的」→ 按小红书的 id 规则重算。
      final LinkAddDraft changed = LinkAddDraft(
        rawUrl: draft.rawUrl,
        url: draft.url,
        platform: 'xiaohongshu',
        nativeId: nativeIdForPlatform(draft.url, 'xiaohongshu'),
      );
      expect(changed.platform, 'xiaohongshu');
      expect(changed.contentKey, 'xiaohongshu:${changed.nativeId}');
      await db.close();
    });

    test('换平台后按**新平台**的 id 规则重算，不留旧平台的 id', () {
      // 场景一：粘的是 B站链接、改成知乎 → 不能再是那个 BV 号。
      const String biliUrl = 'https://www.bilibili.com/video/BV1GJ411x7h7';
      final String zhihuId = nativeIdForPlatform(biliUrl, platformZhihu);
      expect(zhihuId, isNot('BV1GJ411x7h7'));
      // 知乎的路径形状（answer/{id} 或 p/{id}）对不上 → 按 #199 兜底用 URL 哈希。
      expect(zhihuId, sha1Hex(biliUrl).substring(0, 16));

      // 场景二：粘的是浏览器链接、改成小红书 → 按小红书的路径形状取，不是 URL 哈希。
      const String xhsShape = 'https://example.com/explore/65f0a1b2';
      expect(nativeIdForPlatform(xhsShape, 'xiaohongshu'), '65f0a1b2');
      expect(nativeIdForPlatform(xhsShape, 'browser'), isNot('65f0a1b2'));
      expect(
        nativeIdForPlatform(xhsShape, 'browser'),
        sha1Hex(xhsShape).substring(0, 16),
      );

      // 场景三：贴吧的 p/{tid} 形状。
      expect(
        nativeIdForPlatform('https://example.com/p/778899', 'tieba'),
        '778899',
      );
    });
  });

  group('去重（#199 §5.2）', () {
    test('同一条链接再添加一次：不重复插入，给「已收藏」提示', () async {
      final AppDatabase db = await _openDb();
      final SqliteLinkAddRepository repository = SqliteLinkAddRepository(db);
      final LinkAddService service = LinkAddService(repository);

      final LinkAddDraft? draft = service.parse(
        '教程写得不错 https://www.bilibili.com/video/BV1GJ411x7h7',
      );
      expect(draft, isNotNull);
      final LinkAddOutcome first = await service.add(draft!);
      expect(first.duplicate, isFalse);
      expect(first.entry, isNotNull);

      final LinkAddOutcome second = await service.add(draft);
      expect(second.duplicate, isTrue);
      expect(second.existing, isNotNull);

      // 库里仍然只有一条。
      final List<Map<String, Object?>> rows = await db.query('items');
      expect(rows, hasLength(1));
      await db.close();
    });
  });

  group('标题降级（#199 §4.1）', () {
    test('分享文本里链接前的文字当标题候选，并标「标题待补」', () async {
      final AppDatabase db = await _openDb();
      final LinkAddService service = LinkAddService(
        SqliteLinkAddRepository(db),
      );
      final LinkAddDraft? draft = service.parse(
        '【4K】城市夜景延时摄影合集｜光影研究所 https://www.bilibili.com/video/BV1GJ411x7h7 复制此链接',
      );
      expect(draft!.title, '【4K】城市夜景延时摄影合集');
      expect(draft.titleIsGuess, isTrue);

      final LinkAddOutcome outcome = await service.add(draft);
      final Map<String, Object?> row = (await db.query('items')).first;
      // 猜来的标题照样标「标题待补」（extra.titleMissing）。
      expect(row['title'], '【4K】城市夜景延时摄影合集');
      expect(row['extra'], contains('titleMissing'));
      expect(outcome.entry!.title, '【4K】城市夜景延时摄影合集');
      await db.close();
    });

    test('没有标题候选时用占位「（无标题）」，链接本身不丢', () async {
      final AppDatabase db = await _openDb();
      final LinkAddService service = LinkAddService(
        SqliteLinkAddRepository(db),
      );
      final LinkAddDraft? draft = service.parse(
        'https://example.com/post?id=42',
      );
      expect(draft!.title, isNull);

      await service.add(draft);
      final Map<String, Object?> row = (await db.query('items')).first;
      expect(row['title'], '（无标题）');
      expect(row['url'], 'https://example.com/post?id=42');
      expect(row['jumpUrl'], row['url']);
      await db.close();
    });
  });

  group('入库可见（#199 §4.4）', () {
    test('写进真实库后收藏箱立刻能看到，字段按 #199 §4.4', () async {
      final AppDatabase db = await _openDb();
      final SqliteLinkAddRepository repository = SqliteLinkAddRepository(db);
      final LinkAddService service = LinkAddService(repository);

      final LinkAddDraft? draft = service.parse(
        '笔记 https://www.bilibili.com/video/BV1GJ411x7h7',
      );
      await service.add(draft!);

      final Map<String, Object?> row = (await db.query('items')).first;
      expect(row['id'], 'bilibili:BV1GJ411x7h7:bookmark');
      expect(row['contentKey'], 'bilibili:BV1GJ411x7h7');
      expect(row['sourceType'], 'bookmark');
      // 用户没说收藏时间，不编一个。
      expect(row['collectedAt'], isNull);
      expect(row['timeConfidence'], 'unknown');
      // 平台侧状态未验证，不假设「已收藏」。
      expect(row['favoriteState'], 'unknown');
      expect(row['likeState'], 'unknown');
      expect(row['tags'], '[]');
      expect(row['note'], isNull);

      // 批次 kind=manual。
      final List<Map<String, Object?>> batches = await db.query(
        'import_batches',
      );
      expect(batches, hasLength(1));
      expect(batches.single['kind'], 'manual');
      expect(batches.single['added'], 1);

      // 收藏箱读得到这条。
      final List<FavEntry> entries = await SqliteItemRepository(db).loadAll();
      expect(entries, hasLength(1));
      expect(entries.single.id, 'BV1GJ411x7h7');
      expect(entries.single.platform, 'B站');
      await db.close();
    });

    testWidgets('去重命中：提示 + 可点的「去看看」，点了能打开那条已有条目、条目数不变', (
      WidgetTester tester,
    ) async {
      // 组件测试里不碰真实数据库（真实 I/O 在假时钟里不会完成，会拖死 pumpAndSettle）；
      // 「写进真实库」由上面那条非组件测试覆盖。
      final _MemoryLinkAddRepository repository = _MemoryLinkAddRepository();
      final LinkAddService service = LinkAddService(repository);

      // 先加一条。
      final LinkAddDraft? first = service.parse(
        '教程 https://www.bilibili.com/video/BV1GJ411x7h7',
      );
      await service.add(first!);
      expect(repository.entries, hasLength(1));

      tester.view.physicalSize = const Size(900, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        FluentApp(
          theme: buildFluentLightTheme(),
          home: CollectHomePage(
            loadEntries: () async => repository.entries,
            linkAddRepository: repository,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('add-link-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(ContentDialog),
          matching: find.byType(TextBox),
        ),
        '同一个视频 https://www.bilibili.com/video/BV1GJ411x7h7',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('add-link-confirm')));
      await tester.pumpAndSettle();

      // 提示 + 一条可点的出路。
      expect(find.text(linkAddDuplicate), findsOneWidget);
      expect(find.text(linkAddGoExisting), findsOneWidget);

      await tester.tap(find.text(linkAddGoExisting));
      await tester.pumpAndSettle();

      // 点它打开了那条已有条目的详情页（详情页里标题出现两处：标题行与字段行）。
      expect(find.byType(EntryDetailPage), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(EntryDetailPage),
          matching: find.text('教程'),
        ),
        findsWidgets,
      );
      // 条目数不变（没有新建第二条）。
      expect(repository.entries, hasLength(1));
    });

    testWidgets('收藏箱有「添加链接」入口，添加后列表立刻出现这条', (WidgetTester tester) async {
      // 组件测试里不碰真实数据库（真实库那条在上面已覆盖）：
      // 真实 I/O 在 widget 测试的假时钟里不会完成，会把 pumpAndSettle 拖死。
      final _MemoryLinkAddRepository repository = _MemoryLinkAddRepository();

      tester.view.physicalSize = const Size(900, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        FluentApp(
          theme: buildFluentLightTheme(),
          home: CollectHomePage(
            loadEntries: () async => repository.entries,
            linkAddRepository: repository,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('add-link-button')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey<String>('add-link-button')));
      await tester.pumpAndSettle();
      // 粘贴输入区打开了（占位文案出现）。
      expect(find.text(linkAddPlaceholder), findsOneWidget);

      await tester.enterText(
        find.descendant(
          of: find.byType(ContentDialog),
          matching: find.byType(TextBox),
        ),
        '教程 https://www.bilibili.com/video/BV1GJ411x7h7',
      );
      await tester.pumpAndSettle();
      // 识别结果给了，用户可以改平台。
      expect(find.text('已识别为 B站'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('add-link-confirm')));
      await tester.pumpAndSettle();

      // 收藏箱立刻能看到这条。
      expect(find.text('教程'), findsOneWidget);
      expect(find.textContaining('B站 ·'), findsOneWidget);
    });
  });
}

/// 内存版的手动添加存储（组件测试用，避免真实 I/O）。
class _MemoryLinkAddRepository implements LinkAddRepository {
  final List<FavEntry> entries = <FavEntry>[];

  @override
  Future<FavEntry?> findByContentKey(String contentKey) async {
    for (final FavEntry entry in entries) {
      if (entry.id == contentKey.split(':').last) return entry;
    }
    return null;
  }

  @override
  Future<FavEntry?> findByUrl(String url) async => null;

  @override
  Future<FavEntry> insertBookmark(LinkAddDraft draft) async {
    final FavEntry entry = FavEntry(
      id: draft.nativeId,
      title: draft.title ?? '（无标题）',
      platform: platformLabel(draft.platform),
      sourceFolderName: '',
    );
    entries.add(entry);
    return entry;
  }
}
