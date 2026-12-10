/// CMP 组件状态渲染测试（第二组：ops/progress/result/rows/fields/table/tabs/detail/qr/webview/dialog/toast/stats）。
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
  group('CMP-19 ops 条目操作', () {
    testWidgets('idle/active/disabled/pendingConfirm 四态渲染', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          Column(
            children: <Widget>[
              CmpOpButton(label: '收藏', state: CmpOpState.idle, onTap: () {}),
              CmpOpButton(
                label: '已收藏',
                state: CmpOpState.active,
                onTap: () {},
                ariaPressed: true,
              ),
              CmpOpButton(
                label: '分享',
                state: CmpOpState.disabled,
                offlineHint: '联网后再操作',
                onDisabledTap: () {},
              ),
            ],
          ),
        ),
      );
      expect(find.text('收藏'), findsOneWidget);
      expect(find.text('已收藏'), findsOneWidget);
      expect(find.text('分享'), findsOneWidget);
    });

    testWidgets('待确认组：回滚按钮 + warn 角标 + 重新检查', (WidgetTester tester) async {
      int rechecked = 0;
      await tester.pumpWidget(
        _host(
          CmpPendingOps(
            opLabel: '收藏',
            pendingText: '待确认',
            recheckLabel: '重新检查',
            onRecheck: () => rechecked++,
          ),
        ),
      );
      expect(find.text('收藏'), findsOneWidget);
      expect(find.text('待确认'), findsOneWidget);
      await tester.tap(find.text('重新检查'));
      expect(rechecked, 1, reason: '重新检查人工触发（unknown 不自动重试）');
    });

    testWidgets('激活态 aria-pressed=true 写进 toggled 语义', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CmpOpButton(
            label: '已点赞',
            state: CmpOpState.active,
            ariaPressed: true,
            onTap: () {},
          ),
        ),
      );
      final Semantics semantics = tester.widget<Semantics>(
        find
            .descendant(
              of: find.byType(CmpOpButton),
              matching: find.byType(Semantics),
            )
            .first,
      );
      expect(semantics.properties.toggled, isTrue, reason: 'FOC-06 与文案同步');
    });
  });

  group('CMP-07 progress', () {
    testWidgets('有值渲染阶段文案与数字；null 渲染不定进度', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(CmpProgress(label: '正在同步 收藏', value: 0.42, progressText: '42%')),
      );
      expect(find.text('正在同步 收藏'), findsOneWidget);
      expect(find.text('42%'), findsOneWidget);

      await tester.pumpWidget(_host(CmpProgress(label: '正在同步')));
      final LinearProgressIndicator bar = tester
          .widget<LinearProgressIndicator>(
            find.byType(LinearProgressIndicator),
          );
      expect(bar.value, isNull, reason: 'value=null 渲染不定进度条');
    });
  });

  group('CMP-09 result / CMP-23 details', () {
    testWidgets('三种 tone 渲染标题与数字行', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          Column(
            children: <Widget>[
              CmpResultBlock(
                tone: CmpResultTone.success,
                title: '同步完成',
                lines: <String>['新增 12 · 失败 2'],
              ),
              CmpResultBlock(
                tone: CmpResultTone.warn,
                title: '部分成功',
                lines: <String>['失败 2'],
              ),
              CmpResultBlock(
                tone: CmpResultTone.info,
                title: '本次 0 新增',
                lines: <String>['0'],
              ),
            ],
          ),
        ),
      );
      expect(find.text('同步完成'), findsOneWidget);
      expect(find.text('部分成功'), findsOneWidget);
      expect(find.text('本次 0 新增'), findsOneWidget);
    });

    testWidgets('失败明细：可展开；可重试项才显示重试', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          CmpFailureDetails(
            summaryLabel: '展开失败明细（2 条）',
            entries: <CmpFailureEntry>[
              CmpFailureEntry(
                title: '条目 A',
                reasonText: '网络超时',
                retryLabel: '重试',
                onRetry: () {},
              ),
              CmpFailureEntry(title: '条目 B', reasonText: '内容已删除'),
            ],
          ),
        ),
      );
      // 未展开：只显示 summary，不显示条目
      expect(find.text('条目 A'), findsNothing);
      await tester.tap(find.text('展开失败明细（2 条）'));
      await tester.pump();
      expect(find.text('条目 A'), findsOneWidget);
      expect(find.text('条目 B'), findsOneWidget);
      expect(
        find.text('重试'),
        findsOneWidget,
        reason: '可重试项显示重试；不可重试项（条目 B）不显示',
      );
    });
  });

  group('CMP-15 rows / CMP-05 fields', () {
    testWidgets('PC 行高 64；紧凑 48；安卓 72', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          CmpDensityScope(
            kind: CmpDensityKind.pc,
            child: CmpRow(title: 'PC 行', subtitle: '来源', onTap: () {}),
          ),
        ),
      );
      SizedBox box = tester.widget<SizedBox>(
        find
            .descendant(
              of: find.byType(CmpRow),
              matching: find.byType(SizedBox),
            )
            .first,
      );
      expect(box.height, AppDensity.pcRow);

      await tester.pumpWidget(
        _host(
          CmpDensityScope(
            kind: CmpDensityKind.pc,
            child: CmpRow(title: '紧凑行', compact: true, onTap: () {}),
          ),
        ),
      );
      box = tester.widget<SizedBox>(
        find
            .descendant(
              of: find.byType(CmpRow),
              matching: find.byType(SizedBox),
            )
            .first,
      );
      expect(box.height, AppDensity.pcRowCompact);

      await tester.pumpWidget(
        _host(
          CmpDensityScope(
            kind: CmpDensityKind.android,
            child: CmpRow(title: '安卓行', onTap: () {}),
          ),
        ),
      );
      box = tester.widget<SizedBox>(
        find
            .descendant(
              of: find.byType(CmpRow),
              matching: find.byType(SizedBox),
            )
            .first,
      );
      expect(box.height, AppDensity.androidRow);
    });

    testWidgets('标题单行省略不换行错位；字段标签宽 84', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(CmpRow(title: '一个很长很长很长很长很长很长很长很长很长的标题', onTap: () {})),
      );
      final Text title = tester.widget<Text>(
        find.text('一个很长很长很长很长很长很长很长很长很长的标题'),
      );
      expect(title.maxLines, 1);
      expect(title.overflow, TextOverflow.ellipsis);

      await tester.pumpWidget(
        _host(CmpFieldRow(label: '收藏时间', value: '2026-12-07 14:03')),
      );
      expect(find.text('收藏时间'), findsOneWidget);
      expect(find.text('2026-12-07 14:03'), findsOneWidget);
    });
  });

  group('CMP-14 table', () {
    testWidgets('表头与行渲染；空表给说明行', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          CmpTable(
            headers: <String>['平台', '账号', '最近同步', '状态'],
            rows: <List<String>>[
              <String>['B站', 'user-1', '10:40', '已连接'],
            ],
          ),
        ),
      );
      expect(find.text('平台'), findsOneWidget);
      expect(find.text('已连接'), findsOneWidget);

      await tester.pumpWidget(
        _host(
          CmpTable(
            headers: <String>['平台', '账号', '最近同步', '状态'],
            rows: <List<String>>[],
            emptyLabel: '还没有接入任何账号',
          ),
        ),
      );
      expect(find.text('还没有接入任何账号'), findsOneWidget);
    });

    testWidgets('行数据长度与表头不一致：构建即触发 CMP-14 assert', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          const CmpTable(
            headers: <String>['a', 'b'],
            rows: <List<String>>[
              <String>['only'],
            ],
          ),
        ),
      );
      final Object? error = tester.takeException();
      expect(error, isNotNull, reason: '行长度不齐应在 build 时报错');
      expect(error.toString(), contains('CMP-14'));
    });
  });

  group('CMP-16 tabs', () {
    testWidgets('选中 pill 底色 primarySoft；点击切换', (WidgetTester tester) async {
      String selected = 'all';
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder:
                (BuildContext context, void Function(VoidCallback) setState) =>
                    CmpTabs(
                      items: const <CmpTabItem>[
                        CmpTabItem(label: '全部', value: 'all'),
                        CmpTabItem(label: '收藏', value: 'favorite'),
                      ],
                      selectedValue: selected,
                      onChanged: (String v) => setState(() => selected = v),
                    ),
          ),
        ),
      );
      expect(find.text('全部'), findsOneWidget);
      Container pillOf(String label) => tester.widget<Container>(
        find
            .ancestor(of: find.text(label), matching: find.byType(Container))
            .first,
      );
      expect(
        (pillOf('全部').decoration! as BoxDecoration).color,
        cmpLightPalette.primarySoft,
        reason: '选中 pill 底 primarySoft',
      );
      await tester.tap(find.text('收藏'));
      await tester.pump();
      expect(selected, 'favorite');
      expect(
        (pillOf('收藏').decoration! as BoxDecoration).color,
        cmpLightPalette.primarySoft,
        reason: '切换后新选中 pill 底 primarySoft',
      );
    });

    testWidgets('暗色主题选中 pill 底取暗色 primarySoft', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          CmpTabs(
            items: const <CmpTabItem>[
              CmpTabItem(label: '全部', value: 'all'),
              CmpTabItem(label: '收藏', value: 'favorite'),
            ],
            selectedValue: 'all',
            onChanged: (String _) {},
          ),
          brightness: Brightness.dark,
        ),
      );
      final Container pill = tester.widget<Container>(
        find
            .ancestor(of: find.text('全部'), matching: find.byType(Container))
            .first,
      );
      expect(
        (pill.decoration! as BoxDecoration).color,
        cmpDarkPalette.primarySoft,
      );
    });

    testWidgets('键盘 Tab 聚焦 + Enter 切换（键盘可切换）', (WidgetTester tester) async {
      String selected = 'all';
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder:
                (BuildContext context, void Function(VoidCallback) setState) =>
                    CmpTabs(
                      items: const <CmpTabItem>[
                        CmpTabItem(label: '全部', value: 'all'),
                        CmpTabItem(label: '收藏', value: 'favorite'),
                      ],
                      selectedValue: selected,
                      onChanged: (String v) => setState(() => selected = v),
                    ),
          ),
        ),
      );
      Focus focusAt(int index) => tester.widget<Focus>(
        find
            .descendant(
              of: find.byType(CmpFocusable).at(index),
              matching: find.byType(Focus),
            )
            .first,
      );
      final Focus first = focusAt(0);
      final Focus second = focusAt(1);
      first.focusNode!.requestFocus();
      await tester.pump();
      expect(first.focusNode!.hasFocus, isTrue);
      // Tab 移到下一个 pill（焦点导航），Enter 激活第二项。
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(second.focusNode!.hasFocus, isTrue, reason: 'Tab 把焦点移到下一个标签');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(selected, 'favorite', reason: '键盘聚焦后 Enter 切换选中');
    });
  });

  group('CMP-13 detail / CMP-20 shareSheet', () {
    testWidgets('详情渲染封面占位、标题、字段与操作', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          CmpDetail(
            title: '测试视频标题',
            metaText: 'UP主 · B站 · 收藏于 12-07',
            fields: CmpFieldGroup(
              rows: <CmpFieldRow>[
                const CmpFieldRow(label: '来源', value: '默认收藏夹'),
              ],
            ),
            ops: CmpOpButton(label: '收藏', state: CmpOpState.idle, onTap: () {}),
          ),
        ),
      );
      expect(find.text('测试视频标题'), findsOneWidget);
      expect(find.text('UP主 · B站 · 收藏于 12-07'), findsOneWidget);
      expect(find.text('收藏'), findsOneWidget);
    });

    testWidgets('安卓分享面板：4 选项渲染、选择后关闭', (WidgetTester tester) async {
      String? selected;
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (BuildContext context) => Center(
              child: OutlinedButton(
                onPressed: () => CmpShareSheet(
                  options: <CmpShareOption>[
                    CmpShareOption(
                      label: '微信',
                      onSelect: () => selected = '微信',
                    ),
                    CmpShareOption(
                      label: 'QQ',
                      onSelect: () => selected = 'QQ',
                    ),
                    CmpShareOption(
                      label: '微博',
                      onSelect: () => selected = '微博',
                    ),
                    CmpShareOption(
                      label: '复制链接',
                      onSelect: () => selected = '复制链接',
                    ),
                  ],
                ).show(context),
                child: const Text('打开分享'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('打开分享'));
      await tester.pumpAndSettle();
      expect(find.text('微信'), findsOneWidget);
      expect(find.text('QQ'), findsOneWidget);
      expect(find.text('微博'), findsOneWidget);
      expect(find.text('复制链接'), findsOneWidget);
      await tester.tap(find.text('复制链接'));
      await tester.pumpAndSettle();
      expect(selected, '复制链接');
      expect(find.text('微信'), findsNothing, reason: '选择后面板关闭');
    });
  });

  group('CMP-10 qr', () {
    testWidgets('等待态与过期态（置灰 + 重新生成）', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          CmpQrView(
            statusLabel: '等待扫码',
            qrData: 'https://example.com/qr',
            countdownText: '剩余 120 秒',
          ),
        ),
      );
      expect(find.text('等待扫码'), findsOneWidget);
      expect(find.text('剩余 120 秒'), findsOneWidget);
      expect(find.text('重新生成'), findsNothing);

      int regenerated = 0;
      await tester.pumpWidget(
        _host(
          CmpQrView(
            statusLabel: '二维码已过期',
            expired: true,
            regenerateLabel: '重新生成',
            onRegenerate: () => regenerated++,
          ),
        ),
      );
      expect(find.text('重新生成'), findsOneWidget);
      await tester.tap(find.text('重新生成'));
      expect(regenerated, 1);
    });
  });

  group('CMP-11 webview 容器', () {
    testWidgets('加载/失败/离线/就绪四态', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          CmpWebviewContainer(
            state: CmpWebviewState.loading,
            loadingLabel: '正在加载登录页',
          ),
        ),
      );
      expect(find.text('正在加载登录页'), findsOneWidget);

      int retried = 0;
      await tester.pumpWidget(
        _host(
          CmpWebviewContainer(
            state: CmpWebviewState.failed,
            loadingLabel: '正在加载登录页',
            failedLabel: '页面加载失败',
            retryLabel: '重开页面',
            onRetry: () => retried++,
          ),
        ),
      );
      expect(find.text('页面加载失败'), findsOneWidget);
      await tester.tap(find.text('重开页面'));
      expect(retried, 1);

      await tester.pumpWidget(
        _host(
          CmpWebviewContainer(
            state: CmpWebviewState.offline,
            loadingLabel: '正在加载登录页',
            offlineLabel: '需要联网才能登录',
          ),
        ),
      );
      expect(find.text('需要联网才能登录'), findsOneWidget);

      await tester.pumpWidget(
        _host(
          CmpWebviewContainer(
            state: CmpWebviewState.ready,
            loadingLabel: '正在加载登录页',
            child: const Text('WEBVIEW_CONTENT'),
          ),
        ),
      );
      expect(find.text('WEBVIEW_CONTENT'), findsOneWidget);
    });
  });

  group('CMP-08 stats / CMP-17 itemCard / CMP-24 dialog / toast / CMP-22', () {
    testWidgets('统计块 0 值也显示', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          Row(
            children: <Widget>[
              CmpStatBlock(valueText: '12', labelText: '新增'),
              CmpStatBlock(valueText: '0', labelText: '重复'),
              CmpStatBlock(
                valueText: '1',
                labelText: '无效',
                tone: CmpResultTone.warn,
              ),
            ],
          ),
        ),
      );
      expect(find.text('0'), findsOneWidget, reason: '0 值也显示');
      expect(find.text('12'), findsOneWidget);
    });

    testWidgets('条目卡片：徽标、失效灰显中划线、多选勾选标记', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          CmpItemCard(
            title: '测试视频',
            metaText: 'UP主 · B站',
            badges: const <Widget>[
              CmpPlatformChip(platform: CmpPlatform.bilibili),
            ],
            footer: CmpOpButton(
              label: '收藏',
              state: CmpOpState.idle,
              onTap: () {},
            ),
            onOpen: () {},
          ),
        ),
      );
      expect(find.text('测试视频'), findsOneWidget);
      expect(find.text('B站'), findsOneWidget);

      await tester.pumpWidget(
        _host(CmpItemCard(title: '已失效条目', metaText: 'UP主', gone: true)),
      );
      final Text title = tester.widget<Text>(find.text('已失效条目'));
      expect(title.style!.decoration, TextDecoration.lineThrough);
      final Opacity opacity = tester.widget<Opacity>(
        find
            .ancestor(of: find.text('已失效条目'), matching: find.byType(Opacity))
            .first,
      );
      expect(opacity.opacity, CmpStates.goneOpacity, reason: '失效整卡 70%');

      await tester.pumpWidget(
        _host(
          CmpItemCard(
            title: '多选条目',
            metaText: 'UP主',
            selected: true,
            selectedMarkLabel: '✓',
          ),
        ),
      );
      expect(find.text('✓'), findsOneWidget);
    });

    testWidgets('确认弹窗：默认焦点在取消、Esc 关闭、关闭后焦点回触发元素', (WidgetTester tester) async {
      int confirmed = 0;
      int cancelled = 0;
      final FocusNode trigger = FocusNode();
      addTearDown(trigger.dispose);
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (BuildContext context) => Center(
              child: OutlinedButton(
                focusNode: trigger,
                onPressed: () => CmpConfirmDialog(
                  title: '退出登录',
                  body: '将删除本机保存的登录凭证，同步需要重新登录。',
                  confirmLabel: '退出',
                  cancelLabel: '取消',
                  onConfirm: () => confirmed++,
                  onCancel: () => cancelled++,
                  danger: true,
                ).show(context),
                child: const Text('打开弹窗'),
              ),
            ),
          ),
        ),
      );
      trigger.requestFocus();
      await tester.pump();
      // 键盘 Enter 打开：模拟纯键盘用户路径（焦点从触发按钮进弹窗）。
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('退出登录'), findsOneWidget);
      expect(find.text('将删除本机保存的登录凭证，同步需要重新登录。'), findsOneWidget);
      // 默认焦点在「取消」：此时直接 Enter 是取消，不会误触危险确认。
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(cancelled, 1, reason: '破坏性确认默认焦点在取消');
      expect(confirmed, 0, reason: '默认 Enter 不会误确认');
      expect(find.text('退出登录'), findsNothing, reason: '弹窗已关闭');
      expect(trigger.hasFocus, isTrue, reason: '关闭后焦点回收给触发按钮');

      // 再开一次按 Esc：路由关闭，不触发取消/确认回调，焦点同样回收。
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('退出登录'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('退出登录'), findsNothing, reason: 'Esc 关闭弹窗');
      expect(cancelled, 1, reason: 'Esc 走路由关闭，不额外触发取消回调');
      expect(trigger.hasFocus, isTrue, reason: 'Esc 关闭后焦点回收');
    });

    testWidgets('toast 显示消息且不抢焦点', (WidgetTester tester) async {
      final FocusNode trigger = FocusNode();
      addTearDown(trigger.dispose);
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (BuildContext context) => Center(
              child: OutlinedButton(
                focusNode: trigger,
                onPressed: () => CmpToast.show(context, '链接已复制'),
                child: const Text('复制'),
              ),
            ),
          ),
        ),
      );
      // 键盘路径触发：焦点在触发按钮上，toast 只播报不移动焦点。
      trigger.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(find.text('链接已复制'), findsOneWidget);
      expect(trigger.hasFocus, isTrue, reason: 'toast 只做 liveRegion 播报，不抢键盘焦点');
    });

    testWidgets('CMP-22 评审标注 debug 可用；release 抛错', (WidgetTester tester) async {
      await tester.pumpWidget(_host(const CmpAnnotation(text: '评审：间距核对')));
      expect(find.text('评审：间距核对'), findsOneWidget);
      // release 抛错由 kReleaseMode 控制，测试环境为 debug 不断言抛错分支。
    });
  });
}
