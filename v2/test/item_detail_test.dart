import 'package:flutter_test/flutter_test.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_icons.dart';

import 'package:bookmarkhub_android/features/inbox/detail_strings.dart';
import 'package:bookmarkhub_android/features/inbox/entry_detail_models.dart';
import 'package:bookmarkhub_android/features/inbox/entry_detail_page.dart';

EntryDetail _entry({
  String title = '一条收藏',
  String author = '作者甲',
  String summary = '摘要',
  String? cover,
  List<String> tags = const <String>[],
  String note = '',
  DateTime? collectedAt,
  bool timeUnknown = false,
  String url = 'https://example.com/item/1',
  String scheme = '',
  bool gone = false,
  bool commentsAvailable = false,
  bool commentsFailed = false,
  List<DetailSyncUnit> units = const <DetailSyncUnit>[],
}) {
  return EntryDetail(
    title: title,
    platform: 'B站',
    author: author,
    summary: summary,
    coverUrl: cover,
    tags: tags,
    note: note,
    collectedAt: collectedAt,
    timeUnknown: timeUnknown,
    url: url,
    scheme: scheme,
    gone: gone,
    commentsAvailable: commentsAvailable,
    commentsFailed: commentsFailed,
    syncUnits: units,
  );
}

Future<void> _pump(
  WidgetTester tester,
  EntryDetail entry, {
  DevicePlatform device = DevicePlatform.android,
  bool offline = false,
  bool appInstalled = true,
  Future<void> Function(String)? openBrowser,
  Future<void> Function(String)? openScheme,
  VoidCallback? openSearch,
  Future<void> Function(String)? copy,
}) async {
  await tester.pumpWidget(
    FluentApp(
      key: UniqueKey(),
      theme: buildFluentLightTheme(),
      home: EntryDetailPage(
        entry: entry,
        device: device,
        offline: offline,
        appInstalled: appInstalled,
        onOpenBrowser: openBrowser,
        onOpenScheme: openScheme,
        onOpenSearch: openSearch,
        onCopyLink: copy,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('评论接口未接入：评论 tab 隐藏，不出现空 tab', (WidgetTester tester) async {
    await _pump(tester, _entry());
    expect(find.text(tabContent), findsOneWidget);
    expect(find.text(tabComments), findsNothing);
    expect(find.text(tabOriginal), findsOneWidget);
  });

  testWidgets('评论可用时三 tab 齐全，切到评论显示空态', (WidgetTester tester) async {
    await _pump(tester, _entry(commentsAvailable: true));
    expect(find.text(tabComments), findsOneWidget);
    await tester.tap(find.text(tabComments));
    await tester.pumpAndSettle();
    expect(find.text(emptyCommentsTitle), findsOneWidget);
  });

  testWidgets('无链接时原平台 tab 整块隐藏', (WidgetTester tester) async {
    await _pump(tester, _entry(url: '', scheme: ''));
    expect(find.text(tabOriginal), findsNothing);
    // 只剩内容 tab 时不渲染 TabBar，页面仍显示内容。
    expect(find.text('一条收藏'), findsWidgets);
  });

  testWidgets('PC：只有浏览器一条路，按钮文案「在浏览器打开」并带说明', (WidgetTester tester) async {
    String? opened;
    await _pump(
      tester,
      _entry(scheme: 'bilibili://video/1'),
      device: DevicePlatform.pc,
      openBrowser: (String url) async => opened = url,
    );
    await tester.tap(find.text(tabOriginal));
    await tester.pumpAndSettle();
    expect(find.text('在浏览器打开'), findsOneWidget);
    expect(find.text(detailBrowserNote), findsOneWidget);

    await tester.tap(find.text('在浏览器打开'));
    await tester.pumpAndSettle();
    expect(opened, 'https://example.com/item/1');
  });

  testWidgets('安卓：scheme 优先；未装 App 静默回退浏览器不弹失败', (WidgetTester tester) async {
    String? schemeUsed;
    String? browserUsed;
    await _pump(
      tester,
      _entry(url: 'https://example.com/item/1', scheme: 'bilibili://video/1'),
      openScheme: (String scheme) async {
        schemeUsed = scheme;
        throw StateError('未安装 App');
      },
      openBrowser: (String url) async => browserUsed = url,
    );
    await tester.tap(find.text(tabOriginal));
    await tester.pumpAndSettle();

    expect(find.text(btnOpenPlatform), findsOneWidget);
    await tester.tap(find.text(btnOpenPlatform));
    await tester.pumpAndSettle();

    expect(schemeUsed, 'bilibili://video/1');
    expect(browserUsed, 'https://example.com/item/1');
    expect(find.text(failOpenPlatform), findsNothing);
  });

  testWidgets('安卓离线且未装 App：主按钮禁用并给说明，复制链接仍可用', (WidgetTester tester) async {
    await _pump(
      tester,
      _entry(url: 'https://example.com/item/1', scheme: 'bilibili://video/1'),
      offline: true,
      appInstalled: false,
    );
    await tester.tap(find.text(tabOriginal));
    await tester.pumpAndSettle();

    final FilledButton button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, btnOpenPlatform),
    );
    expect(button.onPressed, isNull);
    expect(find.text(offlineOpenPlatform), findsOneWidget);
    expect(find.text(btnCopyLink), findsOneWidget);
  });

  testWidgets('已失效：主按钮换成「打开平台搜索页」并说明', (WidgetTester tester) async {
    bool search = false;
    await _pump(tester, _entry(gone: true), openSearch: () => search = true);
    await tester.tap(find.text(tabOriginal));
    await tester.pumpAndSettle();

    expect(find.text(detailOpenSearch), findsOneWidget);
    expect(find.text(detailOpenSearchNote), findsOneWidget);
    expect(find.text(btnOpenPlatform), findsNothing);

    await tester.tap(find.text(detailOpenSearch));
    await tester.pump(const Duration(milliseconds: 200));
    expect(search, isTrue);
  });

  testWidgets('只有 scheme 没有网页链接：PC 主按钮禁用并说明无可用打开方式', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      _entry(url: '', scheme: 'bilibili://video/1'),
      device: DevicePlatform.pc,
    );
    await tester.tap(find.text(tabOriginal));
    await tester.pumpAndSettle();

    final FilledButton button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, btnOpenPlatform),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(button.onPressed, isNull);
    expect(find.text(failOpenPlatformUnsupported), findsOneWidget);
  });

  testWidgets('复制链接：回调收到链接并给成功提示', (WidgetTester tester) async {
    String? copied;
    await _pump(
      tester,
      _entry(title: '某条目'),
      copy: (String text) async => copied = text,
    );
    await tester.tap(find.text(tabOriginal));
    await tester.pumpAndSettle();
    await tester.tap(find.text(btnCopyLink));
    await tester.pumpAndSettle();

    expect(copied, 'https://example.com/item/1');
    expect(find.text(toastLinkCopied('某条目')), findsOneWidget);
  });

  testWidgets('内容 tab 降级：缺作者/摘要不显示该行，时间未知显示「平台未提供」', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _entry(author: '', summary: '', timeUnknown: true));
    expect(find.textContaining('作者：'), findsNothing);
    expect(find.text('摘要'), findsNothing);
    expect(find.textContaining(timeUnknown), findsOneWidget);
    expect(find.byIcon(V2Icons.photo), findsOneWidget);
    expect(find.text(emptySyncUnitsTitle), findsOneWidget);
    expect(find.text(emptySyncUnitsDesc), findsOneWidget);
  });
}
