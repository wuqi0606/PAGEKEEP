import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:bookmarkhub_android/features/sync_units/unit_content_page.dart';

Future<void> _pumpUnit(
  WidgetTester tester,
  UnitPageLoader loader, {
  Size size = const Size(800, 600),
  VoidCallback? report,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: ThemeData(useMaterial3: true),
      home: UnitContentPage(
        title: '单元内容',
        loader: loader,
        onReportIssue: report,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpFolders(
  WidgetTester tester,
  FoldersLoader loader, {
  VoidCallback? report,
}) async {
  tester.view.physicalSize = const Size(800, 600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: ThemeData(useMaterial3: true),
      home: MyFoldersPage(loader: loader, onReportIssue: report),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('页大小写死 20 条', () {
    expect(UnitContentPage.pageSize, 20);
  });

  testWidgets('页码分页：上一页/下一页与「第 n/总页」、到底显示没有更多了', (WidgetTester tester) async {
    final List<int> pages = <int>[];
    await _pumpUnit(tester, (int page) async {
      pages.add(page);
      if (page == 1) {
        return UnitPageData(
          titles: List<String>.generate(20, (int i) => '条目$i'),
          totalPages: 2,
        );
      }
      return const UnitPageData(titles: <String>['末页条目'], totalPages: 2);
    });

    expect(pages, <int>[1]);
    expect(find.text(pageIndicator(1, 2)), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, btnPrevPage))
          .onPressed,
      isNull,
    );

    await tester.tap(find.text(btnNextPage));
    await tester.pumpAndSettle();

    expect(pages, <int>[1, 2]);
    expect(find.text(pageIndicator(2, 2)), findsOneWidget);
    expect(find.text(noMoreItems), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, btnNextPage))
          .onPressed,
      isNull,
    );
  });

  testWidgets('加载中显示骨架，加载完成显示列表', (WidgetTester tester) async {
    final Completer<UnitPageData> completer = Completer<UnitPageData>();
    await tester.pumpWidget(
      MaterialApp(
          home:
              UnitContentPage(title: '单元内容', loader: (_) => completer.future)),
    );
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsWidgets);

    completer
        .complete(const UnitPageData(titles: <String>['条目A'], totalPages: 1));
    await tester.pumpAndSettle();
    expect(find.text('条目A'), findsOneWidget);
  });

  testWidgets('空收藏夹：显示空态文案', (WidgetTester tester) async {
    await _pumpUnit(
      tester,
      (int page) async => const UnitPageData(titles: <String>[], totalPages: 1),
    );
    expect(find.text(emptyUnitTitle), findsOneWidget);
    expect(find.text(emptyUnitDesc), findsOneWidget);
  });

  testWidgets('翻页失败：页顶横幅 + 重试，当前页内容保留', (WidgetTester tester) async {
    int calls = 0;
    await _pumpUnit(tester, (int page) async {
      calls++;
      if (page == 2 && calls == 2) {
        throw const FoldersException(FoldersFailure.network);
      }
      if (page == 1) {
        return UnitPageData(
          titles: List<String>.generate(20, (int i) => '条目$i'),
          totalPages: 2,
        );
      }
      return const UnitPageData(titles: <String>['第二页'], totalPages: 2);
    });

    await tester.tap(find.text(btnNextPage));
    await tester.pumpAndSettle();

    expect(find.text(failFoldersNetwork('B站')), findsOneWidget);
    expect(find.text('条目0'), findsOneWidget, reason: '失败时保留当前页内容');

    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('第二页'), findsOneWidget);
    expect(find.text(failFoldersNetwork('B站')), findsNothing);
  });

  testWidgets('回到顶部：滚动超过两屏出现按钮，点击回到第一行', (WidgetTester tester) async {
    await _pumpUnit(
      tester,
      (int page) async => UnitPageData(
        titles: List<String>.generate(40, (int i) => '条目$i'),
        totalPages: 1,
      ),
      size: const Size(800, 400),
    );

    expect(find.text(btnBackToTop), findsNothing);
    await tester.drag(find.byType(ListView).first, const Offset(0, -1200));
    await tester.pumpAndSettle();
    expect(find.text(btnBackToTop), findsOneWidget);

    await tester.tap(find.text(btnBackToTop));
    await tester.pumpAndSettle();
    final ScrollableState scrollable = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(ListView).first,
        matching: find.byType(Scrollable),
      ),
    );
    expect(scrollable.position.pixels, 0);
  });

  testWidgets('我的收藏夹四类失败：文案、动作与「平台改版不含检查网络」', (WidgetTester tester) async {
    Future<void> expectFailure(FoldersFailure kind) async {
      await _pumpFolders(
        tester,
        () async => throw FoldersException(kind),
        report: () {},
      );
      final String message = kind.message('B站');
      expect(find.text(message), findsOneWidget);
      switch (kind) {
        case FoldersFailure.network:
          expect(find.text('重试'), findsOneWidget);
        case FoldersFailure.login:
          expect(find.text(btnRelogin), findsOneWidget);
        case FoldersFailure.limited:
          expect(find.text('重试'), findsNothing);
          expect(find.text(btnRelogin), findsNothing);
        case FoldersFailure.changed:
          expect(find.text('重试'), findsOneWidget);
          expect(find.text(btnReportIssue), findsOneWidget);
          expect(message.contains('检查网络'), isFalse);
      }
    }

    await expectFailure(FoldersFailure.network);
    await expectFailure(FoldersFailure.login);
    await expectFailure(FoldersFailure.limited);
    await expectFailure(FoldersFailure.changed);
  });

  testWidgets('下拉刷新三态：刷新中 / 成功（已是最新或新增 n 条）', (WidgetTester tester) async {
    int calls = 0;
    final Completer<List<String>> second = Completer<List<String>>();
    await _pumpFolders(tester, () async {
      calls++;
      if (calls == 1) return <String>['条目A'];
      return second.future;
    });

    await tester.drag(find.byType(ListView).first, const Offset(0, 300));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(refreshRunning), findsOneWidget);

    second.complete(<String>['条目A', '条目B']);
    await tester.pumpAndSettle();
    expect(find.text(toastRefreshUpdated(1)), findsOneWidget);

    // 等上一条 SnackBar 消失，再刷一次且无变化 → 已是最新
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, 300));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text(toastRefreshOk), findsOneWidget);
  });

  testWidgets('下拉刷新失败：保留原列表 + 页顶失败横幅 + 重试', (WidgetTester tester) async {
    int calls = 0;
    await _pumpFolders(tester, () async {
      calls++;
      if (calls == 1) return <String>['条目A'];
      throw const FoldersException(FoldersFailure.network);
    });

    await tester.drag(find.byType(ListView).first, const Offset(0, 300));
    await tester.pumpAndSettle();

    expect(find.text(failRefresh('网络错误')), findsOneWidget);
    expect(find.text('条目A'), findsOneWidget, reason: '失败不清空旧列表');
    expect(find.text('重试'), findsOneWidget);
  });
}
