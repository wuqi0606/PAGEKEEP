import 'package:flutter_test/flutter_test.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';

import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/data/auth/account_storage.dart';
import 'package:bookmarkhub_android/core/http_transport.dart';
import 'package:bookmarkhub_android/features/settings/settings_page.dart';
import 'fake_transport.dart';
import 'support/test_app.dart';

/// 按给定逻辑尺寸（devicePixelRatio=1）挂起首页外壳。
class _FakeStorage extends AccountStorage {
  _FakeStorage(this.cookies);

  final Map<String, String> cookies;

  @override
  Future<String?> loadCookie(String platform) async => cookies[platform];

  @override
  Future<String?> loadDisplayName(String platform) async => null;

  @override
  Future<String?> loadAvatarUrl(String platform) async => null;

  @override
  Future<String?> loadProfileUrl(String platform) async => null;

  @override
  Future<void> saveDisplayName(String platform, String name) async {}

  @override
  Future<void> saveAvatarUrl(String platform, String url) async {}

  @override
  Future<void> saveProfileUrl(String platform, String url) async {}
}

Future<void> _pumpHome(
  WidgetTester tester,
  Size size, {
  AccountStorage? storage,
  HttpTransport? transport,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    FluentApp(
      theme: buildFluentLightTheme(),
      home: testHomePage(
        storage: storage ?? AccountStorage(),
        transport: transport,
        loadEntries: () async => <FavEntry>[],
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _navItem(String label) =>
    find.byKey(ValueKey<String>('nav-item-$label'));

Finder _bottomItem(String label) =>
    find.byKey(ValueKey<String>('bottom-nav-$label'));

void main() {
  testWidgets('宽度 ≥900dp：显示顶部导航，不显示底部导航', (WidgetTester tester) async {
    await _pumpHome(tester, const Size(1000, 700));

    expect(find.byKey(const ValueKey<String>('home-top-nav')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-bottom-nav')), findsNothing);

    for (final String label in <String>['收藏箱', '同步单元', '设置', '更多']) {
      expect(_navItem(label), findsOneWidget);
    }
  });

  testWidgets('宽度 <900dp：显示底部导航，不显示顶部导航', (WidgetTester tester) async {
    await _pumpHome(tester, const Size(480, 700));

    expect(
      find.byKey(const ValueKey<String>('home-bottom-nav')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('home-top-nav')), findsNothing);

    for (final String label in <String>['收藏箱', '同步单元', '设置', '更多']) {
      expect(_bottomItem(label), findsOneWidget);
    }
  });

  testWidgets('宽度跨 900dp 来回切换：选中项与页面状态保留', (WidgetTester tester) async {
    await _pumpHome(tester, const Size(1000, 450));

    await tester.tap(_navItem('设置'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);

    final Finder settingsScrollable = find
        .descendant(
          of: find.byType(SettingsPage),
          matching: find.byType(Scrollable),
        )
        .first;
    expect(settingsScrollable, findsOneWidget);
    await tester.drag(settingsScrollable, const Offset(0, -120));
    await tester.pumpAndSettle();
    final double offsetBefore = tester
        .state<ScrollableState>(settingsScrollable)
        .position
        .pixels;
    expect(offsetBefore, greaterThan(0));

    // 缩到窄屏：底栏出现，选中项与设置页滚动位置都保留。
    tester.view.physicalSize = const Size(480, 450);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('home-bottom-nav')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('home-top-nav')), findsNothing);
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(
      tester.state<ScrollableState>(settingsScrollable).position.pixels,
      offsetBefore,
    );

    // 拉回宽屏：仍是「设置」选中，滚动位置仍保留。
    tester.view.physicalSize = const Size(1000, 450);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('home-top-nav')), findsOneWidget);
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(
      tester.state<ScrollableState>(settingsScrollable).position.pixels,
      offsetBefore,
    );
  });

  testWidgets('顶部导航点击切到同步单元页', (WidgetTester tester) async {
    await _pumpHome(tester, const Size(1000, 700));

    await tester.tap(_navItem('同步单元'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('home-top-nav')), findsOneWidget);
    expect(find.text('同步单元'), findsWidgets);
  });

  testWidgets('顶部导航未选中项以 hover 同色透明为底，不出现透明黑插值', (WidgetTester tester) async {
    await _pumpHome(tester, const Size(1000, 700));

    final AnimatedContainer item = tester.widget<AnimatedContainer>(
      find.descendant(
        of: _navItem('设置'),
        matching: find.byType(AnimatedContainer),
      ),
    );
    final Color base = (item.decoration! as BoxDecoration).color!;
    final Color hover = V2Palette.light.hover;
    expect(base.a, 0);
    expect(base.toARGB32() & 0x00FFFFFF, hover.toARGB32() & 0x00FFFFFF);
  });
  testWidgets('顶部导航右侧显示账号信息，不再放同步中心入口', (WidgetTester tester) async {
    await _pumpHome(
      tester,
      const Size(1000, 700),
      storage: _FakeStorage(<String, String>{'zhihu': 'z_c0=VALID'}),
    );

    expect(find.byKey(const ValueKey<String>('top-account')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('top-sync-pill')), findsNothing);
    expect(find.text('已登录 · 知乎'), findsOneWidget);
  });

  testWidgets('搜索框不在顶部导航，固定留在收藏箱页面', (WidgetTester tester) async {
    await _pumpHome(tester, const Size(1400, 700));

    expect(find.byKey(const ValueKey<String>('top-search-box')), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('inbox-search-box')),
      findsOneWidget,
    );
  });

  testWidgets('点击账号胶囊展开平台列表，未全部登录时显示登录其他平台', (WidgetTester tester) async {
    await _pumpHome(
      tester,
      const Size(1000, 700),
      storage: _FakeStorage(<String, String>{'zhihu': 'z_c0=VALID'}),
      transport: FakeTransport(const <(String, FakeResponse)>[]),
    );

    await tester.tap(find.byKey(const ValueKey<String>('top-account')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('account-panel')), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('account-row-zhihu')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('account-jump-zhihu')),
      findsOneWidget,
    );
    expect(find.text('1 / 4'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('account-login-other')),
      findsOneWidget,
    );
    expect(find.text('点击头像或平台行，打开原平台个人中心'), findsNothing);

    // 点击平台行/头像区域不再触发跳转，面板保持打开。
    await tester.tap(find.byKey(const ValueKey<String>('account-row-zhihu')));
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('account-panel')), findsOneWidget);
  });

  testWidgets('全部平台已登录时账号面板隐藏登录其他平台入口', (WidgetTester tester) async {
    await _pumpHome(
      tester,
      const Size(1000, 700),
      storage: _FakeStorage(<String, String>{
        'bilibili': 'SESSDATA=x',
        'zhihu': 'z_c0=VALID',
        'xiaoheihe': 'heybox_id=123; user_pkey=TOKEN',
        'xiaohongshu': 'web_session=abc; a1=def',
      }),
      transport: FakeTransport(const <(String, FakeResponse)>[]),
    );

    await tester.tap(find.byKey(const ValueKey<String>('top-account')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('account-panel')), findsOneWidget);
    expect(find.text('4 / 4'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('account-row-bilibili')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('account-row-zhihu')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('account-row-xiaoheihe')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('account-row-xiaohongshu')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('account-login-other')),
      findsNothing,
    );
  });
}
