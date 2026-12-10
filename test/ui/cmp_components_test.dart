/// CMP 组件状态渲染测试（第一组：banner/buttons/card/check/chip/empty/note/hero）。
///
/// 亮暗两主题 + 状态断言；文字全部测试内传参（不依赖文案库、不发网络）。
library;

import 'package:bookmark_hub/ui/cmp_ui.dart';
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
  group('CMP-02 banner', () {
    testWidgets('四种 tone 渲染且文案成对出现', (WidgetTester tester) async {
      const Map<CmpBannerTone, String> cases = <CmpBannerTone, String>{
        CmpBannerTone.info: '提示信息',
        CmpBannerTone.success: '成功信息',
        CmpBannerTone.warn: '警告信息',
        CmpBannerTone.error: '错误信息',
      };
      for (final MapEntry<CmpBannerTone, String> c in cases.entries) {
        await tester.pumpWidget(
          _host(CmpBanner(tone: c.key, message: c.value)),
        );
        expect(
          find.text(c.value),
          findsOneWidget,
          reason: '${c.key.name} 横幅文字可见（不只靠颜色）',
        );
      }
    });

    testWidgets('带操作按钮：文字渲染且可点击', (WidgetTester tester) async {
      int tapped = 0;
      await tester.pumpWidget(
        _host(
          CmpBanner(
            tone: CmpBannerTone.error,
            message: '同步失败',
            actionLabel: '重试',
            onAction: () => tapped++,
          ),
        ),
      );
      await tester.tap(find.text('重试'));
      expect(tapped, 1);
    });

    testWidgets('暗色主题下横幅底色用暗色 infoSoft', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          CmpBanner(tone: CmpBannerTone.info, message: '同步中'),
          brightness: Brightness.dark,
        ),
      );
      final Container container = tester.widget<Container>(
        find
            .ancestor(of: find.text('同步中'), matching: find.byType(Container))
            .first,
      );
      final BoxDecoration decoration = container.decoration! as BoxDecoration;
      expect(decoration.color, cmpDarkPalette.infoSoft);
    });
  });

  group('CMP-06 buttons', () {
    testWidgets('主/次/幽灵/危险四种变体渲染', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          Column(
            children: <Widget>[
              CmpButton(
                label: '主按钮',
                variant: CmpButtonVariant.primary,
                onPressed: () {},
              ),
              CmpButton(
                label: '次按钮',
                variant: CmpButtonVariant.secondary,
                onPressed: () {},
              ),
              CmpButton(
                label: '幽灵按钮',
                variant: CmpButtonVariant.ghost,
                onPressed: () {},
              ),
              CmpButton(
                label: '危险按钮',
                variant: CmpButtonVariant.danger,
                onPressed: () {},
              ),
            ],
          ),
        ),
      );
      expect(find.text('主按钮'), findsOneWidget);
      expect(find.text('次按钮'), findsOneWidget);
      expect(find.text('幽灵按钮'), findsOneWidget);
      expect(find.text('危险按钮'), findsOneWidget);
    });

    testWidgets('onPressed=null 为禁用：按钮不可点且语义 enabled=false', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(const CmpButton(label: '禁用按钮', onPressed: null)),
      );
      final OutlinedButton button = tester.widget<OutlinedButton>(
        find.byType(OutlinedButton),
      );
      expect(button.onPressed, isNull, reason: '禁用态不挂点击回调');
      final Semantics semantics = tester.widget<Semantics>(
        find
            .descendant(
              of: find.byType(CmpButton),
              matching: find.byType(Semantics),
            )
            .first,
      );
      expect(semantics.properties.enabled, isFalse, reason: '读屏宣告不可用');
    });

    testWidgets('安卓密度主按钮高 48（密度作用域强制 android）', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          CmpDensityScope(
            kind: CmpDensityKind.android,
            child: CmpButton(
              label: '主按钮',
              variant: CmpButtonVariant.primary,
              onPressed: () {},
            ),
          ),
        ),
      );
      final FilledButton btn = tester.widget<FilledButton>(
        find.byType(FilledButton),
      );
      final Size min = btn.style!.minimumSize!.resolve(<WidgetState>{})!;
      expect(min.height, AppHitTarget.androidPrimary, reason: '安卓主按钮 48');
    });
  });

  group('CMP-03 cards 平台卡', () {
    testWidgets('已接入/待预研状态渲染且状态文字成对', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          Column(
            children: <Widget>[
              CmpSourceCard(
                platform: CmpPlatform.bilibili,
                title: 'B站',
                status: CmpSourceCardStatus.connected,
                statusText: '已接入',
                onOpen: () {},
              ),
              CmpSourceCard(
                platform: CmpPlatform.xiaoheihe,
                title: '小黑盒',
                status: CmpSourceCardStatus.research,
                statusText: '待预研',
                subtitle: '能力边界待实测',
              ),
            ],
          ),
        ),
      );
      expect(find.text('B站'), findsOneWidget);
      expect(find.text('已接入'), findsOneWidget);
      expect(find.text('待预研'), findsOneWidget);
      expect(find.text('能力边界待实测'), findsOneWidget);
    });
  });

  group('CMP-04 checks', () {
    testWidgets('勾选切换与禁用带原因', (WidgetTester tester) async {
      bool? changed;
      await tester.pumpWidget(
        _host(
          Column(
            children: <Widget>[
              CmpCheckRow(
                label: '收藏',
                checked: false,
                onChanged: (bool v) => changed = v,
              ),
              CmpCheckRow(
                label: '点赞',
                checked: false,
                enabled: false,
                disabledReason: '未验证：未找到可用接口',
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.text('收藏'));
      expect(changed, isTrue);
      // 禁用项：显示原因文案
      expect(find.text('未验证：未找到可用接口'), findsOneWidget);
      // 禁用项点击不触发（onChanged 为 null）
      await tester.tap(find.text('点赞'), warnIfMissed: false);
    });

    testWidgets('禁用未给原因：构建即触发 CMP-04 assert', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(const CmpCheckRow(label: '未验证', checked: false, enabled: false)),
      );
      final Object? error = tester.takeException();
      expect(error, isNotNull, reason: '禁用项缺原因应在 build 时报错（P-05 机检点）');
      expect(error.toString(), contains('CMP-04'));
    });
  });

  group('CMP-21 statusChip / 平台角标', () {
    testWidgets('五种语义角标渲染且文字传入', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          Wrap(
            children: <Widget>[
              const CmpStatusChip(tone: CmpChipTone.pending, text: '待确认'),
              const CmpStatusChip(tone: CmpChipTone.changed, text: '平台状态已变化'),
              const CmpStatusChip(tone: CmpChipTone.partial, text: '部分结果'),
              const CmpStatusChip(tone: CmpChipTone.syncing, text: '同步中'),
              const CmpStatusChip(tone: CmpChipTone.gone, text: '已失效'),
              const CmpStatusChip(tone: CmpChipTone.connected, text: '已接入'),
            ],
          ),
        ),
      );
      expect(find.text('待确认'), findsOneWidget);
      expect(find.text('平台状态已变化'), findsOneWidget);
      expect(find.text('部分结果'), findsOneWidget);
      expect(find.text('同步中'), findsOneWidget);
      expect(find.text('已失效'), findsOneWidget);
      expect(find.text('已接入'), findsOneWidget);
    });

    testWidgets('平台角标用文字（不引入 Logo）', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(const CmpPlatformChip(platform: CmpPlatform.bilibili)),
      );
      expect(find.text('B站'), findsOneWidget);
    });
  });

  group('CMP-12 empty 空态', () {
    testWidgets('标题 + 说明 + 主按钮渲染', (WidgetTester tester) async {
      int tapped = 0;
      await tester.pumpWidget(
        _host(
          CmpEmptyState(
            title: '收藏箱还是空的',
            description: '接入一个平台账号，或导入浏览器书签',
            actionLabel: '去接入',
            onAction: () => tapped++,
          ),
        ),
      );
      expect(find.text('收藏箱还是空的'), findsOneWidget);
      expect(find.text('接入一个平台账号，或导入浏览器书签'), findsOneWidget);
      await tester.tap(find.text('去接入'));
      expect(tapped, 1);
    });
  });

  group('CMP-18 note', () {
    testWidgets('提示条渲染', (WidgetTester tester) async {
      await tester.pumpWidget(_host(const CmpNote(text: '可以稍后再接入')));
      expect(find.text('可以稍后再接入'), findsOneWidget);
    });
  });

  group('CMP-01 hero', () {
    testWidgets('标题/说明/两个按钮渲染且可点', (WidgetTester tester) async {
      int primaryTapped = 0;
      int secondaryTapped = 0;
      await tester.pumpWidget(
        _host(
          CmpHero(
            title: '把分散的收藏集中到一处',
            description: '支持五个平台与浏览器书签',
            primaryLabel: '接入平台',
            onPrimary: () => primaryTapped++,
            secondaryLabel: '导入书签',
            onSecondary: () => secondaryTapped++,
          ),
        ),
      );
      await tester.tap(find.text('接入平台'));
      await tester.tap(find.text('导入书签'));
      expect(primaryTapped, 1);
      expect(secondaryTapped, 1);
    });
  });

  group('暗色主题取色（组件与令牌成对一致）', () {
    testWidgets('主按钮底色取暗色 primary', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          CmpButton(
            label: '主按钮',
            variant: CmpButtonVariant.primary,
            onPressed: () {},
          ),
          brightness: Brightness.dark,
        ),
      );
      final FilledButton button = tester.widget<FilledButton>(
        find.byType(FilledButton),
      );
      expect(
        button.style!.backgroundColor!.resolve(<WidgetState>{}),
        cmpDarkPalette.primary,
        reason: '暗色主按钮底色用暗色底上的成对 primary',
      );
    });

    testWidgets('待确认角标底色取暗色 warnSoft、字色 warn', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          const CmpStatusChip(tone: CmpChipTone.pending, text: '待确认'),
          brightness: Brightness.dark,
        ),
      );
      final Container chip = tester.widget<Container>(
        find
            .ancestor(of: find.text('待确认'), matching: find.byType(Container))
            .first,
      );
      expect(
        (chip.decoration! as BoxDecoration).color,
        cmpDarkPalette.warnSoft,
      );
      final Text text = tester.widget<Text>(find.text('待确认'));
      expect(text.style!.color, cmpDarkPalette.warn);
    });

    testWidgets('成功结果块左边框取暗色 success', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          const CmpResultBlock(
            tone: CmpResultTone.success,
            title: '同步完成',
            lines: <String>['新增 12'],
          ),
          brightness: Brightness.dark,
        ),
      );
      final Container block = tester.widget<Container>(
        find
            .ancestor(of: find.text('同步完成'), matching: find.byType(Container))
            .first,
      );
      final Border border =
          (block.decoration! as BoxDecoration).border! as Border;
      expect(border.left.color, cmpDarkPalette.success);
      expect(border.left.width, 4, reason: '结果摘要左边框 4px');
    });

    testWidgets('表格表头/行分隔线取暗色 line、单元格字取暗色 text', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          const CmpTable(
            headers: <String>['平台', '状态'],
            rows: <List<String>>[
              <String>['B站', '已连接'],
            ],
          ),
          brightness: Brightness.dark,
        ),
      );
      final Container header = tester.widget<Container>(
        find
            .ancestor(of: find.text('平台'), matching: find.byType(Container))
            .first,
      );
      final Border headerBorder =
          (header.decoration! as BoxDecoration).border! as Border;
      expect(headerBorder.bottom.color, cmpDarkPalette.line);
      final Text cell = tester.widget<Text>(find.text('已连接'));
      expect(cell.style!.color, cmpDarkPalette.text);
    });
  });
}
