import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:bookmarkhub_android/api.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/storage.dart';
import 'package:bookmarkhub_android/ui.dart';
import 'package:bookmarkhub_android/ui/theme/app_theme.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';

/// focus 环测试（测试先行，按 #280 §2 的判据写）。
///
/// **这 4 个测试现在必须是红的**——实现还没做（`v2/lib/ui.dart` 里没有任何
/// 画 focus 环的代码）。红是「测试先行」的正常状态，不是测试写错了。
///
/// 判据来源：`release/design/v2/V2.0.10-focus环施工方案-两处导航栏与验收判据.md`
/// §2 判据 1-5。
///
/// 施工要求（实现卡必须照做，否则这些测试不会变绿）：
///   - `ui.dart` 里新增 `_FocusRing`，聚焦时画 `Border.all(width: AppFocus.ringWidth)`；
///   - 外环外套 `Padding(padding: EdgeInsets.all(AppFocus.ringOffset))` 实现偏移；
///   - 环色取 `Theme.of(context).focusColor`；
///   - 两处各带 key：`ValueKey<String>('rail-focus-ring')` / `('bar-focus-ring')`；
///   - 不聚焦时 `if (!focused) return child`（否则常态多 2px Padding，
///     `home_shell_test.dart` 那条 `width == 240` 会红）。

const String _railRingKey = 'rail-focus-ring';
const String _barRingKey = 'bar-focus-ring';

/// 按给定逻辑尺寸（devicePixelRatio=1）挂起首页外壳。
///
/// **与 `home_shell_test.dart` 的 `_pumpHome` 有一处不同**：这里用项目真实主题
/// `buildCmpLightTheme()` / `buildCmpDarkTheme()`，而不是 `colorSchemeSeed: Colors.orange`。
/// 原因：#280 §4.4 第 7 条——`Theme.of(context).focusColor` 只有在本项目主题下
/// 才等于 `focusRing`；用 `colorSchemeSeed` 拿到的是 Flutter 默认值。
Future<void> _pumpHome(WidgetTester tester, Size size,
    {bool dark = false}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: dark ? buildCmpDarkTheme() : buildCmpLightTheme(),
      home: HomePage(
        storage: AccountStorage(),
        client: ApiClient(),
        loadEntries: () async => <FavEntry>[],
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// 取导航栏里那个 focus 环的 `Container`。
///
/// **按 key 定位，不按类型找**——`NavigationRail` / `NavigationBar` 内部本身
/// 有多个 `Container`，按类型找会拿到内部的而不是我们加的（#280 §2.1 的施工硬要求）。
Finder _ringFinder(String key) => find.byKey(ValueKey<String>(key));

/// 从 focus 环 `Container` 的 `BoxDecoration` 里取边框。
Border _ringBorder(WidgetTester tester, String key) {
  final Container ring = tester.widget<Container>(_ringFinder(key));
  final BoxDecoration deco = ring.decoration! as BoxDecoration;
  return deco.border! as Border;
}

/// 取 focus 环内部那层 `Padding` 的 `EdgeInsets`（即偏移量）。
///
/// **不能用 `find.descendant(...).first`**——`NavigationRail` / `NavigationBar`
/// 内部有多个 `Padding`，`.first` 会拿到内部的而不是环自己的那层。
/// 正确做法：从环的 `Container.child` 直接往下取（`Container` 只包了一个 `Padding`）。
EdgeInsets _ringPadding(WidgetTester tester, String key) {
  final Container ring = tester.widget<Container>(_ringFinder(key));
  final Padding pad = ring.child! as Padding;
  return pad.padding as EdgeInsets;
}

void main() {
  // ── 判据 1：外环宽度 = 2（AppFocus.ringWidth）────────────────────────
  testWidgets('判据1 外环宽度：左栏 focus 环的 border 宽度是 AppFocus.ringWidth（2）',
      (WidgetTester tester) async {
    await _pumpHome(tester, const Size(601, 600));

    // 先确认未聚焦时没有环（同时验证「不聚焦时不加 Padding」的施工要求）。
    expect(_ringFinder(_railRingKey), findsNothing,
        reason: '未聚焦时不该有 focus 环——若这里有环，说明 _FocusRing 没做 '
            '`if (!focused) return child` 短路，会连带把导航栏常态宽度改成 236');

    // Tab 聚焦。
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();

    // 断言 1：环出现了（这是「Tab 真的到达了左栏」的前提）。
    expect(_ringFinder(_railRingKey), findsOneWidget,
        reason: '按 Tab 后左栏应出现 focus 环；没有说明实现未做 focus 环绘制');

    // 断言 2：宽度是令牌值 2，不是「某个非零值」。
    final Border border = _ringBorder(tester, _railRingKey);
    expect(border.top.width, AppFocus.ringWidth,
        reason: '外环宽度必须等于 AppFocus.ringWidth（2）');
    expect(border.top.width, 2, reason: '令牌值本身应为 2');
  });

  // ── 判据 2：偏移 = 2（AppFocus.ringOffset）──────────────────────────
  testWidgets('判据2 偏移：左栏 focus 环内的 Padding 是 AppFocus.ringOffset（2）',
      (WidgetTester tester) async {
    await _pumpHome(tester, const Size(601, 600));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();

    expect(_ringFinder(_railRingKey), findsOneWidget,
        reason: '按 Tab 后左栏应出现 focus 环');

    // 偏移由环内部那层 Padding 实现（#280 §1.1：子控件内缩 ringOffset，
    // 环与内容之间就空出 ringOffset）。
    final EdgeInsets pad = _ringPadding(tester, _railRingKey);
    expect(pad, const EdgeInsets.all(AppFocus.ringOffset),
        reason: '环内 Padding 必须是 EdgeInsets.all(ringOffset)，即四周各 2');
    expect(pad, const EdgeInsets.all(2), reason: '令牌值本身应为 2');
  });

  // ── 判据 3：颜色 = Theme.of(context).focusColor ──────────────────────
  testWidgets('判据3 颜色：左栏环色等于 focusColor；浅色 #2563EB、深色 #93C5FD',
      (WidgetTester tester) async {
    // 浅色主题。
    await _pumpHome(tester, const Size(601, 600));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(_ringFinder(_railRingKey), findsOneWidget);

    final Border lightBorder = _ringBorder(tester, _railRingKey);
    expect(lightBorder.top.color, AppColors.focusRing,
        reason: '浅色主题下环色应为 AppColors.focusRing');
    expect(lightBorder.top.color, const Color(0xFF2563EB),
        reason: '浅色 focusRing 的字面值是 #2563EB');

    // 深色主题：先卸载旧树（清空键盘焦点），再挂深色主题，断言深色取值。
    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpHome(tester, const Size(601, 600), dark: true);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(_ringFinder(_railRingKey), findsOneWidget);

    final Border darkBorder = _ringBorder(tester, _railRingKey);
    expect(darkBorder.top.color, AppDarkColors.focusRing,
        reason: '深色主题下环色应为 AppDarkColors.focusRing');
    expect(darkBorder.top.color, const Color(0xFF93C5FD),
        reason: '深色 focusRing 的字面值是 #93C5FD');
  });

  // ── 判据 4：键盘 Tab 可达 ───────────────────────────────────────────
  testWidgets('判据4 Tab 可达：连按 Tab 后焦点确实落在导航区域内（不是只发了按键）',
      (WidgetTester tester) async {
    await _pumpHome(tester, const Size(601, 600));

    // 起点：没有焦点环。
    expect(_ringFinder(_railRingKey), findsNothing);

    // 按 Tab，直到环出现或超过上限（上限防止死循环掩盖「永远不出现」）。
    bool appeared = false;
    for (int i = 0; i < 12 && !appeared; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      appeared = _ringFinder(_railRingKey).evaluate().isNotEmpty;
    }

    expect(appeared, isTrue,
        reason: '连按 Tab 12 次后左栏仍无 focus 环——键盘焦点到不了导航区，'
            '或实现未做 focus 环。规格 §4.2 要求「键盘 Tab 可达」');
  });

  // ── 判据 5：选中态与 focus 并存不合并 ───────────────────────────────
  testWidgets('判据5 不合并：选中第 2 项后按 Tab，选中态与 focus 环同时存在',
      (WidgetTester tester) async {
    await _pumpHome(tester, const Size(601, 600));

    // 1) 选中第 2 项（同步单元）。
    await tester.tap(find.descendant(
      of: find.byType(NavigationRail),
      matching: find.text('同步单元'),
    ));
    await tester.pumpAndSettle();
    expect(
      tester.widget<NavigationRail>(find.byType(NavigationRail)).selectedIndex,
      1,
      reason: '点击后应选中第 2 项',
    );

    // 2) Tab 聚焦。
    bool appeared = false;
    for (int i = 0; i < 12 && !appeared; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      appeared = _ringFinder(_railRingKey).evaluate().isNotEmpty;
    }
    expect(appeared, isTrue, reason: '按 Tab 后应出现 focus 环');

    // 3) 断言「不合并」：选中态没被 focus 吃掉。
    expect(
      tester.widget<NavigationRail>(find.byType(NavigationRail)).selectedIndex,
      1,
      reason: '规格 §4.2「选中态与 focus 环同时存在时不合并」——'
          'focus 不该改变选中项',
    );
    // 4) 断言 focus 环也没被选中态吃掉。
    expect(_ringFinder(_railRingKey), findsOneWidget,
        reason: '选中态存在时 focus 环仍应画出来（不合并，不是二选一）');
  });

  // ── 判据 1-3 在底部栏同样成立（窄屏）──────────────────────────────
  testWidgets(
      '判据1-3 窄屏：底部栏 NavigationBar 的 focus 环同样有 2px 宽 / 2px 偏移 / focusRing 色',
      (WidgetTester tester) async {
    await _pumpHome(tester, const Size(599, 600));
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(_ringFinder(_barRingKey), findsNothing, reason: '未聚焦时底部栏不该有环');

    // 底部栏在页面末尾，焦点遍历要先走完正文控件才到它——所以循环按 Tab。
    bool appeared = false;
    for (int i = 0; i < 20 && !appeared; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      appeared = _ringFinder(_barRingKey).evaluate().isNotEmpty;
    }
    expect(appeared, isTrue,
        reason: '连按 Tab 20 次后底部栏仍无 focus 环——'
            '键盘焦点到不了底部栏，或实现未做 focus 环');

    final Border border = _ringBorder(tester, _barRingKey);
    expect(border.top.width, AppFocus.ringWidth);
    expect(border.top.color, AppColors.focusRing);

    final EdgeInsets pad = _ringPadding(tester, _barRingKey);
    expect(pad, const EdgeInsets.all(AppFocus.ringOffset));
  });
}
