import 'package:flutter_test/flutter_test.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';

import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/data/auth/account_storage.dart';
import 'package:bookmarkhub_android/features/settings/settings_page.dart';
import 'support/test_app.dart';

/// 新导航改为顶部/底部自定义导航，旧版 NavigationRail/NavigationBar 外置 focus 环
/// 方案不再适用；这里验证新壳层在亮暗主题下都能挂载和切换。
Future<void> _pumpHome(
  WidgetTester tester,
  Size size, {
  bool dark = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    FluentApp(
      theme: dark ? buildFluentDarkTheme() : buildFluentLightTheme(),
      home: testHomePage(
        storage: AccountStorage(),
        loadEntries: () async => <FavEntry>[],
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('宽屏顶部导航在亮暗主题下均可切换选中项', (WidgetTester tester) async {
    for (final bool dark in <bool>[false, true]) {
      await _pumpHome(tester, const Size(1100, 700), dark: dark);
      expect(
        find.byKey(const ValueKey<String>('home-top-nav')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey<String>('nav-item-设置')));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsPage), findsOneWidget);
    }
  });

  testWidgets('窄屏底部导航在亮暗主题下均可点击', (WidgetTester tester) async {
    for (final bool dark in <bool>[false, true]) {
      await _pumpHome(tester, const Size(480, 700), dark: dark);
      expect(
        find.byKey(const ValueKey<String>('home-bottom-nav')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey<String>('bottom-nav-设置')));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsPage), findsOneWidget);
    }
  });
}
