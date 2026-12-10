import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfiNoIsolate;

import 'package:bookmark_hub/app/app_shell.dart';
import 'package:bookmark_hub/bootstrap/bootstrap.dart';
import 'package:bookmark_hub/main.dart';
import 'package:bookmark_hub/pages/onboard/onboard.dart';

void main() {
  testWidgets('应用外壳能启动并渲染骨架文案（装配图注入）', (WidgetTester tester) async {
    // 空库首启：main.dart 里的 BookmarkHubApp 应进入应用外壳，并先给 P-01 引导。
    // 数据库必须用 no-isolate 工厂：默认工厂把查询丢进后台 isolate，widget 测试
    // 跑在假时钟里等不到回消息，外壳首次加载会一直转圈（pumpAndSettle 超时）。
    late AppGraph graph;
    await tester.runAsync(() async {
      graph = await AppGraph.openInMemory(factory: databaseFactoryFfiNoIsolate);
    });
    addTearDown(() => tester.runAsync(() => graph.close()));

    await tester.pumpWidget(BookmarkHubApp(graph: graph));
    await tester.pumpAndSettle();

    expect(find.byType(AppShell), findsOneWidget);
    expect(find.byType(P01GuidePage), findsOneWidget);
    expect(tester.takeException(), isNull);
    // 显式收紧超时：装配内存库正常是毫秒级。若未来再退化成真实异步挂起，
    // 1 分钟内明确失败，不必等 flutter_test 默认的 10 分钟超时，避免整包回归被拖住。
  }, timeout: const Timeout(Duration(seconds: 60)));
}
