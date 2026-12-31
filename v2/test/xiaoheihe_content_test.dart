import 'dart:convert';

import 'package:bookmarkhub_android/domain/content/content_source.dart';
import 'package:bookmarkhub_android/domain/content/content_document.dart';
import 'package:bookmarkhub_android/data/content/xiaoheihe_content.dart';
import 'package:bookmarkhub_android/features/reader/zhihu_reader_page.dart';
import 'package:bookmarkhub_android/core/http_transport.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/in_memory_content_cache.dart';

class _QueueTransport implements HttpTransport {
  _QueueTransport(this.responses);

  final List<HttpTextResponse> responses;
  final List<Uri> requests = <Uri>[];

  @override
  Future<HttpTextResponse> get(
    Uri url, {
    Map<String, String> headers = const <String, String>{},
  }) async {
    requests.add(url);
    if (responses.isEmpty) throw StateError('没有更多假响应');
    return responses.removeAt(0);
  }
}

class _FakeContentSource implements ContentSource {
  _FakeContentSource(this.doc);

  final ContentDocument doc;

  @override
  Future<ContentDocument?> cached(String itemId) async => null;

  @override
  Future<ContentDocument> fetch(ContentTarget target) async => doc;
}

void main() {
  const String cookie = 'heybox_id=555; user_pkey=TOKEN';
  const String nonce = '0123456789ABCDEF0123456789ABCDEF';
  final DateTime fixedTime = DateTime.fromMillisecondsSinceEpoch(
    1790000000 * 1000,
    isUtc: true,
  );

  Map<String, Object?> treeResponse({required String text}) =>
      <String, Object?>{
        'status': 'ok',
        'result': <String, Object?>{
          'link': <String, Object?>{
            'linkid': '201652475',
            'title': '简历写得像岗位说明书',
            'create_at': 1798614619,
            'modify_at': 1798622018,
            'link_award_num': 12,
            'comment_num': 3,
            'text': text,
            'user': <String, Object?>{
              'username': '作者甲',
              'heybox_id': '555',
              'description': '个人简介',
              'avatar_url': 'https://cdn.max-c.com/avatar.png',
            },
          },
        },
      };

  group('XiaoheiheContentClient', () {
    test('解析 link.tree 正文、作者、互动与时间，且不重复渲染图片', () async {
      final List<Map<String, Object?>> blocks = <Map<String, Object?>>[
        <String, Object?>{
          'type': 'html',
          'text':
              '<p>第一段正文</p>'
              '<p><img data-original="https://imgheybox.max-c.com/a/thumb.png" '
              'data-width="1280" data-height="720"/></p>'
              '<h2>小标题</h2>',
        },
        <String, Object?>{
          'type': 'img',
          'url': 'https://imgheybox1.max-c.com/a/thumb.png?x=1',
          'width': '1280',
          'height': '720',
        },
      ];
      final _QueueTransport transport = _QueueTransport(<HttpTextResponse>[
        HttpTextResponse(
          statusCode: 200,
          body: jsonEncode(treeResponse(text: jsonEncode(blocks))),
        ),
      ]);
      final XiaoheiheContentClient client = XiaoheiheContentClient(
        transport: transport,
        cookie: cookie,
        clock: () => fixedTime,
        nonceFactory: () => nonce,
      );
      final ContentDocument doc = await client.fetch(
        const ContentTarget(
          itemId: 'row-1',
          nativeId: '201652475',
          contentType: 'link',
        ),
      );
      expect(transport.requests.single.host, 'api.xiaoheihe.cn');
      expect(transport.requests.single.path, '/bbs/app/link/tree');
      expect(transport.requests.single.queryParameters['link_id'], '201652475');
      expect(transport.requests.single.queryParameters['heybox_id'], '555');
      expect(transport.requests.single.queryParameters['hkey'], isNotEmpty);

      expect(doc.platform, 'xiaoheihe');
      expect(doc.title, '简历写得像岗位说明书');
      expect(doc.author.name, '作者甲');
      expect(doc.author.headline, '个人简介');
      expect(doc.author.url, 'https://www.xiaoheihe.cn/app/user/profile/555');
      expect(doc.metrics.voteCount, 12);
      expect(doc.metrics.commentCount, 3);
      expect(doc.publishedAt, isNotNull);
      expect(doc.contentStatus, 'full');
      expect(
        doc.blocks.whereType<ParagraphBlock>().any(
          (ParagraphBlock p) =>
              p.spans.map((ContentSpan s) => s.text).join().contains('第一段正文'),
        ),
        isTrue,
      );
      expect(doc.blocks.whereType<HeadingBlock>().single.text, '小标题');
      // HTML 已含图片时忽略独立 img 块，避免同一张图出现两次。
      expect(doc.blocks.whereType<ImageBlock>(), hasLength(1));
    });

    test('HTML 无图片时使用独立 img 块补齐', () async {
      final _QueueTransport transport = _QueueTransport(<HttpTextResponse>[
        HttpTextResponse(
          statusCode: 200,
          body: jsonEncode(
            treeResponse(
              text: jsonEncode(<Map<String, Object?>>[
                <String, Object?>{'type': 'html', 'text': '<p>只有文字</p>'},
                <String, Object?>{
                  'type': 'img',
                  'url': 'https://imgheybox1.max-c.com/a/thumb.png?x=1',
                  'width': '1280',
                  'height': '720',
                },
              ]),
            ),
          ),
        ),
      ]);
      final XiaoheiheContentClient client = XiaoheiheContentClient(
        transport: transport,
        cookie: cookie,
      );
      final ContentDocument doc = await client.fetch(
        const ContentTarget(itemId: 'row-1', nativeId: '201652475'),
      );
      final ImageBlock image = doc.blocks.whereType<ImageBlock>().single;
      expect(image.url, 'https://imgheybox1.max-c.com/a/thumb.png?x=1');
      expect(image.width, 1280);
    });

    test('无 Cookie 直接按登录失效处理，不发请求', () async {
      final _QueueTransport transport = _QueueTransport(
        const <HttpTextResponse>[],
      );
      final XiaoheiheContentClient client = XiaoheiheContentClient(
        transport: transport,
        cookie: '',
      );
      await expectLater(
        client.fetch(const ContentTarget(itemId: 'row-1', nativeId: '1')),
        throwsA(
          isA<ContentException>().having(
            (ContentException e) => e.kind,
            'kind',
            ContentFailureKind.authRequired,
          ),
        ),
      );
      expect(transport.requests, isEmpty);
    });

    test('服务层按 itemId 读写缓存', () async {
      final InMemoryContentCache cache = InMemoryContentCache();
      final _QueueTransport transport = _QueueTransport(<HttpTextResponse>[
        HttpTextResponse(
          statusCode: 200,
          body: jsonEncode(
            treeResponse(
              text: jsonEncode(<Map<String, Object?>>[
                <String, Object?>{'type': 'html', 'text': '<p>缓存正文</p>'},
              ]),
            ),
          ),
        ),
      ]);
      final XiaoheiheContentService service = XiaoheiheContentService(
        cache: cache,
        transport: transport,
        cookieOverride: cookie,
      );
      expect(await service.cached('row-1'), isNull);
      final ContentDocument doc = await service.fetch(
        const ContentTarget(itemId: 'row-1', nativeId: '201652475'),
      );
      expect(doc.title, '简历写得像岗位说明书');
      expect((await service.cached('row-1'))?.title, '简历写得像岗位说明书');
    });
  });

  testWidgets('小黑盒阅读页展示正文与平台徽标', (WidgetTester tester) async {
    const ContentDocument doc = ContentDocument(
      platform: 'xiaoheihe',
      contentType: 'link',
      title: '简历写得像岗位说明书',
      author: ContentAuthor(name: '作者甲'),
      blocks: <ContentBlock>[
        ParagraphBlock(<ContentSpan>[ContentSpan(text: '第一段正文')]),
      ],
      sourceUrl: 'https://www.xiaoheihe.cn/app/bbs/link/201652475',
      publishedAt: '2026-12-30T09:10:19.000Z',
    );
    await tester.pumpWidget(
      FluentApp(
        theme: buildFluentLightTheme(),
        home: ZhihuReaderPage(
          entry: const FavEntry(
            rowId: 'row-1',
            id: '201652475',
            title: '简历写得像岗位说明书',
            platform: '小黑盒',
            platformKey: 'xiaoheihe',
            url: 'https://www.xiaoheihe.cn/app/bbs/link/201652475',
            collectedAt: null,
          ),
          platform: ReaderPlatform.xiaoheihe,
          contentSource: _FakeContentSource(doc),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('小黑盒帖子'), findsOneWidget);
    expect(find.textContaining('第一段正文'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('detail-rename-title')),
      findsNothing,
    );
  });
}
