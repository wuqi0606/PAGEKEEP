import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fluent_ui/fluent_ui.dart' as f;
import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';

import 'package:bookmarkhub_android/features/inbox/link_add_strings.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/features/inbox/entry_detail_page.dart';
import 'package:bookmarkhub_android/features/inbox/collect_home_page.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_icons.dart';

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
  Size size = const Size(1000, 700),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    FluentApp(
      theme: buildFluentLightTheme(),
      home: CollectHomePage(loadEntries: loader),
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

void main() {
  testWidgets('加载器由组合根注入：直接展示加载结果', (WidgetTester tester) async {
    await _pump(tester, () async => <FavEntry>[_entry('e1', '默认路径条目')]);
    expect(find.text('默认路径条目'), findsOneWidget);
  });

  testWidgets('外部刷新信号触发重新加载并更新列表', (WidgetTester tester) async {
    int calls = 0;
    final ValueNotifier<int> tick = ValueNotifier<int>(0);
    addTearDown(tick.dispose);
    await tester.pumpWidget(
      FluentApp(
        theme: buildFluentLightTheme(),
        home: CollectHomePage(
          refreshSignal: tick,
          loadEntries: () async {
            calls++;
            return <FavEntry>[_entry('e$calls', '第 $calls 次同步')];
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('第 1 次同步'), findsOneWidget);

    tick.value++;
    await tester.pumpAndSettle();
    expect(find.text('第 2 次同步'), findsOneWidget);
  });

  testWidgets('加载中显示进度，完成后按简洁收藏流展示，缺字段有降级', (WidgetTester tester) async {
    final Completer<List<FavEntry>> completer = Completer<List<FavEntry>>();
    await _pump(tester, () => completer.future, settle: false);

    expect(find.byType(f.ProgressRing), findsOneWidget);

    completer.complete(<FavEntry>[
      _entry('e1', '带封面的条目', folder: '学习', at: DateTime(2026, 12, 1, 9, 30)),
      _entry('e2', ''),
    ]);
    await tester.pumpAndSettle();

    expect(find.byType(f.ProgressRing), findsNothing);
    expect(find.text('带封面的条目'), findsOneWidget);
    expect(find.textContaining('B站 · 学习'), findsOneWidget);
    // 缺标题降级显示为占位文案，不空行、不报错。
    expect(find.text(itemPlaceholderTitle), findsOneWidget);
    // 无图条目不再显示占位缩略图。
    expect(find.byIcon(V2Icons.photo), findsNothing);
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
    expect(find.widgetWithText(f.FilledButton, '立即同步'), findsOneWidget);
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
      String keyword,
      String matched,
      List<String> others,
    ) async {
      await tester.enterText(
        find.byKey(const ValueKey<String>('inbox-search-box')),
        keyword,
      );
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
    await tester.enterText(
      find.byKey(const ValueKey<String>('inbox-search-box')),
      '不存在',
    );
    await tester.pumpAndSettle();
    expect(find.text('没有找到匹配的条目'), findsOneWidget);
  });

  testWidgets('同步横幅：显示上次同步时间，点击后进入同步中并刷新列表', (WidgetTester tester) async {
    int calls = 0;
    final List<Completer<List<FavEntry>>> holds = <Completer<List<FavEntry>>>[];
    await _pump(tester, () {
      calls++;
      if (calls == 1) {
        return Future<List<FavEntry>>.value(<FavEntry>[
          _entry('e1', '条目一', folder: '夹A'),
        ]);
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

  testWidgets('平台筛选：可切单一平台、回到全部，并与关键词共同过滤', (WidgetTester tester) async {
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

    expect(
      find.byKey(const ValueKey<String>('platform-filter-all')),
      findsOneWidget,
    );
    expect(find.textContaining('条收藏'), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey<String>('platform-filter-xiaoheihe')),
    );
    await tester.pumpAndSettle();
    expect(find.text('小黑盒条目'), findsOneWidget);
    expect(find.text('知乎条目'), findsNothing);
    expect(find.text('B站条目'), findsNothing);
    expect(find.textContaining('条收藏'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey<String>('inbox-search-box')),
      '不存在',
    );
    await tester.pumpAndSettle();
    expect(find.text('小黑盒条目'), findsNothing);
    expect(find.text('没有找到匹配的条目'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey<String>('inbox-search-box')),
      '',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('platform-filter-all')));
    await tester.pumpAndSettle();
    expect(find.text('B站条目'), findsOneWidget);
    expect(find.text('知乎条目'), findsOneWidget);
    expect(find.text('小黑盒条目'), findsOneWidget);
    expect(find.textContaining('条收藏'), findsNothing);
  });

  testWidgets('点击条目整页进入详情，返回后列表保留', (WidgetTester tester) async {
    final List<FavEntry> entries = List<FavEntry>.generate(
      4,
      (int i) =>
          _entry('e$i', '条目$i', folder: '夹$i', at: DateTime(2026, 12, 1, 9, i)),
    );
    await _pump(tester, () async => entries);

    await tester.tap(find.byKey(const ValueKey<String>('entry-card-e2')));
    await tester.pumpAndSettle();
    expect(find.byType(EntryDetailPage), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('app-bar-back')));
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    expect(find.byType(EntryDetailPage), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('entry-card-list')),
      findsOneWidget,
    );
    expect(find.text('条目0'), findsOneWidget);
  });
}
