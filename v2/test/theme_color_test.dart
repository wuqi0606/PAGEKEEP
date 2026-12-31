import 'package:bookmarkhub_android/features/settings/settings_page.dart';
import 'package:bookmarkhub_android/ui/theme/theme_color_store.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/in_memory_storage_settings_repository.dart';
import 'support/in_memory_trash_repository.dart';
import 'support/test_app.dart';

void main() {
  test('主题色偏好可持久化并读取，非法值回落朱砂红', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    const ThemeColorStore store = ThemeColorStore();
    expect(await store.load(), V2AccentColor.crimson);

    await store.save(V2AccentColor.indigo);
    expect(await store.load(), V2AccentColor.indigo);

    SharedPreferences.setMockInitialValues(<String, Object>{
      themeAccentPrefsKey: 'unknown-color',
    });
    expect(await store.load(), V2AccentColor.crimson);
  });

  test('不同主题色生成各自强调色，默认朱砂红保持原色板', () {
    expect(buildFluentLightTheme().accentColor.normal, V2Palette.light.primary);
    final FluentThemeData indigo = buildFluentLightTheme(
      accent: V2AccentColor.indigo,
    );
    expect(indigo.accentColor.normal, V2AccentColor.indigo.seed);
    expect(
      V2Palette.fromTheme(Brightness.light, indigo.accentColor.normal).primary,
      V2AccentColor.indigo.seed,
    );
    // 语义色不随主题色变化。
    expect(
      V2Palette.fromTheme(Brightness.light, indigo.accentColor.normal).danger,
      V2Palette.light.danger,
    );
  });

  testWidgets('设置页主题色色板可切换并回调所选颜色', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    V2AccentColor? picked;
    await tester.pumpWidget(
      FluentApp(
        theme: buildFluentLightTheme(),
        home: testSettingsPage(
          trashRepository: InMemoryTrashRepository(),
          storageSettings: InMemoryStorageSettingsRepository(),
          accentColor: V2AccentColor.crimson,
          onAccentColorChange: (V2AccentColor accent) => picked = accent,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SettingsPage), findsOneWidget);
    final Finder teal = find.byKey(
      const ValueKey<String>('theme-accent-teal'),
    );
    expect(teal, findsOneWidget);
    await tester.ensureVisible(teal);
    await tester.tap(teal);
    await tester.pump();
    expect(picked, V2AccentColor.teal);
  });
}
