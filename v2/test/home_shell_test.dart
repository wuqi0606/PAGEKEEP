import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/data/auth/account_storage.dart';
import 'package:bookmarkhub_android/features/settings/settings_page.dart';
import 'support/test_app.dart';

/// 按给定逻辑尺寸（devicePixelRatio=1）挂起首页外壳。
Future<void> _pumpHome(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.orange),
      home: testHomePage(
        storage: AccountStorage(),
        loadEntries: () async => <FavEntry>[],
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _railLabel(String label) => find.descendant(
      of: find.byType(NavigationRail),
      matching: find.text(label),
    );

Finder _barLabel(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );

void main() {
  testWidgets('宽度 ≥600dp：显示左侧栏 NavigationRail，不显示底部栏',
      (WidgetTester tester) async {
    await _pumpHome(tester, const Size(601, 600));

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    final NavigationRail rail =
        tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(rail.destinations.length, 4);
    expect(rail.selectedIndex, 0);
    // 设计规格：左侧栏宽 240。
    expect(tester.getSize(find.byType(NavigationRail)).width, 240);

    for (final String label in <String>['收藏箱', '同步单元', '设置', '更多']) {
      expect(_railLabel(label), findsOneWidget);
    }
  });

  testWidgets('宽度 <600dp：显示底部栏 NavigationBar，不显示左侧栏',
      (WidgetTester tester) async {
    await _pumpHome(tester, const Size(599, 600));

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);

    final NavigationBar bar =
        tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(bar.destinations.length, 4);
    expect(bar.selectedIndex, 0);

    for (final String label in <String>['收藏箱', '同步单元', '设置', '更多']) {
      expect(_barLabel(label), findsOneWidget);
    }
  });

  testWidgets('宽度跨 600dp 来回切换：选中项与页面状态保留', (WidgetTester tester) async {
    // 高度取 450，保证设置页列表可滚动，能验证页面内状态。
    await _pumpHome(tester, const Size(601, 450));

    await tester.tap(_railLabel('设置'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<NavigationRail>(find.byType(NavigationRail)).selectedIndex,
      2,
    );

    final Finder settingsScrollable = find
        .descendant(
          of: find.byType(SettingsPage),
          matching: find.byType(Scrollable),
        )
        .first;
    expect(settingsScrollable, findsOneWidget);
    await tester.drag(settingsScrollable, const Offset(0, -120));
    await tester.pumpAndSettle();
    final double offsetBefore =
        tester.state<ScrollableState>(settingsScrollable).position.pixels;
    expect(offsetBefore, greaterThan(0));

    // 缩到窄屏：底栏出现，选中项与设置页滚动位置都保留。
    tester.view.physicalSize = const Size(599, 450);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      2,
    );
    expect(
      tester.state<ScrollableState>(settingsScrollable).position.pixels,
      offsetBefore,
    );

    // 拉回宽屏：仍是「设置」选中，滚动位置仍保留。
    tester.view.physicalSize = const Size(601, 450);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(
      tester.widget<NavigationRail>(find.byType(NavigationRail)).selectedIndex,
      2,
    );
    expect(
      tester.state<ScrollableState>(settingsScrollable).position.pixels,
      offsetBefore,
    );
  });
}
