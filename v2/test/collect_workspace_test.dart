import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:bookmarkhub_android/api.dart';
import 'package:bookmarkhub_android/content/document.dart';
import 'package:bookmarkhub_android/content/zhihu_content.dart';
import 'package:bookmarkhub_android/features/reader/zhihu_reader_page.dart';
import 'package:bookmarkhub_android/item_detail.dart';
import 'package:bookmarkhub_android/models.dart';
import 'package:bookmarkhub_android/ui.dart';
import 'package:bookmarkhub_android/ui/widgets/cmp.dart';

FavEntry _entry(String id, String title,
        {String platform = 'B站',
        String platformKey = 'bilibili',
        String contentType = 'video',
        String rowId = ''}) =>
    FavEntry(
      rowId: rowId,
      id: id,
      title: title,
      platform: platform,
      platformKey: platformKey,
      contentType: contentType,
      url: 'https://www.zhihu.com/question/$id/answer/$id',
      questionId: id,
    );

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
}) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(useMaterial3: true, brightness: Brightness.light),
      home: CollectHomePage(
        client: ApiClient(),
        loadEntries: () async => entries,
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

