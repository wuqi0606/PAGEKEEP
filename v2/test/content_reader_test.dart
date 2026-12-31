import 'dart:convert';
import 'dart:io';

import 'package:bookmarkhub_android/domain/content/content_source.dart';
import 'package:bookmarkhub_android/domain/content/content_document.dart';
import 'package:bookmarkhub_android/data/content/html_blocks.dart';
import 'package:bookmarkhub_android/domain/platform/identity.dart';
import 'package:bookmarkhub_android/data/content/zhihu_content.dart';
import 'package:bookmarkhub_android/features/reader/zhihu_reader_page.dart';
import 'package:bookmarkhub_android/features/reader/zhihu_reader_strings.dart';
import 'package:bookmarkhub_android/features/inbox/entry_detail_models.dart';
import 'package:bookmarkhub_android/core/http_transport.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bookmarkhub_android/domain/auth/credential_store.dart';
import 'support/in_memory_content_cache.dart';

class _FakeTransport implements HttpTransport {
  _FakeTransport(this.response);
  HttpTextResponse response;
  Object? error;
  final List<Uri> requests = <Uri>[];

  @override
  Future<HttpTextResponse> get(
    Uri uri, {
    Map<String, String> headers = const <String, String>{},
  }) async {
    requests.add(uri);
    if (error != null) throw error!;
    return response;
  }
}

class _FakeCredentials implements CredentialStore {
  _FakeCredentials(this.cookie);
  String? cookie;

  @override
  Future<String?> loadCookie(String platform) async =>
      platform == 'zhihu' ? cookie : null;
}

class _FakeZhihuSource implements ZhihuContentSource {
  _FakeZhihuSource({this.fetched, this.error});
  ContentDocument? initial;
  ContentDocument? fetched;
  Object? error;
  int fetchCalls = 0;

  @override
  Future<ContentDocument?> cached(String itemId) async => initial;

  @override
  Future<ContentDocument> fetch(ContentTarget target) async {
    fetchCalls++;
    if (error != null) throw error!;
    return fetched ?? initial!;
  }
}

FavEntry _zhihuEntry({String title = '如何看待「e分之1」这种说法？'}) => FavEntry(
  rowId: 'row-1',
  id: '123456',
  title: title,
  authorName: '张三',
  summary: '这是同步下来的摘要。',
  platform: '知乎',
  platformKey: 'zhihu',
  url: 'https://www.zhihu.com/question/100/answer/123456',
  contentType: 'answer',
  questionId: '100',
  sourceFolderName: '收藏夹',
  collectedAt: DateTime(2026, 12, 30, 12, 30),
  tags: const <String>['阅读', '认知'],
  note: '本地备注内容',
);

ContentDocument _doc() => ContentDocument(
  platform: 'zhihu',
  contentType: 'answer',
  title: '如何看待「e分之1」这种说法？',
  author: const ContentAuthor(name: '张三', headline: '数学爱好者'),
  metrics: const ContentMetrics(voteCount: 42, commentCount: 7),
  blocks: ZhihuHtmlParser.parse(
    '<p>第一段正文，包含<b>加粗</b>与<a href="https://example.com">链接</a>。</p>'
    '<blockquote><p>被引用的一段话。</p></blockquote>'
    '<pre><code>code line</code></pre>'
    '<ul><li>列表项一</li><li>列表项二</li></ul>'
    '<h2>一个小标题</h2>',
  ),
  sourceUrl: 'https://www.zhihu.com/question/100/answer/123456',
  publishedAt: '2026-12-29T10:00:00Z',
);

void main() {
  test('ContentDocument JSON 往返保留全部内容块', () {
    final ContentDocument doc = _doc();
    final ContentDocument restored = ContentDocument.fromJson(
      jsonDecode(jsonEncode(doc.toJson())) as Map<String, dynamic>,
    );
    expect(restored.title, '如何看待「e分之1」这种说法？');
    expect(restored.blocks.whereType<ParagraphBlock>(), isNotEmpty);
    expect(restored.blocks.whereType<QuoteBlock>(), isNotEmpty);
    expect(restored.blocks.whereType<CodeBlock>(), isNotEmpty);
    expect(restored.blocks.whereType<ListBlock>(), isNotEmpty);
    expect(restored.blocks.whereType<HeadingBlock>(), isNotEmpty);
    expect(restored.metrics.voteCount, 42);
    expect(restored.metrics.commentCount, 7);
    expect(restored.readMinutes, greaterThanOrEqualTo(1));
  });

  test('知乎 HTML 解析保留段落、引用、代码、列表与标题', () {
    final List<ContentBlock> blocks = ZhihuHtmlParser.parse(
      '<div class="RichText"><p>正文<br>换行</p><h2>小标题</h2>'
      '<blockquote>引用内容</blockquote><pre><code>void main() {}</code></pre>'
      '<ol><li>一</li><li>二</li></ol>'
      '<figure><img data-original="https://pic.example.com/a.jpg"><figcaption>图注</figcaption></figure>'
      '<script>bad()</script></div>',
    );
    expect(blocks.length, greaterThanOrEqualTo(6));
    final ParagraphBlock p = blocks.whereType<ParagraphBlock>().first;
    expect(p.spans.map((ContentSpan s) => s.text).join(), contains('换行'));
    final ImageBlock img = blocks.whereType<ImageBlock>().first;
    expect(img.url, 'https://pic.example.com/a.jpg');
    expect(img.caption, '图注');
    expect(blocks.whereType<ListBlock>().first.ordered, isTrue);
    final String all = blocks
        .whereType<ParagraphBlock>()
        .expand((ParagraphBlock b) => b.spans)
        .map((ContentSpan s) => s.text)
        .join();
    expect(all.contains('bad'), isFalse);
  });

  test('标题身份解析按 正文标题 → 问题标题 → 摘要 优先级', () {
    expect(
      resolveZhihuTitle(
        content: const <String, dynamic>{
          'question': <String, dynamic>{'title': '问题标题'},
        },
        object: const <String, dynamic>{'title': '对象标题'},
        summary: '摘要标题',
      ),
      '问题标题',
    );
    expect(
      resolveZhihuTitle(
        content: const <String, dynamic>{'title': '文章标题'},
        object: const <String, dynamic>{'title': '对象标题'},
        summary: '摘要标题',
      ),
      '文章标题',
    );
    expect(
      resolveZhihuTitle(content: const <String, dynamic>{}, summary: '摘要标题'),
      '摘要标题',
    );
  });

  test('知乎正文客户端解析回答正文、作者与互动数据', () async {
    final _FakeTransport transport = _FakeTransport(
      HttpTextResponse(
        statusCode: 200,
        body: jsonEncode(<String, Object?>{
          'content_type': 'answer',
          'content':
              '<p>回答<b>正文</b></p><figure><img src="https://pic.example.com/b.jpg"></figure>',
          'excerpt': '摘要',
          'voteup_count': 99,
          'comment_count': 8,
          'created_time': 1700000000,
          'updated_time': 1700000100,
          'author': <String, Object?>{
            'name': '李四',
            'headline': '答主签名',
            'avatar_url_template': 'https://pic.example.com/{size}.jpg',
          },
          'question': <String, Object?>{'id': 100, 'title': '原问题标题'},
        }),
      ),
    );
    final ZhihuContentClient client = ZhihuContentClient(
      transport: transport,
      cookie: 'z_c0=token',
    );
    final ContentDocument doc = await client.fetch(
      const ZhihuContentTarget(
        itemId: 'row-1',
        nativeId: '123456',
        contentType: 'answer',
        questionId: '100',
      ),
    );
    expect(doc.title, '原问题标题');
    expect(doc.author.name, '李四');
    expect(doc.author.avatarUrl, 'https://pic.example.com/xl.jpg');
    expect(doc.metrics.voteCount, 99);
    expect(doc.metrics.commentCount, 8);
    expect(doc.blocks.whereType<ParagraphBlock>(), isNotEmpty);
    expect(doc.blocks.whereType<ImageBlock>(), isNotEmpty);
    expect(doc.contentStatus, 'full');
    expect(doc.sourceUrl, 'https://www.zhihu.com/question/100/answer/123456');
    expect(
      transport.requests.single.toString(),
      contains('/api/v4/answers/123456'),
    );
  });

  test('知乎正文客户端映射登录失效、风控与网络错误', () async {
    final _FakeTransport transport = _FakeTransport(
      const HttpTextResponse(statusCode: 200, body: '{}'),
    );
    final ZhihuContentClient client = ZhihuContentClient(
      transport: transport,
      cookie: 'z_c0=token',
    );
    const ZhihuContentTarget target = ZhihuContentTarget(
      itemId: 'row-1',
      nativeId: '1',
      contentType: 'answer',
    );
    transport.response = const HttpTextResponse(statusCode: 401, body: '');
    await expectLater(
      client.fetch(target),
      throwsA(
        isA<ZhihuContentException>().having(
          (ZhihuContentException e) => e.kind,
          'kind',
          ZhihuContentFailureKind.authRequired,
        ),
      ),
    );
    transport.response = const HttpTextResponse(statusCode: 403, body: '');
    await expectLater(
      client.fetch(target),
      throwsA(
        isA<ZhihuContentException>().having(
          (ZhihuContentException e) => e.kind,
          'kind',
          ZhihuContentFailureKind.riskControl,
        ),
      ),
    );
    transport.error = const SocketException('offline');
    await expectLater(
      client.fetch(target),
      throwsA(
        isA<ZhihuContentException>().having(
          (ZhihuContentException e) => e.kind,
          'kind',
          ZhihuContentFailureKind.network,
        ),
      ),
    );
  });

  test('知乎正文服务读写 SQLite 内容缓存', () async {
    final InMemoryContentCache cache = InMemoryContentCache();
    final _FakeTransport transport = _FakeTransport(
      HttpTextResponse(
        statusCode: 200,
        body: jsonEncode(<String, Object?>{
          'content_type': 'answer',
          'content': '<p>服务正文</p>',
          'voteup_count': 1,
          'comment_count': 2,
          'question': <String, Object?>{'title': '服务问题'},
        }),
      ),
    );
    final ZhihuContentService service = ZhihuContentService(
      cache: cache,
      credentials: _FakeCredentials('z_c0=token'),
      transport: transport,
    );
    const ZhihuContentTarget target = ZhihuContentTarget(
      itemId: 'row-1',
      nativeId: '123456',
      questionId: '100',
      contentType: 'answer',
      fallbackTitle: '兜底标题',
    );
    expect(await service.cached('row-1'), isNull);
    final ContentDocument first = await service.fetch(target);
    expect(first.title, '服务问题');
    expect((await service.cached('row-1'))?.title, '服务问题');
    final ContentDocument second = await service.fetch(target);
    expect(second.title, '服务问题');
    expect(transport.requests.length, 2);
  });

  testWidgets('知乎阅读页离线先展示摘要，抓取成功后渲染正文与收藏信息', (WidgetTester tester) async {
    final _FakeZhihuSource source = _FakeZhihuSource(
      fetched: _doc(),
      error: const ZhihuContentException(ZhihuContentFailureKind.network),
    );
    await tester.pumpWidget(
      FluentApp(
        theme: buildFluentLightTheme(),
        home: ZhihuReaderPage(entry: _zhihuEntry(), contentSource: source),
      ),
    );
    await tester.pump();
    expect(find.text('这是同步下来的摘要。'), findsOneWidget);
    expect(find.text('收藏信息'), findsOneWidget);
    expect(find.text('收藏夹'), findsWidgets);
    expect(find.text('作者'), findsOneWidget);
    expect(find.text('收藏于'), findsOneWidget);
    expect(find.text('阅读操作'), findsNothing);
    expect(find.text('来源信息'), findsNothing);
    expect(find.textContaining('本地备注内容'), findsOneWidget);
    expect(find.text('备注'), findsOneWidget);
    expect(find.text('阅读'), findsOneWidget);

    source.error = null;
    await tester.tap(
      find.byKey(const ValueKey<String>('zhihu-reader-refresh')),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('第一段正文'), findsOneWidget);
    expect(find.textContaining('被引用的一段话'), findsOneWidget);
    expect(find.textContaining('code line'), findsOneWidget);
    expect(find.text('赞同 42'), findsOneWidget);
    expect(find.text('评论 7'), findsOneWidget);
    expect(find.text('知乎回答'), findsOneWidget);
    expect(find.text('离线缓存'), findsNothing);
  });

  testWidgets('宽屏内嵌阅读：右侧收藏信息栏展示收藏夹、同步单元、标签与备注', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      FluentApp(
        theme: buildFluentLightTheme(),
        home: ZhihuReaderPage(
          entry: _zhihuEntry(),
          embedded: true,
          syncUnits: const <DetailSyncUnit>[
            DetailSyncUnit(name: '我的收藏', itemCount: 5),
          ],
          onClose: () {},
        ),
      ),
    );
    await tester.pump();

    expect(
      find.byKey(const ValueKey<String>('reader-info-panel')),
      findsOneWidget,
    );
    expect(find.text('收藏信息'), findsOneWidget);
    expect(find.text('同步单元'), findsOneWidget);
    expect(find.text('我的收藏'), findsOneWidget);
    expect(find.text('5 条'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('zhihu-reader-copy-link')),
      findsOneWidget,
    );
    expect(find.text('本机信息'), findsNothing);
    expect(find.text('阅读操作'), findsNothing);
    expect(find.text('来源信息'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('阅读页正文可选中并可复制正文纯文本', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final List<MethodCall> clipboardCalls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (MethodCall call) async {
          if (call.method == 'Clipboard.setData') clipboardCalls.add(call);
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.pumpWidget(
      FluentApp(
        theme: buildFluentLightTheme(),
        home: ZhihuReaderPage(
          entry: _zhihuEntry(),
          contentSource: _FakeZhihuSource(fetched: _doc()),
          embedded: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SelectionArea), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey<String>('zhihu-reader-copy-text')),
    );
    await tester.pump();
    expect(clipboardCalls, isNotEmpty);
    final String copied =
        (clipboardCalls.last.arguments as Map<Object?, Object?>)['text']
            as String;
    expect(copied, contains('第一段正文'));
    expect(copied, contains('被引用的一段话'));
    expect(copied, contains('code line'));
    expect(copied, contains('· 列表项一'));
    expect(find.text('正文已复制'), findsOneWidget);
  });

  testWidgets('阅读页选区高亮使用浅色主题色，而不是默认深红', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      FluentApp(
        theme: buildFluentLightTheme(),
        home: ZhihuReaderPage(
          entry: _zhihuEntry(),
          contentSource: _FakeZhihuSource(fetched: _doc()),
          embedded: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final DefaultSelectionStyle style = tester.widget<DefaultSelectionStyle>(
      find
          .ancestor(
            of: find.byType(SelectionArea),
            matching: find.byType(DefaultSelectionStyle),
          )
          .first,
    );
    expect(
      style.selectionColor,
      V2Palette.light.primary.withValues(alpha: 0.22),
    );
    expect(style.cursorColor, V2Palette.light.primary);
  });

  testWidgets('阅读页图片右键菜单提供复制图片和复制图片地址', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final List<MethodCall> clipboardCalls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (MethodCall call) async {
          if (call.method == 'Clipboard.setData') clipboardCalls.add(call);
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    const String imageUrl = 'https://pic.example.com/a.jpg';
    const ContentDocument doc = ContentDocument(
      platform: 'zhihu',
      contentType: 'answer',
      title: '带图片的回答',
      blocks: <ContentBlock>[
        ParagraphBlock(<ContentSpan>[ContentSpan(text: '正文段落')]),
        ImageBlock(url: imageUrl, caption: '配图'),
      ],
    );

    await tester.pumpWidget(
      FluentApp(
        theme: buildFluentLightTheme(),
        home: ZhihuReaderPage(
          entry: _zhihuEntry(),
          contentSource: _FakeZhihuSource(fetched: doc),
          embedded: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final Finder image = find.byKey(
      const ValueKey<String>('reader-image-$imageUrl'),
    );
    expect(image, findsOneWidget);
    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(image),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryButton,
    );
    await tester.pump();
    await gesture.up();
    await tester.pump();

    expect(find.text(zhihuReaderCopyImage), findsOneWidget);
    expect(find.text(zhihuReaderCopyImageLink), findsOneWidget);
    expect(find.text(zhihuReaderCopyTextTooltip), findsNothing);
    expect(find.text(zhihuReaderSelectAll), findsNothing);

    await tester.tap(find.text(zhihuReaderCopyImageLink));
    await tester.pumpAndSettle();
    expect(clipboardCalls, isNotEmpty);
    expect(
      (clipboardCalls.last.arguments as Map<Object?, Object?>)['text'],
      imageUrl,
    );
    expect(find.text(toastImageLinkCopied), findsOneWidget);
    expect(find.text(zhihuReaderCopyImageLink), findsNothing);
  });

  testWidgets('阅读页不提供改标题入口', (WidgetTester tester) async {
    await tester.pumpWidget(
      FluentApp(
        theme: buildFluentLightTheme(),
        home: ZhihuReaderPage(entry: _zhihuEntry()),
      ),
    );
    expect(
      find.byKey(const ValueKey<String>('detail-rename-title')),
      findsNothing,
    );
    expect(find.text('改标题'), findsNothing);
  });
}
