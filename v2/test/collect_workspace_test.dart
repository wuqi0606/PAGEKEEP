import 'package:flutter_test/flutter_test.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';

import 'package:bookmarkhub_android/domain/content/content_document.dart';
import 'package:bookmarkhub_android/data/content/zhihu_content.dart';
import 'package:bookmarkhub_android/features/reader/zhihu_reader_page.dart';
import 'package:bookmarkhub_android/features/inbox/detail_strings.dart';
import 'package:bookmarkhub_android/features/inbox/entry_detail_page.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit_repository.dart';
import 'package:bookmarkhub_android/features/inbox/collect_home_page.dart';

FavEntry _entry(
  String id,
  String title, {
  String platform = 'B站',
  String platformKey = 'bilibili',
  String contentType = 'video',
  String rowId = '',
  String sourceFolderId = '',
  String sourceFolderName = '',
}) => FavEntry(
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
  }) async => const SaveUnitsResult.lockChanged();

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
    FluentApp(
      theme: buildFluentLightTheme(),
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
  testWidgets('点击条目整页进入阅读/详情，返回后可打开另一条', (WidgetTester tester) async {
    final List<FavEntry> entries = <FavEntry>[
      _entry('e1', '第一条视频', rowId: 'r1'),
      _entry('e2', '第二条视频', rowId: 'r2'),
    ];
    await _pumpWorkspace(tester, entries: entries);

    await tester.tap(find.byKey(const ValueKey<String>('entry-card-e1')));
    await tester.pumpAndSettle();
    expect(find.byType(EntryDetailPage), findsOneWidget);
    expect(find.text('第一条视频'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey<String>('app-bar-back')));
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    expect(find.byType(EntryDetailPage), findsNothing);

    await tester.tap(find.byKey(const ValueKey<String>('entry-card-e2')));
    await tester.pumpAndSettle();
    final EntryDetailPage detail = tester.widget<EntryDetailPage>(
      find.byType(EntryDetailPage),
    );
    expect(detail.entry.title, '第二条视频');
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

    final ZhihuReaderPage reader = tester.widget<ZhihuReaderPage>(
      find.byType(ZhihuReaderPage),
    );
    expect(reader.syncUnits, hasLength(1));
    expect(find.text(emptySyncUnitsTitle), findsNothing);
    expect(find.text('小黑盒收藏'), findsOneWidget);
    expect(find.text('2 条'), findsOneWidget);
    expect(find.text('小黑盒 · 全部收藏 · 2 条'), findsNothing);
    expect(find.text('知乎收藏'), findsNothing);
  });

  testWidgets('知乎阅读页全屏接管并按条目更新正文', (WidgetTester tester) async {
    final List<FavEntry> entries = <FavEntry>[
      _entry(
        '101',
        '第一条知乎',
        platform: '知乎',
        platformKey: 'zhihu',
        contentType: 'answer',
        rowId: 'z1',
      ),
      _entry(
        '202',
        '第二条知乎',
        platform: '知乎',
        platformKey: 'zhihu',
        contentType: 'answer',
        rowId: 'z2',
      ),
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

    final double readerWidth = tester
        .getSize(find.byType(ZhihuReaderPage))
        .width;
    expect(readerWidth, 1440);

    await tester.tap(find.byKey(const ValueKey<String>('app-bar-back')));
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('entry-card-202')));
    await tester.pumpAndSettle();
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

    Widget host(FavEntry entry) => FluentApp(
      theme: buildFluentLightTheme(),
      home: ZhihuReaderPage(entry: entry, contentSource: source),
    );

    await tester.pumpWidget(
      host(
        _entry(
          '101',
          '第一条知乎',
          platform: '知乎',
          platformKey: 'zhihu',
          contentType: 'answer',
          rowId: 'z1',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('第一条的回答正文'), findsOneWidget);

    await tester.pumpWidget(
      host(
        _entry(
          '202',
          '第二条知乎',
          platform: '知乎',
          platformKey: 'zhihu',
          contentType: 'answer',
          rowId: 'z2',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('第二条的回答正文'), findsOneWidget);
    expect(find.text('第一条的回答正文'), findsNothing);
    expect(source.fetched, <String>['101', '202']);
  });
}
