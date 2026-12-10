/// 收藏箱域页面测试夹具：内存库装配图、样例条目、页面宿主与 toast 断言。
///
/// 全部离线：数据库用内存库，写路由的 B站传输注入假实现，不发真实网络、
/// 不用真实账号。页面文案一律从 [CollectCopy] 取（与生产同一份快照），
/// 测试里不写中文界面文字。
library;

import 'package:bookmark_hub/bootstrap/bootstrap.dart';
import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/pages/collect/collect.dart';
import 'package:bookmark_hub/ui/cmp_ui.dart';
import 'package:bookmark_hub/write/write.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfiNoIsolate;

import '../../write/executors/test_fixtures.dart';

/// 本域文案表（与页面同一份快照）。
const CollectCopy copy = CollectCopy.standard();

/// 造一条 B站条目；默认收藏条（带 aid，写路由可回读）。
Item buildItem({
  String id = 'bilibili:BV1test:favorite',
  String contentKey = 'bilibili:BV1test',
  SourceType sourceType = SourceType.favorite,
  Platform platform = Platform.bilibili,
  String title = '露营装备清单',
  String? summary,
  String? note,
  String? coverUrl,
  List<String> tags = const <String>[],
  ItemStatus status = ItemStatus.available,
  StateValue favoriteState = StateValue.on,
  StateValue likeState = StateValue.unknown,
  DateTime? collectedAt,
}) {
  final DateTime now = DateTime.utc(2026, 12, 7, 4);
  final bool bilibili = platform == Platform.bilibili;
  return Item(
    id: id,
    contentKey: contentKey,
    sourceType: sourceType,
    platform: platform,
    nativeId: bilibili ? 'BV1test' : 'q-1',
    title: title,
    summary: summary,
    note: note,
    coverUrl: coverUrl,
    tags: tags,
    url: bilibili
        ? 'https://www.bilibili.com/video/BV1test'
        : 'https://www.zhihu.com/question/1/answer/1',
    jumpUrl: 'bilibili://video/BV1test',
    authorName: '测试作者',
    collectedAt: collectedAt ?? now,
    timeConfidence: TimeConfidence.exact,
    sourceFolderId: bilibili ? '49185198' : null,
    sourceFolderName: bilibili ? '默认收藏夹' : null,
    status: status,
    favoriteState: favoriteState,
    likeState: likeState,
    importedAt: now,
    lastSeenAt: now,
    importBatchId: 'batch-1',
    extra: bilibili ? <String, Object?>{'aid': '80433022'} : null,
  );
}

/// 造一条点赞行（同一 contentKey 的第二来源，点赞可写）。
Item buildLikeRow({
  String contentKey = 'bilibili:BV1test',
  String title = '露营装备清单',
}) => buildItem(
  id: '$contentKey:like',
  contentKey: contentKey,
  sourceType: SourceType.like,
  title: title,
  favoriteState: StateValue.unknown,
  likeState: StateValue.off,
);

/// 造一条知乎条目（没有写能力，只有分享入口）。
Item buildZhihuItem() => buildItem(
  id: 'zhihu:q-1:favorite',
  contentKey: 'zhihu:q-1',
  platform: Platform.zhihu,
  title: '测试回答',
  likeState: StateValue.unknown,
);

/// 打开内存库装配图；默认注入可用凭证，写路由不会因缺凭证失败。
///
/// 必须用 [databaseFactoryFfiNoIsolate]：默认的 `databaseFactoryFfi` 把
/// 数据库放进后台 isolate，靠真实事件循环回消息；widget 测试跑在假时钟里，
/// 消息永远等不到，页面首次加载会死等。
Future<AppGraph> openGraph({
  BiliWriteTransport? transport,
  WritePolicyGate? gate,
}) => AppGraph.openInMemory(
  factory: databaseFactoryFfiNoIsolate,
  cookieSource: <String, String?>{
    'bilibili': 'SESSDATA=fake-sessdata; bili_jct=fake-csrf-token',
  },
  bilibiliTransport: transport ?? FakeBiliWriteTransport(),
  writePolicyGate: gate,
);

/// 把页面放进宿主：亮色主题 + Scaffold（toast 需要 ScaffoldMessenger）。
Widget hostPage(Widget page) => MaterialApp(
  theme: buildCmpLightTheme(),
  home: Scaffold(body: page),
);

/// 视口只放大一次（每个测试文件一个进程）：反复设置/重置会让 Flutter 在
/// teardown 与下一帧之间重建根节点，触发 view.dart 的 renderObject.child 断言。
bool _viewSized = false;

/// 按桌面尺寸把页面挂到宿主：视口 1200×900，避免页面被 600 高的默认视口裁掉。
Future<void> pumpPage(WidgetTester tester, Widget page) async {
  if (!_viewSized) {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    _viewSized = true;
  }
  await tester.pumpWidget(hostPage(page));
}

/// 等页面首次加载完成（内存库读取走微任务/定时器）。
Future<void> settle(WidgetTester tester) async {
  await tester.pumpAndSettle();
}

/// 条目操作行里的按钮（收藏 / 点赞 / 分享）——「点赞」这类词在筛选条、
/// 来源角标、操作行里都出现，定位要限定在操作行内。
Finder opButton(String label) => find.descendant(
  of: find.byType(CollectEntryOps),
  matching: find.widgetWithText(CmpOpButton, label),
);

/// 快捷筛选条上的某个筛选项。
Finder filterChip(String label) =>
    find.widgetWithText(CollectFilterChip, label);

/// 断言 toast 出现后让它自然过期，避免测试结束时残留定时器。
Future<void> expectToast(WidgetTester tester, String text) async {
  await tester.pumpAndSettle();
  expect(find.text(text), findsOneWidget, reason: 'toast 可见：$text');
  await tester.pump(const Duration(seconds: 3));
  await tester.pumpAndSettle();
}

/// 断言某个 toast 文案没有出现（结果未知不当作成功等负断言）。
void expectNoToast(String text) {
  expect(find.text(text), findsNothing, reason: '不应出现 toast：$text');
}
