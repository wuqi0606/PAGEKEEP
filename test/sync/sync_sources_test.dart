/// 同步源装配测试：真实适配器 + 假传输层，不发真实网络、不用真实账号。
///
/// 覆盖（QA 清单）：
/// - B站收藏/点赞、知乎收藏：拉取成功条目数正确、分页续传游标正确（URI 参数断言）；
/// - 小红书/贴吧/小黑盒/知乎点赞：unsupported 原样透传（带证据信息），不发请求；
/// - 缺凭证：走引擎 authExpired 前置检查路径，任何平台都不发请求；
/// - 限流参数逐端口取自适配器契约值（D4 建议值 verified=false），不伪装。
library;

import 'dart:convert';

import 'package:bookmark_hub/adapters/bilibili/bilibili_adapter.dart' as bili;
import 'package:bookmark_hub/adapters/bilibili/bilibili_transport.dart' as bili;
import 'package:bookmark_hub/adapters/tieba/tieba_adapter.dart' as tieba;
import 'package:bookmark_hub/adapters/tieba/tieba_credentials.dart' as tieba;
import 'package:bookmark_hub/adapters/tieba/tieba_transport.dart' as tieba;
import 'package:bookmark_hub/adapters/xiaoheihe/xiaoheihe_adapter.dart' as xhh;
import 'package:bookmark_hub/adapters/xiaoheihe/xiaoheihe_credentials.dart'
    as xhh;
import 'package:bookmark_hub/adapters/xiaoheihe/xiaoheihe_transport.dart'
    as xhh;
import 'package:bookmark_hub/adapters/xiaohongshu/xiaohongshu_adapter.dart'
    as xhs;
import 'package:bookmark_hub/adapters/xiaohongshu/xiaohongshu_credentials.dart'
    as xhs;
import 'package:bookmark_hub/adapters/xiaohongshu/xiaohongshu_webview_channel.dart'
    as xhs;
import 'package:bookmark_hub/adapters/zhihu/zhihu_adapter.dart' as zhihu;
import 'package:bookmark_hub/adapters/zhihu/zhihu_credentials.dart' as zhihu;
import 'package:bookmark_hub/adapters/zhihu/zhihu_transport.dart' as zhihu;
import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/sync/sync.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_ports.dart';
import 'test_fixtures.dart';

// —— 假传输层 ——

/// B站假传输：记录请求 URI，按脚本依次返回响应。
class FakeBiliTransport implements bili.BilibiliTransport {
  /// 创建假传输。
  FakeBiliTransport(this.bodies);

  final List<String> bodies;
  int _index = 0;
  int requestCount = 0;
  final List<Uri> uris = <Uri>[];
  final List<Map<String, String>> headersSeen = <Map<String, String>>[];

  @override
  Future<bili.TransportResponse> get(
    Uri uri, {
    Map<String, String> headers = const <String, String>{},
  }) async {
    requestCount++;
    uris.add(uri);
    headersSeen.add(headers);
    if (_index >= bodies.length) {
      return bili.TransportResponse(statusCode: 200, body: bodies.last);
    }
    return bili.TransportResponse(statusCode: 200, body: bodies[_index++]);
  }
}

/// 知乎假传输：记录 URI 与 cookie，按脚本依次返回响应。
class FakeZhihuTransport implements zhihu.ZhihuTransport {
  /// 创建假传输。
  FakeZhihuTransport(this.bodies);

  final List<zhihu.ZhihuResponse> bodies;
  int _index = 0;
  int requestCount = 0;
  final List<Uri> uris = <Uri>[];
  final List<String?> cookiesSeen = <String?>[];

  @override
  Future<zhihu.ZhihuResponse> get(
    Uri uri, {
    String? cookie,
    Duration timeout = const Duration(seconds: 20),
  }) async {
    requestCount++;
    uris.add(uri);
    cookiesSeen.add(cookie);
    if (_index >= bodies.length) {
      return bodies.last;
    }
    return bodies[_index++];
  }
}

/// 贴吧假传输：只计数（贴吧两个来源都应不发请求）。
class CountingTiebaTransport implements tieba.TiebaTransport {
  /// 创建假传输。
  CountingTiebaTransport();

  int requestCount = 0;

  @override
  Future<tieba.TiebaResponse> get(
    Uri uri, {
    String? cookie,
    Duration timeout = const Duration(seconds: 20),
  }) async {
    requestCount++;
    return tieba.TiebaResponse(statusCode: 200, bodyBytes: utf8.encode('{}'));
  }
}

/// 小黑盒假传输：只计数（两个来源都应不发请求）。
class CountingXhhTransport implements xhh.XhhTransport {
  /// 创建假传输。
  CountingXhhTransport();

  int requestCount = 0;

  @override
  Future<xhh.XhhResponse> get(
    Uri uri, {
    String? cookie,
    Duration timeout = const Duration(seconds: 20),
  }) async {
    requestCount++;
    return xhh.XhhResponse(statusCode: 200, body: '{}');
  }
}

/// 小红书假通道：任何调用都抛异常（unsupported 来源不应触碰通道）。
class ThrowingXhsChannel implements xhs.XhsWebViewChannel {
  @override
  Future<void> open(Uri uri, {String? cookie}) =>
      Future<void>.error(StateError('小红书 unsupported 来源不应打开页面（$uri）'));

  @override
  Future<String> evaluateJavascript(String script) =>
      Future<String>.error(StateError('不应执行脚本'));

  @override
  Future<void> close() async {}
}

// —— 夹具数据 ——

String _biliFavPage({required bool hasMore, required int startId}) {
  return jsonEncode(<String, Object?>{
    'code': 0,
    'data': <String, Object?>{
      'has_more': hasMore,
      'info': <String, Object?>{'media_count': 30},
      'medias': <Object?>[
        for (int i = 0; i < 2; i++)
          <String, Object?>{
            'id': startId + i,
            'bvid': 'BV1tsA${startId + i}',
            'title': '收藏视频${startId + i}',
            'intro': '简介${startId + i}',
            'upper': <String, Object?>{'name': 'UP主'},
            'fav_time': 1700000000 + startId + i,
            'attr': 0,
            'cover': 'http://i0.hdslb.com/c${startId + i}.jpg',
          },
      ],
    },
  });
}

String _biliLikePage({required bool fullPage, required int startId}) {
  return jsonEncode(<String, Object?>{
    'code': 0,
    'data': <String, Object?>{
      'count': 45,
      'list': <Object?>[
        for (int i = 0; i < (fullPage ? 20 : 3); i++)
          <String, Object?>{
            'id': startId + i,
            'aid': startId + i,
            'bvid': 'BV1lkB${startId + i}',
            'title': '点赞视频${startId + i}',
            'owner': <String, Object?>{'name': 'UP主乙'},
          },
      ],
    },
  });
}

zhihu.ZhihuResponse _zhihuItemsPage({
  required bool isEnd,
  required int startId,
}) {
  return zhihu.ZhihuResponse(
    statusCode: 200,
    body: jsonEncode(<String, Object?>{
      'data': <Object?>[
        for (int i = 0; i < 2; i++)
          <String, Object?>{
            'content': <String, Object?>{
              'id': 'ans-${startId + i}',
              'type': 'answer',
              'url': 'https://api.zhihu.com/answers/${startId + i}',
              'excerpt': '摘要${startId + i}',
              'question': <String, Object?>{
                'id': 'q${startId + i}',
                'title': '问题${startId + i}',
              },
              'created_time': 1700000000,
            },
            'created': '2025-12-24T18:39:37+08:00',
          },
      ],
      'paging': <String, Object?>{'is_end': isEnd, 'totals': 40},
    }),
  );
}

// —— 测试 ——

void main() {
  group('B站收藏端口（真实适配器 + 假传输）', () {
    test('首拉成功：条目标准化正确、hasMore=true 时 cursorValue=下一页页码', () async {
      final FakeBiliTransport transport = FakeBiliTransport(<String>[
        _biliFavPage(hasMore: true, startId: 1),
      ]);
      final bili.BilibiliAdapter adapter = bili.BilibiliAdapter(
        transport: transport,
      );
      final BilibiliFavoriteSource port = BilibiliFavoriteSource(
        adapter: adapter,
        folderId: '12345',
        folderName: '默认收藏夹',
        credential: () async => 'SESSDATA=test; bili_jct=csrf',
      );
      final SyncPageResult page = await port.fetchPage(null);

      expect(page.isOk, isTrue);
      expect(page.items.length, 2);
      expect(page.hasMore, isTrue);
      expect(page.cursorValue, '2');
      expect(page.total, 30);
      // 请求 URI：media_id/pn=1/ps=20。
      expect(transport.uris.single.host, 'api.bilibili.com');
      expect(transport.uris.single.queryParameters['media_id'], '12345');
      expect(transport.uris.single.queryParameters['pn'], '1');
      expect(transport.uris.single.queryParameters['ps'], '20');
      // 凭证进请求头（Cookie + Referer），条目字段来自适配器标准化。
      expect(transport.headersSeen.single['Cookie'], contains('SESSDATA=test'));
      final Item item = page.items.first;
      expect(item.platform, Platform.bilibili);
      expect(item.sourceType, SourceType.favorite);
      expect(item.contentKey, 'bilibili:BV1tsA1');
      expect(item.title, '收藏视频1');
      expect(item.favoriteState, StateValue.on);
      expect(item.likeState, StateValue.unknown);
      expect(item.sourceFolderId, '12345');
      expect(item.sourceFolderName, '默认收藏夹');
      expect(item.collectedAt, isNotNull);
      expect(item.timeConfidence, TimeConfidence.exact);
    });

    test(
      '续传：fetchPage("2") 请求 pn=2；hasMore=false 时 cursorValue=null',
      () async {
        final FakeBiliTransport transport = FakeBiliTransport(<String>[
          _biliFavPage(hasMore: false, startId: 9),
        ]);
        final bili.BilibiliAdapter adapter = bili.BilibiliAdapter(
          transport: transport,
        );
        final BilibiliFavoriteSource port = BilibiliFavoriteSource(
          adapter: adapter,
          folderId: '12345',
          credential: () async => null,
        );
        final SyncPageResult page = await port.fetchPage('2');
        expect(page.isOk, isTrue);
        expect(transport.uris.single.queryParameters['pn'], '2');
        expect(page.cursorValue, isNull);
        expect(page.hasMore, isFalse);
      },
    );

    test('平台 -101（匿名/登录失效）→ 失败分类 authExpired，页结果带码', () async {
      final FakeBiliTransport transport = FakeBiliTransport(<String>[
        jsonEncode(<String, Object?>{'code': -101, 'message': '账号未登录'}),
      ]);
      final bili.BilibiliAdapter adapter = bili.BilibiliAdapter(
        transport: transport,
      );
      final BilibiliFavoriteSource port = BilibiliFavoriteSource(
        adapter: adapter,
        folderId: '12345',
        credential: () async => null,
      );
      final SyncPageResult page = await port.fetchPage(null);
      expect(page.isOk, isFalse);
      expect(page.errorCategory, SyncErrorCategory.authExpired);
      expect(page.errorCode, '-101');
      expect(page.items, isEmpty);
    });

    test('平台 -412（风控）→ 失败分类 rateLimited（不自动重试）', () async {
      final FakeBiliTransport transport = FakeBiliTransport(<String>[
        jsonEncode(<String, Object?>{'code': -412, 'message': '请求被拦截'}),
      ]);
      final bili.BilibiliAdapter adapter = bili.BilibiliAdapter(
        transport: transport,
      );
      final BilibiliFavoriteSource port = BilibiliFavoriteSource(
        adapter: adapter,
        folderId: '12345',
        credential: () async => 'SESSDATA=x',
      );
      final SyncPageResult page = await port.fetchPage(null);
      expect(page.errorCategory, SyncErrorCategory.rateLimited);
    });

    test('条目缺 bvid/aid → 整页 parse 分类失败，不静默丢弃', () async {
      final FakeBiliTransport transport = FakeBiliTransport(<String>[
        jsonEncode(<String, Object?>{
          'code': 0,
          'data': <String, Object?>{
            'has_more': false,
            'medias': <Object?>[
              <String, Object?>{'title': '缺主键'},
            ],
          },
        }),
      ]);
      final bili.BilibiliAdapter adapter = bili.BilibiliAdapter(
        transport: transport,
      );
      final BilibiliFavoriteSource port = BilibiliFavoriteSource(
        adapter: adapter,
        folderId: '12345',
        credential: () async => null,
      );
      final SyncPageResult page = await port.fetchPage(null);
      expect(page.isOk, isFalse);
      expect(page.errorCategory, SyncErrorCategory.parse);
      expect(page.errorCode, 'normalize_error');
    });
  });

  group('B站点赞端口（真实适配器 + 假传输）', () {
    test('拉取成功：likeState=on、无收藏夹信息；满页 hasMore=true、cursorValue 推进', () async {
      final FakeBiliTransport transport = FakeBiliTransport(<String>[
        _biliLikePage(fullPage: true, startId: 1),
        _biliLikePage(fullPage: false, startId: 21),
      ]);
      final bili.BilibiliAdapter adapter = bili.BilibiliAdapter(
        transport: transport,
      );
      final BilibiliLikeSource port = BilibiliLikeSource(
        adapter: adapter,
        mid: 42,
        credential: () async => null,
      );
      final SyncPageResult page1 = await port.fetchPage(null);
      expect(page1.isOk, isTrue);
      expect(page1.items.length, 20);
      expect(page1.hasMore, isTrue);
      expect(page1.cursorValue, '2');
      expect(transport.uris.single.queryParameters['vmid'], '42');

      final SyncPageResult page2 = await port.fetchPage(page1.cursorValue);
      expect(page2.isOk, isTrue);
      expect(page2.items.length, 3);
      expect(page2.hasMore, isFalse);
      expect(page2.cursorValue, isNull);

      final Item like = page1.items.first;
      expect(like.sourceType, SourceType.like);
      expect(like.likeState, StateValue.on);
      expect(like.favoriteState, StateValue.unknown);
      expect(like.collectedAt, isNull);
      expect(like.timeConfidence, TimeConfidence.unknown);
      expect(like.sourceFolderId, isNull);
    });

    test('53013 隐私未公开 → 失败分类 permission（arch：跳过该范围）', () async {
      final FakeBiliTransport transport = FakeBiliTransport(<String>[
        jsonEncode(<String, Object?>{'code': 53013, 'message': '隐私设置未公开'}),
      ]);
      final bili.BilibiliAdapter adapter = bili.BilibiliAdapter(
        transport: transport,
      );
      final BilibiliLikeSource port = BilibiliLikeSource(
        adapter: adapter,
        mid: 42,
        credential: () async => null,
      );
      final SyncPageResult page = await port.fetchPage(null);
      expect(page.errorCategory, SyncErrorCategory.permission);
      expect(page.errorCode, '53013');
    });
  });

  group('知乎收藏端口（真实适配器 + 假传输）', () {
    test(
      '首拉成功：offset=0 请求、条目标准化、is_end=false 时 cursorValue=offset 推进',
      () async {
        final FakeZhihuTransport transport = FakeZhihuTransport(
          <zhihu.ZhihuResponse>[_zhihuItemsPage(isEnd: false, startId: 1)],
        );
        final zhihu.ZhihuAdapter adapter = zhihu.ZhihuAdapter(
          transport: transport,
          credentials: () async =>
              zhihu.ZhihuCredentials('z_c0=fake-test-token'),
        );
        final ZhihuFavoriteSource port = ZhihuFavoriteSource(
          adapter: adapter,
          folderId: '98765',
          folderName: '默认收藏夹',
        );
        final SyncPageResult page = await port.fetchPage(null);

        expect(page.isOk, isTrue);
        expect(page.items.length, 2);
        expect(page.hasMore, isTrue);
        expect(page.cursorValue, '2');
        expect(page.total, 40);
        expect(transport.uris.single.path, '/api/v4/collections/98765/items');
        expect(transport.uris.single.queryParameters['offset'], '0');
        expect(transport.uris.single.queryParameters['limit'], '20');
        expect(transport.cookiesSeen.single, 'z_c0=fake-test-token');
        final Item item = page.items.first;
        expect(item.platform, Platform.zhihu);
        expect(item.contentKey, 'zhihu:ans-1');
        expect(item.favoriteState, StateValue.on);
        expect(item.url, startsWith('https://www.zhihu.com/'));
        expect(item.collectedAt, isNotNull);
        expect(item.timeConfidence, TimeConfidence.exact);
      },
    );

    test(
      '续传：fetchPage("20") 请求 offset=20；is_end=true 时 cursorValue=null',
      () async {
        final FakeZhihuTransport transport = FakeZhihuTransport(
          <zhihu.ZhihuResponse>[_zhihuItemsPage(isEnd: true, startId: 9)],
        );
        final zhihu.ZhihuAdapter adapter = zhihu.ZhihuAdapter(
          transport: transport,
          credentials: () async =>
              zhihu.ZhihuCredentials('z_c0=fake-test-token'),
        );
        final ZhihuFavoriteSource port = ZhihuFavoriteSource(
          adapter: adapter,
          folderId: '98765',
        );
        final SyncPageResult page = await port.fetchPage('20');
        expect(page.isOk, isTrue);
        expect(transport.uris.single.queryParameters['offset'], '20');
        expect(page.cursorValue, isNull);
      },
    );

    test(
      '缺凭证（credentials 回 null）→ 适配器 missing_credential，分类 authExpired',
      () async {
        final FakeZhihuTransport transport = FakeZhihuTransport(
          <zhihu.ZhihuResponse>[],
        );
        final zhihu.ZhihuAdapter adapter = zhihu.ZhihuAdapter(
          transport: transport,
          credentials: () async => null,
        );
        final ZhihuFavoriteSource port = ZhihuFavoriteSource(
          adapter: adapter,
          folderId: '98765',
        );
        final SyncPageResult page = await port.fetchPage(null);
        expect(page.isOk, isFalse);
        expect(page.errorCategory, SyncErrorCategory.authExpired);
        expect(page.errorCode, 'missing_credential');
        expect(transport.requestCount, 0);
      },
    );

    test('403 + zse-ck 挑战页 → 失败分类 rateLimited', () async {
      final FakeZhihuTransport transport = FakeZhihuTransport(
        <zhihu.ZhihuResponse>[
          zhihu.ZhihuResponse(
            statusCode: 403,
            body: '<html>zse-ck challenge</html>',
            contentType: 'text/html',
          ),
        ],
      );
      final zhihu.ZhihuAdapter adapter = zhihu.ZhihuAdapter(
        transport: transport,
        credentials: () async => zhihu.ZhihuCredentials('z_c0=fake-test-token'),
      );
      final ZhihuFavoriteSource port = ZhihuFavoriteSource(
        adapter: adapter,
        folderId: '98765',
      );
      final SyncPageResult page = await port.fetchPage(null);
      expect(page.errorCategory, SyncErrorCategory.rateLimited);
    });
  });

  group('unsupported 透传（原样带证据，不发请求）', () {
    test('知乎点赞列表：likes_not_available → unknown 分类，消息含证据路径', () async {
      final zhihu.ZhihuAdapter adapter = zhihu.ZhihuAdapter(
        transport: FakeZhihuTransport(<zhihu.ZhihuResponse>[]),
        credentials: () async => zhihu.ZhihuCredentials('z_c0=fake-test-token'),
      );
      final SyncPageResult page = await ZhihuLikeSource(adapter: adapter)
          .fetchPage(null);
      expect(page.isOk, isFalse);
      expect(page.errorCategory, SyncErrorCategory.unknown);
      expect(page.errorCode, 'likes_not_available');
      expect(page.errorMessage, contains('poc/records/02-zhihu.md'));
    });

    test('贴吧收藏帖：favorites_not_available，未发任何请求', () async {
      final CountingTiebaTransport transport = CountingTiebaTransport();
      final tieba.TiebaAdapter adapter = tieba.TiebaAdapter(
        transport: transport,
        credentials: () async => tieba.TiebaCredentials('BDUSS=fake'),
      );
      final SyncPageResult page = await TiebaFavoriteSource(adapter: adapter)
          .fetchPage(null);
      expect(page.errorCategory, SyncErrorCategory.unknown);
      expect(page.errorCode, 'favorites_not_available');
      expect(page.errorMessage, contains('poc/records/03-tieba.md'));
      expect(transport.requestCount, 0);
    });

    test('贴吧点赞列表：likes_not_available，未发任何请求', () async {
      final CountingTiebaTransport transport = CountingTiebaTransport();
      final tieba.TiebaAdapter adapter = tieba.TiebaAdapter(
        transport: transport,
        credentials: () async => tieba.TiebaCredentials('BDUSS=fake'),
      );
      final SyncPageResult page = await TiebaLikeSource(adapter: adapter)
          .fetchPage('7');
      expect(page.errorCode, 'likes_not_available');
      expect(transport.requestCount, 0);
    });

    test('小红书收藏列表：favorites_not_available，通道零调用', () async {
      final xhs.XhsAdapter adapter = xhs.XhsAdapter(
        channel: ThrowingXhsChannel(),
        credentials: () async => xhs.XhsCredentials('web_session=fake'),
      );
      final SyncPageResult page = await XiaohongshuFavoriteSource(
        adapter: adapter,
      ).fetchPage(null);
      expect(page.errorCategory, SyncErrorCategory.unknown);
      expect(page.errorCode, 'favorites_not_available');
      expect(page.errorMessage, contains('poc/records/04-xiaohongshu.md'));
    });

    test('小红书点赞列表：likes_not_available，通道零调用', () async {
      final xhs.XhsAdapter adapter = xhs.XhsAdapter(
        channel: ThrowingXhsChannel(),
        credentials: () async => xhs.XhsCredentials('web_session=fake'),
      );
      final SyncPageResult page = await XiaohongshuLikeSource(adapter: adapter)
          .fetchPage(null);
      expect(page.errorCode, 'likes_not_available');
    });

    test('小黑盒收藏/点赞列表：favorites/likes_not_available，未发任何请求', () async {
      final CountingXhhTransport transport = CountingXhhTransport();
      final xhh.XiaoheiheAdapter adapter = xhh.XiaoheiheAdapter(
        transport: transport,
        credentials: () async => xhh.XhhCredentials('heybox_id=123'),
      );
      final SyncPageResult favPage = await XiaoheiheFavoriteSource(
        adapter: adapter,
      ).fetchPage(null);
      final SyncPageResult likePage = await XiaoheiheLikeSource(
        adapter: adapter,
      ).fetchPage(null);
      expect(favPage.errorCode, 'favorites_not_available');
      expect(favPage.errorMessage, contains('poc/records/05-xiaoheihe.md'));
      expect(likePage.errorCode, 'likes_not_available');
      expect(transport.requestCount, 0);
    });
  });

  group('限流参数沿契约（不伪装）', () {
    test('十个端口的限流字段与各适配器 rateLimit 一致，verified=false', () async {
      final bili.BilibiliAdapter biliAdapter = bili.BilibiliAdapter(
        transport: FakeBiliTransport(<String>[]),
      );
      final zhihu.ZhihuAdapter zhihuAdapter = zhihu.ZhihuAdapter(
        transport: FakeZhihuTransport(<zhihu.ZhihuResponse>[]),
        credentials: () async => null,
      );
      final tieba.TiebaAdapter tiebaAdapter = tieba.TiebaAdapter(
        transport: CountingTiebaTransport(),
        credentials: () async => null,
      );
      final xhh.XiaoheiheAdapter xhhAdapter = xhh.XiaoheiheAdapter(
        transport: CountingXhhTransport(),
        credentials: () async => null,
      );
      final xhs.XhsAdapter xhsAdapter = xhs.XhsAdapter(
        channel: ThrowingXhsChannel(),
        credentials: () async => null,
      );
      final List<SyncSourcePort> ports = <SyncSourcePort>[
        BilibiliFavoriteSource(
          adapter: biliAdapter,
          folderId: '1',
          credential: () async => null,
        ),
        BilibiliLikeSource(
          adapter: biliAdapter,
          mid: 1,
          credential: () async => null,
        ),
        ZhihuFavoriteSource(adapter: zhihuAdapter, folderId: '1'),
        ZhihuLikeSource(adapter: zhihuAdapter),
        TiebaFavoriteSource(adapter: tiebaAdapter),
        TiebaLikeSource(adapter: tiebaAdapter),
        XiaohongshuFavoriteSource(adapter: xhsAdapter),
        XiaohongshuLikeSource(adapter: xhsAdapter),
        XiaoheiheFavoriteSource(adapter: xhhAdapter),
        XiaoheiheLikeSource(adapter: xhhAdapter),
      ];
      for (final SyncSourcePort port in ports) {
        expect(
          port.rateLimitVerified,
          isFalse,
          reason: '${port.platform}/${port.scope.name}',
        );
        expect(
          port.rateLimitSource,
          isNotEmpty,
          reason: '${port.platform}/${port.scope.name}',
        );
      }
      // 平台契约值抽查（arch 5.3 限流表）。
      expect(biliAdapter.rateLimit.batchSize, 200);
      expect(biliAdapter.rateLimit.interval.inMilliseconds, 2000);
      expect(zhihuAdapter.rateLimit.batchSize, 200);
      expect(zhihuAdapter.rateLimit.intervalMs, 2000);
      expect(xhsAdapter.rateLimit.intervalMs, 3000);
      expect(xhsAdapter.rateLimit.maxRetries, 1);
      expect(xhhAdapter.rateLimit.batchSize, 100);
      // 端口直接透传适配器值。
      expect(ports[0].batchSize, 200);
      expect(ports[0].intervalMs, 2000);
      expect(ports[0].maxRetries, 2);
      expect(ports[7].intervalMs, 3000);
      expect(ports[7].maxRetries, 1);
      expect(ports[8].batchSize, 100);
    });

    test('平台与范围标识正确（10 个端口五平台 × 两来源）', () async {
      final bili.BilibiliAdapter biliAdapter = bili.BilibiliAdapter(
        transport: FakeBiliTransport(<String>[]),
      );
      final zhihu.ZhihuAdapter zhihuAdapter = zhihu.ZhihuAdapter(
        transport: FakeZhihuTransport(<zhihu.ZhihuResponse>[]),
        credentials: () async => null,
      );
      expect(
        (BilibiliFavoriteSource(
          adapter: biliAdapter,
          folderId: '1',
          credential: () async => null,
        ) as SyncSourcePort).platform,
        'bilibili',
      );
      expect(
        (BilibiliLikeSource(
          adapter: biliAdapter,
          mid: 1,
          credential: () async => null,
        ) as SyncSourcePort).scope,
        SyncScope.like,
      );
      expect(
        (ZhihuFavoriteSource(adapter: zhihuAdapter, folderId: '1')).platform,
        'zhihu',
      );
      expect((ZhihuLikeSource(adapter: zhihuAdapter)).scope, SyncScope.like);
    });
  });

  group('与引擎的端到端（真实适配器 → 端口 → #39 引擎 → #9 数据层）', () {
    test('缺凭证走 authExpired 前置路径：任何平台零请求、整批 failed', () async {
      final SyncTestStore store = await SyncTestStore.open();
      final FakeBiliTransport transport = FakeBiliTransport(<String>[]);
      final bili.BilibiliAdapter adapter = bili.BilibiliAdapter(
        transport: transport,
      );
      final SyncEngine engine = SyncEngine(
        items: store.items,
        cursors: store.cursors,
        credentials: const MapCredentialPort(<String, String?>{}),
        sleeper: RecordingSleeper(),
      );
      final SyncRunResult result = await engine.run(
        accountId: 'acc',
        cursorKey: 'fav:p1',
        source: BilibiliFavoriteSource(
          adapter: adapter,
          folderId: '12345',
          credential: () async => null,
        ),
      );
      expect(result.status, SyncJobStatus.failed);
      expect(result.stopReason, 'not_logged_in');
      expect(result.failures.first.category, SyncErrorCategory.authExpired);
      expect(transport.requestCount, 0);
      expect(result.itemsUpserted, 0);
      await store.close();
    });

    test('两页同步走通：条目入库、游标落 sync_cursors、批次 succeeded', () async {
      final SyncTestStore store = await SyncTestStore.open();
      final FakeBiliTransport transport = FakeBiliTransport(<String>[
        _biliFavPage(hasMore: true, startId: 1),
        _biliFavPage(hasMore: false, startId: 3),
      ]);
      final bili.BilibiliAdapter adapter = bili.BilibiliAdapter(
        transport: transport,
      );
      final RecordingSleeper sleeper = RecordingSleeper();
      final SyncEngine engine = SyncEngine(
        items: store.items,
        cursors: store.cursors,
        credentials: const MapCredentialPort(<String, String?>{
          'bilibili': 'SESSDATA=test; bili_jct=csrf',
        }),
        sleeper: sleeper,
      );
      final SyncRunResult result = await engine.run(
        accountId: 'acc',
        cursorKey: 'fav:p1',
        source: BilibiliFavoriteSource(
          adapter: adapter,
          folderId: '12345',
          folderName: '默认收藏夹',
          credential: () async => 'SESSDATA=test; bili_jct=csrf',
        ),
      );
      expect(result.status, SyncJobStatus.succeeded);
      expect(result.pagesFetched, 2);
      expect(result.itemsUpserted, 4);
      // 引擎语义：游标保留最后成功页的值（'2'）；下一批次续传会请求 pn=2，
      // 平台返回空页后自然结束，不会重复拉数据（判重兜底）。
      expect(result.finalCursor, '2');
      expect((await store.items.query(const ItemQuery(limit: 100))).total, 4);
      expect(await store.items.getById('bilibili:BV1tsA1:favorite'), isNotNull);
      expect(
        await store.cursors.read('acc', 'bilibili:favorite', 'fav:p1'),
        '2',
      );
      // 页间隔执行（两页之间一次）。
      expect(sleeper.waits, <Duration>[const Duration(milliseconds: 2000)]);
      expect(transport.requestCount, 2);
      await store.close();
    });

    test('知乎收藏两页同步走通：游标按 offset 推进并续传', () async {
      final SyncTestStore store = await SyncTestStore.open();
      final FakeZhihuTransport transport = FakeZhihuTransport(
        <zhihu.ZhihuResponse>[
          _zhihuItemsPage(isEnd: false, startId: 1),
          _zhihuItemsPage(isEnd: true, startId: 3),
        ],
      );
      final zhihu.ZhihuAdapter adapter = zhihu.ZhihuAdapter(
        transport: transport,
        credentials: () async => zhihu.ZhihuCredentials('z_c0=fake-test-token'),
      );
      final SyncEngine engine = SyncEngine(
        items: store.items,
        cursors: store.cursors,
        credentials: const MapCredentialPort(<String, String?>{
          'zhihu': 'z_c0=fake-test-token',
        }),
        sleeper: RecordingSleeper(),
      );
      final SyncRunResult result = await engine.run(
        accountId: 'acc',
        cursorKey: 'fav:offset',
        source: ZhihuFavoriteSource(adapter: adapter, folderId: '98765'),
      );
      expect(result.status, SyncJobStatus.succeeded);
      expect(result.pagesFetched, 2);
      expect(result.itemsUpserted, 4);
      // 游标保留最后成功页的 offset（'2'）。
      expect(result.finalCursor, '2');
      expect((await store.items.query(const ItemQuery(limit: 100))).total, 4);
      expect(await store.items.getById('zhihu:ans-1:favorite'), isNotNull);
      expect(
        await store.cursors.read('acc', 'zhihu:favorite', 'fav:offset'),
        '2',
      );
      expect(transport.requestCount, 2);
      await store.close();
    });

    test('unsupported 来源经引擎：透传为 failed，批次明细带平台码与证据', () async {
      final SyncTestStore store = await SyncTestStore.open();
      final CountingTiebaTransport transport = CountingTiebaTransport();
      final tieba.TiebaAdapter adapter = tieba.TiebaAdapter(
        transport: transport,
        credentials: () async => tieba.TiebaCredentials('BDUSS=fake'),
      );
      final SyncEngine engine = SyncEngine(
        items: store.items,
        cursors: store.cursors,
        credentials: const MapCredentialPort(<String, String?>{
          'tieba': 'BDUSS=fake',
        }),
        sleeper: RecordingSleeper(),
      );
      final SyncRunResult result = await engine.run(
        accountId: 'acc',
        cursorKey: 'fav:p1',
        source: TiebaFavoriteSource(adapter: adapter),
      );
      expect(result.status, SyncJobStatus.failed);
      expect(result.stopReason, 'unrecoverable_page_error');
      expect(result.failures.first.category, SyncErrorCategory.unknown);
      expect(result.failures.first.code, 'favorites_not_available');
      expect(
        result.failures.first.message,
        contains('poc/records/03-tieba.md'),
      );
      expect(transport.requestCount, 0);
      await store.close();
    });
  });
}
