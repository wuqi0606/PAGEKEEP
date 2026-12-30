import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:bookmarkhub_android/domain/content/content_document.dart';
import 'package:bookmarkhub_android/data/content/zhihu_content.dart';
import 'package:bookmarkhub_android/features/reader/zhihu_reader_page.dart';
import 'package:bookmarkhub_android/features/inbox/detail_strings.dart';
import 'package:bookmarkhub_android/features/inbox/entry_detail_page.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit_repository.dart';
import 'package:bookmarkhub_android/features/inbox/collect_home_page.dart';
import 'package:bookmarkhub_android/ui/widgets/cmp.dart';

FavEntry _entry(String id, String title,
        {String platform = 'B站',
        String platformKey = 'bilibili',
        String contentType = 'video',
        String rowId = '',
        String sourceFolderId = '',
        String sourceFolderName = ''}) =>
    FavEntry(
      rowId: rowId,
      id: id,
      title: title,
      platform: platform,
      platformKey: platformKey,
      contentType: contentType,
      sourceFolderId: sourceFolderId,
      sourceFolderName: sourceFolderName,
      url: 'https://www.zhihu.com/question/$id/answer/$id',
      questionId: id,
    );

class _FakeSyncRepository implements SyncUnitRepository {
  _FakeSyncRepository(this.units);

  final List<SyncUnit> units;

  @override
  int get version => 1;

  @override
  Future<List<SyncUnit>> loadUnits() async => units;

  @override
  Future<FolderLoadResult> loadFolders(SyncPlatform platform) async =>
      const FolderLoadResult.failed(FolderLoadFailure.network);

  @override
  Future<SaveUnitsResult> saveUnits(
    List<UnitDraft> drafts, {
    required int expectedVersion,
  }) async =>
      const SaveUnitsResult.lockChanged();

  @override
  Future<void> deleteUnit(String unitId) async {}

  @override
  Future<SyncUnit> renameUnit(String unitId, String name) async => units.first;

  @override
  Future<SyncUnit> syncUnit(SyncUnit unit) async => unit;
}

ContentDocument _doc(String title, String paragraph) => ContentDocument(
      platform: 'zhihu',
      contentType: 'answer',
      title: title,
      blocks: <ContentBlock>[
        ParagraphBlock(<ContentSpan>[ContentSpan(text: paragraph)]),
      ],
      sourceUrl: 'https://www.zhihu.com/question/1/answer/1',
    );

class _MapSource implements ZhihuContentSource {
  _MapSource(this.docs);
  final Map<String, ContentDocument> docs;
  final List<String> fetched = <String>[];

  @override
  Future<ContentDocument?> cached(String itemId) async => null;

  @override
  Future<ContentDocument> fetch(ZhihuContentTarget target) async {
    fetched.add(target.nativeId);
    return docs[target.nativeId]!;
  }
}

Future<void> _pumpWorkspace(
  WidgetTester tester, {
  required List<FavEntry> entries,
  ZhihuContentSource? source,
  SyncUnitRepository? syncRepository,
}) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(useMaterial3: true, brightness: Brightness.light),
      home: CollectHomePage(
        loadEntries: () async => entries,
        syncRepository: syncRepository,
        zhihuContentSource: source,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('宽屏阅读工作区：选中、切换另一条、关闭取消选中', (WidgetTester tester) async {
    final List<FavEntry> entries = <FavEntry>[
      _entry('e1', '第一条视频', rowId: 'r1'),
      _entry('e2', '第二条视频', rowId: 'r2'),
    ];
    await _pumpWorkspace(tester, entries: entries);

    expect(find.byType(CmpEmptyState), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('entry-card-e1')));
    await tester.pumpAndSettle();
    expect(find.byType(EntryDetailPage), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('reader-close-button')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('entry-card-e2')));
    await tester.pumpAndSettle();
    final EntryDetailPage detail =
        tester.widget<EntryDetailPage>(find.byType(EntryDetailPage));
    expect(detail.entry.title, '第二条视频');

    await tester.tap(find.byKey(const ValueKey<String>('reader-close-button')));
    await tester.pumpAndSettle();
    expect(find.byType(EntryDetailPage), findsNothing);
    expect(find.byType(CmpEmptyState), findsOneWidget);
  });

  testWidgets('详情页展示与条目匹配的真实同步单元，而非空态提示', (WidgetTester tester) async {
    final _FakeSyncRepository repo = _FakeSyncRepository(<SyncUnit>[
      const SyncUnit(
        id: 'u-xhh',
        platform: SyncPlatform.xiaoheihe,
        folderId: 'all',
        folderName: '全部收藏',
        name: '小黑盒收藏',
        itemCount: 2,
      ),
      const SyncUnit(
        id: 'u-zhihu',
        platform: SyncPlatform.zhihu,
        folderId: 'all',
        folderName: '全部收藏',
        name: '知乎收藏',
        itemCount: 5,
      ),
    ]);
    final List<FavEntry> entries = <FavEntry>[
      _entry(
        'x1',
        '小黑盒条目',
        platform: '小黑盒',
        platformKey: 'xiaoheihe',
        contentType: 'link',
        sourceFolderId: 'all',
        sourceFolderName: '全部收藏',
      ),
    ];
    await _pumpWorkspace(tester, entries: entries, syncRepository: repo);

    await tester.tap(find.byKey(const ValueKey<String>('entry-card-x1')));
    await tester.pumpAndSettle();

    final ZhihuReaderPage reader =
        tester.widget<ZhihuReaderPage>(find.byType(ZhihuReaderPage));
    expect(reader.syncUnits, hasLength(1));
    expect(find.text(emptySyncUnitsTitle), findsNothing);
    expect(find.text('小黑盒收藏'), findsOneWidget);
    expect(find.text('小黑盒 · 全部收藏 · 2 条'), findsOneWidget);
    expect(find.text('知乎收藏'), findsNothing);
  });

  testWidgets('宽屏知乎阅读区：切换条目正文随之更新，且阅读区宽于列表栏',
      (WidgetTester tester) async {
    final List<FavEntry> entries = <FavEntry>[
      _entry('101', '第一条知乎', platform: '知乎', platformKey: 'zhihu', contentType: 'answer', rowId: 'z1'),
      _entry('202', '第二条知乎', platform: '知乎', platformKey: 'zhihu', contentType: 'answer', rowId: 'z2'),
    ];
    final _MapSource source = _MapSource(<String, ContentDocument>{
      '101': _doc('第一条问题标题', '第一条的回答正文'),
      '202': _doc('第二条问题标题', '第二条的回答正文'),
    });
    await _pumpWorkspace(tester, entries: entries, source: source);

    await tester.tap(find.byKey(const ValueKey<String>('entry-card-101')));
    await tester.pumpAndSettle();
    expect(find.text('第一条问题标题'), findsWidgets);
    expect(find.text('第一条的回答正文'), findsOneWidget);

    final double readerWidth =
        tester.getSize(find.byType(ZhihuReaderPage)).width;
    expect(readerWidth, greaterThan(700));

    await tester.tap(find.byKey(const ValueKey<String>('entry-card-202')));
    await tester.pumpAndSettle();
    expect(find.text('第二条的问题标题'), findsNothing);
    expect(find.text('第二条问题标题'), findsWidgets);
    expect(find.text('第二条的回答正文'), findsOneWidget);
    expect(find.text('第一条的回答正文'), findsNothing);
    expect(source.fetched, <String>['101', '202']);
  });

  testWidgets('知乎阅读页复用同一 State 时随条目变化重置正文', (WidgetTester tester) async {
    final _MapSource source = _MapSource(<String, ContentDocument>{
      '101': _doc('第一条问题标题', '第一条的回答正文'),
      '202': _doc('第二条问题标题', '第二条的回答正文'),
    });
    tester.view.physicalSize = const Size(900, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    Widget host(FavEntry entry) => MaterialApp(
          theme: ThemeData(useMaterial3: true, brightness: Brightness.light),
          home: ZhihuReaderPage(entry: entry, contentSource: source),
        );

    await tester.pumpWidget(host(_entry('101', '第一条知乎', platform: '知乎', platformKey: 'zhihu', contentType: 'answer', rowId: 'z1')));
    await tester.pumpAndSettle();
    expect(find.text('第一条的回答正文'), findsOneWidget);

    await tester.pumpWidget(host(_entry('202', '第二条知乎', platform: '知乎', platformKey: 'zhihu', contentType: 'answer', rowId: 'z2')));
    await tester.pumpAndSettle();
    expect(find.text('第二条的回答正文'), findsOneWidget);
    expect(find.text('第一条的回答正文'), findsNothing);
    expect(source.fetched, <String>['101', '202']);
  });
}

