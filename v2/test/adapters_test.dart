import 'package:flutter_test/flutter_test.dart';

import 'package:bookmarkhub_android/data/platform/adapters.dart';

import 'fake_transport.dart';
import 'fixtures.dart';

void main() {
  group('B站适配器（#189 实测端点 + #142 字段映射）', () {
    test('登录态：nav 返回 code=0 判有效，-101 判未登录，-412 判被风控', () async {
      Future<LoginStatus> probe(int code) async {
        final FakeTransport transport = FakeTransport(<(String, FakeResponse)>[
          (
            '/x/web-interface/nav',
            FakeResponse.json(<String, Object?>{'code': code})
          ),
        ]);
        final BilibiliAdapter adapter = BilibiliAdapter(
          transport: transport,
          cookie: 'SESSDATA=x',
          isAndroid: false,
        );
        return adapter.checkLogin();
      }

      expect(await probe(0), LoginStatus.valid);
      expect(await probe(-101), LoginStatus.notLoggedIn);
      expect(await probe(-412), LoginStatus.riskControl);
      expect(await probe(-509), LoginStatus.riskControl);
    });

    test('收藏夹列表：读 id / title / media_count；端点带登录用户的 mid', () async {
      final FakeTransport transport = FakeTransport(<(String, FakeResponse)>[
        ('/x/web-interface/nav', biliNav()),
        (
          '/x/v3/fav/folder/created/list-all',
          biliFolders(<Map<String, Object?>>[
            <String, Object?>{
              'id': 49185198,
              'title': '默认收藏夹',
              'media_count': 236
            },
            <String, Object?>{
              'id': 3193922498,
              'title': '汽车',
              'media_count': 0
            },
          ]),
        ),
      ]);
      final BilibiliAdapter adapter = BilibiliAdapter(
        transport: transport,
        cookie: 'SESSDATA=x',
        isAndroid: false,
      );

      final List<RemoteFolder> folders = await adapter.listFolders();
      expect(folders, hasLength(2));
      expect(folders.first.id, '49185198');
      expect(folders.first.name, '默认收藏夹');
      expect(folders.first.count, 236);
      expect(folders.last.count, 0);
      // 端点必须带登录用户的 mid（传 0 平台会回 code=-400）。
      final Uri foldersUrl = transport.requests.firstWhere(
        (Uri u) => u.toString().contains('/x/v3/fav/folder/created/list-all'),
      );
      expect(foldersUrl.query, 'up_mid=30870698');
    });

    test('夹内条目按 #142 映射成统一字段', () async {
      final FakeTransport transport = FakeTransport(<(String, FakeResponse)>[
        (
          '/x/v3/fav/resource/list',
          biliPage(<Map<String, Object?>>[biliMedia()]),
        ),
      ]);
      final BilibiliAdapter adapter = BilibiliAdapter(
        transport: transport,
        cookie: 'SESSDATA=x',
        isAndroid: false,
      );

      final List<PlatformItem> items = await adapter.fetchItems(
        const RemoteFolder(id: '49185198', name: '默认收藏夹'),
      );
      expect(items, hasLength(1));
      final PlatformItem item = items.single;

      expect(item.platform, 'bilibili');
      expect(item.nativeId, 'BV1WUyjzSEeU');
      expect(item.id, 'bilibili:BV1WUyjzSEeU:favorite');
      expect(item.contentKey, 'bilibili:BV1WUyjzSEeU');
      expect(item.sourceType, 'favorite');
      expect(item.title, '【4K】城市夜景延时');
      expect(item.authorName, '城市影像');
      expect(item.authorUrl, 'https://space.bilibili.com/12345');
      expect(item.coverUrl, 'https://i0.hdslb.com/cover.jpg');
      expect(item.summary, '简介内容');
      expect(item.url, 'https://www.bilibili.com/video/BV1WUyjzSEeU');
      expect(item.collectedAt, '2026-11-25T23:43:30.000Z');
      expect(item.timeConfidence, 'exact');
      expect(item.sourceFolderId, '49185198');
      expect(item.sourceFolderName, '默认收藏夹');
      expect(item.status, 'available');
      expect(item.favoriteState, 'on');
      expect(item.likeState, 'unknown');
      expect(item.extra['attr'], 0);
    });

    test('attr==1 落 status=gone（#142 §3.3 唯一能落失效的平台）', () async {
      final FakeTransport transport = FakeTransport(<(String, FakeResponse)>[
        (
          '/x/v3/fav/resource/list',
          biliPage(<Map<String, Object?>>[biliMedia(attr: 1)]),
        ),
      ]);
      final BilibiliAdapter adapter = BilibiliAdapter(
        transport: transport,
        cookie: 'SESSDATA=x',
        isAndroid: false,
      );
      final List<PlatformItem> items = await adapter.fetchItems(
        const RemoteFolder(id: '1', name: '夹'),
      );
      expect(items.single.status, 'gone');
    });

    test('分页：按 has_more 翻页，条目不重不漏', () async {
      final FakeTransport transport = FakeTransport(<(String, FakeResponse)>[
        (
          'pn=1',
          biliPage(<Map<String, Object?>>[
            biliMedia(bvid: 'BV1'),
            biliMedia(bvid: 'BV2'),
          ], hasMore: true),
        ),
        (
          'pn=2',
          biliPage(<Map<String, Object?>>[
            biliMedia(bvid: 'BV3'),
          ], hasMore: false),
        ),
      ]);
      final BilibiliAdapter adapter = BilibiliAdapter(
        transport: transport,
        cookie: 'SESSDATA=x',
        isAndroid: false,
      );
      final List<PlatformItem> items = await adapter.fetchItems(
        const RemoteFolder(id: '1', name: '夹'),
      );
      expect(items.map((PlatformItem i) => i.nativeId).toList(),
          <String>['BV1', 'BV2', 'BV3']);
      expect(
        transport.requests
            .where((Uri u) => u.toString().contains('/x/v3/fav/resource/list'))
            .length,
        2,
      );
    });

    test('搜索命中词标签从标题里去掉（平台把标题包成 <em>）', () async {
      final FakeTransport transport = FakeTransport(<(String, FakeResponse)>[
        (
          '/x/v3/fav/resource/list',
          biliPage(<Map<String, Object?>>[
            biliMedia(title: '城市<em class="keyword">夜景</em>延时'),
          ]),
        ),
      ]);
      final BilibiliAdapter adapter = BilibiliAdapter(
        transport: transport,
        cookie: 'SESSDATA=x',
        isAndroid: false,
      );
      final List<PlatformItem> items = await adapter.fetchItems(
        const RemoteFolder(id: '1', name: '夹'),
      );
      expect(items.single.title, '城市夜景延时');
    });
  });

  group('知乎适配器（#189 实测：favlists 只要 Cookie）', () {
    test('登录态：/api/v4/me 200 有效、401 未登录、403 被风控', () async {
      Future<LoginStatus> probe(int status) async {
        final FakeTransport transport = FakeTransport(<(String, FakeResponse)>[
          ('/api/v4/me', FakeResponse('{}', statusCode: status)),
        ]);
        final ZhihuAdapter adapter = ZhihuAdapter(
          transport: transport,
          cookie: 'z_c0=x',
          isAndroid: false,
        );
        return adapter.checkLogin();
      }

      expect(await probe(200), LoginStatus.valid);
      expect(await probe(401), LoginStatus.notLoggedIn);
      expect(await probe(403), LoginStatus.riskControl);
    });

    test('收藏夹列表走 favlists 端点（不需要 x-zse-96）', () async {
      final FakeTransport transport = FakeTransport(<(String, FakeResponse)>[
        (
          '/api/v4/me',
          FakeResponse.json(<String, Object?>{'url_token': 'tok-11'}),
        ),
        (
          '/api/v4/members/',
          FakeResponse.json(<String, Object?>{
            'data': <Object?>[
              <String, Object?>{
                'id': 1001,
                'title': '我的收藏',
                'item_count': 2,
                'is_public': true,
              },
              <String, Object?>{
                'id': 1002,
                'title': '私密收藏',
                'item_count': 0,
                'is_public': false,
              },
            ],
          }),
        ),
      ]);
      final ZhihuAdapter adapter = ZhihuAdapter(
        transport: transport,
        cookie: 'z_c0=x',
        isAndroid: false,
      );

      final List<RemoteFolder> folders = await adapter.listFolders();
      expect(folders, hasLength(2));
      expect(folders.first.id, '1001');
      expect(folders.first.name, '我的收藏');
      expect(folders.first.count, 2);
      expect(folders.first.isPublic, isTrue);
      expect(folders.last.isPublic, isFalse);
      // 请求里没有 x-zse-96 之类的签名头，只有 Cookie。
      expect(
        transport.headers.every((Map<String, String> h) =>
            !h.keys.any((String k) => k.contains('zse'))),
        isTrue,
      );
    });

    test('夹内条目按 #142 映射；answer 标题取 question.title，摘要仍保留', () async {
      final FakeTransport transport = FakeTransport(<(String, FakeResponse)>[
        (
          '/api/v4/collections/1001/items',
          FakeResponse.json(<String, Object?>{
            'data': <Object?>[zhihuAnswer()],
            'paging': <String, Object?>{'is_end': true},
          }),
        ),
      ]);
      final ZhihuAdapter adapter = ZhihuAdapter(
        transport: transport,
        cookie: 'z_c0=x',
        isAndroid: false,
      );

      final List<PlatformItem> items = await adapter.fetchItems(
        const RemoteFolder(
          id: '1001',
          name: '我的收藏',
          count: 1,
          isPublic: true,
        ),
      );
      expect(items, hasLength(1));
      final PlatformItem item = items.single;

      expect(item.platform, 'zhihu');
      expect(item.nativeId, '1987230940272013480');
      expect(item.id, 'zhihu:1987230940272013480:favorite');
      expect(item.contentKey, 'zhihu:1987230940272013480');
      // answer 类没有顶层 title，标题取 content.question.title。
      expect(item.title, '如何看待「e分之1」这种说法？');
      expect(
        item.url,
        'https://www.zhihu.com/question/1986615844910932809/answer/1987230940272013480',
      );
      // created_time 是秒级时间戳 → ISO 8601 带时区。
      expect(item.collectedAt, '2025-12-24T10:39:37.000Z');
      expect(item.timeConfidence, 'exact');
      expect(item.authorName, '17岁亚当');
      expect(item.summary, '因为e分之1就是所谓的倒霉常数。');
      expect(item.sourceFolderId, '1001');
      expect(item.sourceFolderName, '我的收藏');
      expect(item.status, 'available');
      expect(item.favoriteState, 'on');
      expect(item.likeState, 'unknown');
    });

    test('文章类优先用 content.title；标题为空时用摘要兜底', () async {
      Future<PlatformItem> fetchOne(Map<String, Object?> raw) async {
        final FakeTransport transport = FakeTransport(<(String, FakeResponse)>[
          (
            '/api/v4/collections/1001/items',
            FakeResponse.json(<String, Object?>{
              'data': <Object?>[raw],
              'paging': <String, Object?>{'is_end': true},
            }),
          ),
        ]);
        final ZhihuAdapter adapter = ZhihuAdapter(
          transport: transport,
          cookie: 'z_c0=x',
          isAndroid: false,
        );
        return (await adapter.fetchItems(
          const RemoteFolder(id: '1001', name: '我的收藏'),
        )).single;
      }

      final PlatformItem article = await fetchOne(zhihuAnswer(
        title: '文章标题',
        questionTitle: '问题标题',
      ));
      expect(article.title, '文章标题');

      final PlatformItem fallback = await fetchOne(zhihuAnswer(
        questionTitle: null,
        excerpt: '知乎回答摘要兜底',
      ));
      expect(fallback.title, '知乎回答摘要兜底');
      expect(fallback.summary, '知乎回答摘要兜底');
    });

    test('缺 questionId 就没有可跳转链接（#142 §5.2 红线：拼不出就不给）', () async {
      final FakeTransport transport = FakeTransport(<(String, FakeResponse)>[
        (
          '/api/v4/collections/1001/items',
          FakeResponse.json(<String, Object?>{
            'data': <Object?>[zhihuAnswer(questionId: null)],
            'paging': <String, Object?>{'is_end': true},
          }),
        ),
      ]);
      final ZhihuAdapter adapter = ZhihuAdapter(
        transport: transport,
        cookie: 'z_c0=x',
        isAndroid: false,
      );
      final List<PlatformItem> items = await adapter.fetchItems(
        const RemoteFolder(id: '1001', name: '我的收藏'),
      );
      expect(items.single.url, isEmpty);
    });
  });

  group('跳转地址（#142 §5）', () {
    test('电脑端 jumpUrl 直接等于 url', () {
      expect(
        buildJumpUrl(
          platform: platformBilibili,
          nativeId: 'BV1',
          url: 'https://www.bilibili.com/video/BV1',
          isAndroid: false,
        ),
        'https://www.bilibili.com/video/BV1',
      );
    });

    test('安卓端优先 APP scheme', () {
      expect(
        buildJumpUrl(
          platform: platformBilibili,
          nativeId: 'BV1',
          url: 'https://www.bilibili.com/video/BV1',
          isAndroid: true,
        ),
        'bilibili://video/BV1',
      );
      expect(
        buildJumpUrl(
          platform: platformZhihu,
          nativeId: '19654321',
          url: 'https://www.zhihu.com/question/1/answer/19654321',
          isAndroid: true,
        ),
        'zhihu://answers/19654321',
      );
    });
  });

  group('时间格式', () {
    test('秒级时间戳转 ISO 8601 带时区', () {
      expect(formatPlatformTime(1795650210), '2026-11-25T23:43:30.000Z');
    });

    test('字符串形式的秒级时间戳按数字解析，不当成超远年份', () {
      expect(
        formatPlatformTime('1575513105'),
        '2019-12-05T02:31:45.000Z',
      );
    });

    test('已是带时区的 ISO 原样保留（#142「不做格式重排」）', () {
      expect(
        formatPlatformTime('2026-11-18T21:32:00+08:00'),
        '2026-11-18T21:32:00+08:00',
      );
    });

    test('拿不到时间是 null，不是空串', () {
      expect(formatPlatformTime(null), isNull);
      expect(formatPlatformTime(''), isNull);
    });
  });
}
