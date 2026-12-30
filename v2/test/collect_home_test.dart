import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:bookmarkhub_android/api.dart';
import 'package:bookmarkhub_android/link_add.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/item_detail.dart';
import 'package:bookmarkhub_android/ui.dart';

FavEntry _entry(
  String id,
  String title, {
  String summary = '',
  String author = '',
  String folder = '',
  DateTime? at,
  String? cover,
  bool available = true,
}) {
  return FavEntry(
    id: id,
    title: title,
    platform: 'B站',
    summary: summary,
    authorName: author,
    sourceFolderName: folder,
    collectedAt: at,
    coverUrl: cover,
    available: available,
  );
}

Future<void> _pump(
  WidgetTester tester,
  Future<List<FavEntry>> Function() loader, {
  bool settle = true,
  Size size = const Size(800, 600),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(useMaterial3: true),
      home: CollectHomePage(client: ApiClient(), loadEntries: loader),
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

class _FakeApiClient extends ApiClient {
  _FakeApiClient(this.entries);

  final List<FavEntry> entries;

  @override
  Future<List<FavEntry>> favoriteEntries() async => entries;
}

void main() {
  testWidgets('默认路径：不注入加载器时走 ApiClient.favoriteEntries',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: CollectHomePage(
          client: _FakeApiClient(<FavEntry>[_entry('e1', '默认路径条目')]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('默认路径条目'), findsOneWidget);
  });

  testWidgets('加载中显示进度，完成后按统一字段展示，缺字段有降级', (WidgetTester tester) async {
    final Completer<List<FavEntry>> completer = Completer<List<FavEntry>>();
    await _pump(tester, () => completer.future, settle: false);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    completer.complete(<FavEntry>[
      _entry('e1', '带封面的条目', folder: '学习', at: DateTime(2026, 12, 1, 9, 30)),
      _entry('e2', ''),
    ]);
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('带封面的条目'), findsOneWidget);
    expect(find.text('B站 · 学习 · 2026-12-01 09:30'), findsOneWidget);
    // 缺标题、缺来源夹、缺时间的降级显示，不报错、不空行。
    // 占位文案本轮统一为「（无标题）」（#232 把旧的「未命名内容」改掉）。
    expect(find.text(itemPlaceholderTitle), findsOneWidget);
    expect(find.text('B站 · 未分类 · 时间未知'), findsOneWidget);
    // 无缩略图用占位块。
    expect(find.byIcon(Icons.image), findsNWidgets(2));
  });

  testWidgets('加载失败显示重试，点重试后恢复', (WidgetTester tester) async {
    int calls = 0;
    await _pump(tester, () async {
      calls++;
      if (calls == 1) throw Exception('boom');
      return <FavEntry>[_entry('e1', '恢复后的条目', folder: '默认夹')];
    });

    expect(find.text('加载失败，请重试'), findsOneWidget);
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('恢复后的条目'), findsOneWidget);
  });

  testWidgets('空态显示标题、说明与主按钮', (WidgetTester tester) async {
    await _pump(tester, () async => <FavEntry>[]);

    expect(find.text('还没有收藏'), findsOneWidget);
    expect(find.text('去同步单元添加收藏夹，把各平台的收藏汇总到这里。'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '立即同步'), findsOneWidget);
  });

  testWidgets('搜索四类各命中一次：名称 / 正文 / 作者 / 来源夹', (WidgetTester tester) async {
    final List<FavEntry> entries = <FavEntry>[
      _entry('e1', '深度学习教程', summary: '基础篇', author: '甲', folder: '夹A'),
      _entry('e2', '条目二', summary: '神经网络入门', author: '乙', folder: '夹B'),
      _entry('e3', '条目三', summary: '丙篇', author: '伽马作者', folder: '夹C'),
      _entry('e4', '条目四', summary: '丁篇', author: '丁', folder: '特殊来源夹'),
    ];
    await _pump(tester, () async => entries);

    Future<void> search(
        String keyword, String matched, List<String> others) async {
      await tester.enterText(find.byType(TextField), keyword);
      await tester.pumpAndSettle();
      expect(find.text(matched), findsOneWidget);
      for (final String other in others) {
        expect(find.text(other), findsNothing);
      }
    }

    await search('深度学习', '深度学习教程', <String>['条目二', '条目三', '条目四']);
    await search('神经网络', '条目二', <String>['深度学习教程', '条目三', '条目四']);
    await search('伽马作者', '条目三', <String>['深度学习教程', '条目二', '条目四']);
    await search('特殊来源夹', '条目四', <String>['深度学习教程', '条目二', '条目三']);
  });

  testWidgets('搜索无结果时给出提示', (WidgetTester tester) async {
    await _pump(tester, () async => <FavEntry>[_entry('e1', '条目一')]);
    await tester.enterText(find.byType(TextField), '不存在');
    await tester.pumpAndSettle();
    expect(find.text('没有找到匹配的条目'), findsOneWidget);
  });

  testWidgets('同步横幅：显示上次同步时间，点击后进入同步中并刷新列表', (WidgetTester tester) async {
    int calls = 0;
    final List<Completer<List<FavEntry>>> holds = <Completer<List<FavEntry>>>[];
    await _pump(tester, () {
      calls++;
      if (calls == 1) {
        return Future<List<FavEntry>>.value(
          <FavEntry>[_entry('e1', '条目一', folder: '夹A')],
        );
      }
      final Completer<List<FavEntry>> completer = Completer<List<FavEntry>>();
      holds.add(completer);
      return completer.future;
    });

    expect(find.textContaining('上次同步：'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('sync-banner')));
    await tester.pump();
    expect(find.text('正在同步…'), findsOneWidget);

    holds.single.complete(<FavEntry>[
      _entry('e1', '条目一', folder: '夹A'),
      _entry('e2', '条目二', folder: '夹B'),
    ]);
    await tester.pumpAndSettle();

    expect(find.text('正在同步…'), findsNothing);
    expect(find.textContaining('上次同步：'), findsOneWidget);
    expect(find.text('条目二'), findsOneWidget);
  });

  testWidgets('同步失败：横幅显示失败态，列表仍保留', (WidgetTester tester) async {
    int calls = 0;
    await _pump(tester, () async {
      calls++;
      if (calls == 1) return <FavEntry>[_entry('e1', '条目一', folder: '夹A')];
      throw Exception('sync boom');
    });

    await tester.tap(find.byKey(const ValueKey<String>('sync-banner')));
    await tester.pumpAndSettle();

    expect(find.text('上次同步失败，点击重试'), findsOneWidget);
    expect(find.text('条目一'), findsOneWidget);
  });

  testWidgets('平台筛选：可切单一平台、回到全部，并与关键词共同过滤',
      (WidgetTester tester) async {
    final List<FavEntry> entries = <FavEntry>[
      const FavEntry(
        id: 'b1',
        title: 'B站条目',
        platform: 'B站',
        platformKey: 'bilibili',
      ),
      const FavEntry(
        id: 'z1',
        title: '知乎条目',
        platform: '知乎',
        platformKey: 'zhihu',
      ),
      const FavEntry(
        id: 'x1',
        title: '小黑盒条目',
        platform: '小黑盒',
        platformKey: 'xiaoheihe',
      ),
    ];
    await _pump(tester, () async => entries);

    expect(find.byKey(const ValueKey<String>('platform-filter-all')),
        findsOneWidget);
    expect(find.text('共 3 条收藏'), findsOneWidget);

    await tester.tap(
        find.byKey(const ValueKey<String>('platform-filter-xiaoheihe')));
    await tester.pumpAndSettle();
    expect(find.text('小黑盒条目'), findsOneWidget);
    expect(find.text('知乎条目'), findsNothing);
    expect(find.text('B站条目'), findsNothing);
    expect(find.text('1 / 3 条收藏'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '不存在');
    await tester.pumpAndSettle();
    expect(find.text('小黑盒条目'), findsNothing);
    expect(find.text('没有找到匹配的条目'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    await tester.tap(
        find.byKey(const ValueKey<String>('platform-filter-all')));
    await tester.pumpAndSettle();
    expect(find.text('B站条目'), findsOneWidget);
    expect(find.text('知乎条目'), findsOneWidget);
    expect(find.text('小黑盒条目'), findsOneWidget);
    expect(find.text('共 3 条收藏'), findsOneWidget);
  });

  testWidgets('卡片/表格切换后，选中项与滚动位置保留', (WidgetTester tester) async {
    final List<FavEntry> entries = List<FavEntry>.generate(
      8,
      (int i) => _entry(
        'e$i',
        '条目$i',
        folder: '夹$i',
        at: DateTime(2026, 12, 1, 9, i),
      ),
    );
    await _pump(tester, () async => entries, size: const Size(800, 450));

    await tester.tap(find.byKey(const ValueKey<String>('entry-card-e2')));
    await tester.pumpAndSettle();
    // 点击卡片进入详情页（重构后：卡片即入口）。
    expect(find.byType(EntryDetailPage), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_circle), findsOneWidget);

    final Finder cardScrollable = find.descendant(
      of: find.byKey(const ValueKey<String>('entry-card-list')),
      matching: find.byType(Scrollable),
    );
    await tester.drag(find.byKey(const ValueKey<String>('entry-card-list')),
        const Offset(0, -150));
    await tester.pumpAndSettle();
    final double cardOffset =
        tester.state<ScrollableState>(cardScrollable).position.pixels;
    expect(cardOffset, greaterThan(0));

    await tester.tap(find.text('表格'));
    await tester.pumpAndSettle();
    expect(
        find.byKey(const ValueKey<String>('entry-table-list')), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);

    await tester.drag(find.byKey(const ValueKey<String>('entry-table-list')),
        const Offset(0, -80));
    await tester.pumpAndSettle();

    await tester.tap(find.text('卡片'));
    await tester.pumpAndSettle();
    expect(
        find.byKey(const ValueKey<String>('entry-card-list')), findsOneWidget);
    final double restored =
        tester.state<ScrollableState>(cardScrollable).position.pixels;
    expect(restored, closeTo(cardOffset, 0.1));
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });
}
