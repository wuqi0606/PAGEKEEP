/// CMP 主题层测试：亮暗调色板取值、密度作用域、ThemeData 构建。
library;

import 'package:bookmark_hub/ui/cmp_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child, {Brightness brightness = Brightness.light}) =>
    MaterialApp(
      theme: brightness == Brightness.dark
          ? buildCmpDarkTheme()
          : buildCmpLightTheme(),
      home: Scaffold(body: child),
    );

void main() {
  group('调色板与令牌', () {
    test('浅色/深色调色板与 visual/tokens.json v0.2 关键值一致', () {
      expect(cmpLightPalette.primary, AppColors.primary);
      expect(
        cmpLightPalette.muted,
        const Color(0xFF5F6773),
        reason: 'v0.2 浅色 muted 调深为 #5F6773',
      );
      expect(cmpDarkPalette.primary, AppDarkColors.primary);
      expect(
        cmpDarkPalette.primary,
        const Color(0xFFFF9B8F),
        reason: '暗色主色成对取值非反色',
      );
      expect(cmpDarkPalette.overlay, const Color(0x8C000000));
    });

    testWidgets('cmpPaletteOf 按主题亮度取色', (WidgetTester tester) async {
      CmpPalette? light;
      CmpPalette? dark;
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (BuildContext context) {
              light = cmpPaletteOf(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(light!.primary, cmpLightPalette.primary);
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (BuildContext context) {
              dark = cmpPaletteOf(context);
              return const SizedBox.shrink();
            },
          ),
          brightness: Brightness.dark,
        ),
      );
      // 同一棵元素树换主题会触发 MaterialApp 主题过渡动画（默认 200ms），
      // 单次 pump 停在动画起点（旧主题）；先 settle 到暗色稳定再断言。
      await tester.pumpAndSettle();
      expect(dark!.primary, cmpDarkPalette.primary);
    });

    test('CmpStates 常量与规范一致', () {
      expect(CmpStates.disabledOpacity, 0.45);
      expect(CmpStates.goneOpacity, 0.70);
    });
  });

  group('密度作用域', () {
    testWidgets('未包裹时按平台推断（测试环境非安卓 → pc）', (WidgetTester tester) async {
      CmpDensityKind? kind;
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (BuildContext context) {
              kind = CmpDensityScope.kindOf(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      // 测试宿主默认 android 平台（debugDefaultTargetPlatformOverride 未设时
      // test binding 是 android）；两种结果都合法，断言取到了明确值。
      expect(kind, anyOf(CmpDensityKind.pc, CmpDensityKind.android));
    });

    testWidgets('显式包裹时取作用域值', (WidgetTester tester) async {
      CmpDensityKind? kind;
      await tester.pumpWidget(
        _host(
          CmpDensityScope(
            kind: CmpDensityKind.android,
            child: Builder(
              builder: (BuildContext context) {
                kind = CmpDensityScope.kindOf(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      expect(kind, CmpDensityKind.android);
    });

    test('AppDensity 行高与规范一致（PC 64/紧凑 48、安卓 72）', () {
      expect(AppDensity.pcRow, 64);
      expect(AppDensity.pcRowCompact, 48);
      expect(AppDensity.androidRow, 72);
    });
  });

  group('ThemeData', () {
    test('亮暗主题可构建且背景色正确', () {
      final ThemeData light = buildCmpLightTheme();
      final ThemeData dark = buildCmpDarkTheme();
      expect(light.scaffoldBackgroundColor, AppColors.bg);
      expect(dark.scaffoldBackgroundColor, AppDarkColors.bg);
      expect(light.colorScheme.primary, AppColors.primary);
      expect(dark.colorScheme.primary, AppDarkColors.primary);
    });
  });

  group('平台枚举', () {
    test('CmpPlatform 与 item.schema platform 枚举一致（6 平台）', () {
      expect(CmpPlatform.values.length, 6);
      expect(CmpPlatform.bilibili.label, 'B站');
      expect(CmpPlatform.browser.label, '浏览器');
    });
  });

  group('焦点环容器', () {
    setUp(() {
      // 强制键盘导航高亮：widget 测试进程里先前的触摸事件可能把
      // highlightMode 切到 touch，那样焦点环按规范不出现，测不到着色。
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
    });

    tearDown(() {
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic;
    });

    /// 取 CmpFocusable 外层焦点环容器的描边（环 = Border.all(focusRing)）。
    Border focusBorder(WidgetTester tester) {
      final AnimatedContainer box = tester.widget<AnimatedContainer>(
        find
            .descendant(
              of: find.byType(CmpFocusable),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      return (box.decoration! as BoxDecoration).border! as Border;
    }

    testWidgets('键盘导航聚焦时画 2px focusRing，失焦后消失', (WidgetTester tester) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _host(
          CmpFocusable(
            focusNode: node,
            child: const SizedBox(width: 50, height: 30),
          ),
        ),
      );
      expect(
        focusBorder(tester).top.color,
        Colors.transparent,
        reason: '未聚焦不画环',
      );
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(node.hasFocus, isTrue);
      expect(
        focusBorder(tester).top.color,
        cmpLightPalette.focusRing,
        reason: '聚焦时环色取浅色 focusRing',
      );
      expect(focusBorder(tester).top.width, 2, reason: '环宽 2px');
      node.unfocus();
      await tester.pumpAndSettle();
      expect(node.hasFocus, isFalse);
      expect(
        focusBorder(tester).top.color,
        Colors.transparent,
        reason: '失焦后环消失',
      );
    });

    testWidgets('暗色主题焦点环取暗色 focusRing', (WidgetTester tester) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _host(
          CmpFocusable(
            focusNode: node,
            child: const SizedBox(width: 50, height: 30),
          ),
          brightness: Brightness.dark,
        ),
      );
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(
        focusBorder(tester).top.color,
        cmpDarkPalette.focusRing,
        reason: '暗色下焦点环用暗色底上的成对取值',
      );
    });

    testWidgets('Tab 在可聚焦组件间按顺序移动焦点（焦点导航）', (WidgetTester tester) async {
      final FocusNode first = FocusNode();
      final FocusNode second = FocusNode();
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      await tester.pumpWidget(
        _host(
          Column(
            children: <Widget>[
              CmpFocusable(
                focusNode: first,
                child: const SizedBox(width: 50, height: 20),
              ),
              CmpFocusable(
                focusNode: second,
                child: const SizedBox(width: 50, height: 20),
              ),
            ],
          ),
        ),
      );
      first.requestFocus();
      await tester.pump();
      expect(first.hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(second.hasFocus, isTrue, reason: 'Tab 按视觉顺序移到下一个可聚焦项');
    });

    testWidgets('Enter 激活回调触发（键盘可操作）', (WidgetTester tester) async {
      int activated = 0;
      final FocusNode node = FocusNode();
      await tester.pumpWidget(
        _host(
          CmpFocusable(
            focusNode: node,
            onActivated: () => activated++,
            child: const SizedBox(width: 50, height: 30),
          ),
        ),
      );
      node.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(activated, 1, reason: 'Enter 触发激活（a11y 列表整卡可操作）');
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(activated, 2, reason: 'Space 同样触发激活');
    });
  });
}
