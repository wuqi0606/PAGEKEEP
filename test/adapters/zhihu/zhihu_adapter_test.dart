/// 知乎只读适配器夹具测试：固定 JSON 回放，不发真实网络、不用真实账号。
library;

import 'dart:io';

import 'package:bookmark_hub/adapters/zhihu/zhihu_adapter.dart';
import 'package:bookmark_hub/adapters/zhihu/zhihu_credentials.dart';
import 'package:bookmark_hub/adapters/zhihu/zhihu_models.dart';
import 'package:bookmark_hub/adapters/zhihu/zhihu_result.dart';
import 'package:bookmark_hub/adapters/zhihu/zhihu_transport.dart';
import 'package:bookmark_hub/core/models/item.dart';
import 'package:bookmark_hub/core/models/write_job.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_transport.dart';

const String _fixtures = 'test/adapters/zhihu/fixtures';

String _read(String name) => File('$_fixtures/$name').readAsStringSync();

ZhihuResponse _json(String body, {int status = 200}) => ZhihuResponse(
  statusCode: status,
  body: body,
  contentType: 'application/json',
);

ZhihuResponse _html(String body, {int status = 403}) =>
    ZhihuResponse(statusCode: status, body: body, contentType: 'text/html');

ZhihuAdapter _buildAdapter(
  FakeZhihuTransport transport, {
  ZhihuCredentials? credentials,
}) {
  return ZhihuAdapter(
    transport: transport,
    credentials: () async =>
        credentials ?? ZhihuCredentials('z_c0=fixture; d_c0=fixture'),
    batchIdFactory: () => 'zhihu-batch-fixture',
    clock: () => DateTime.utc(2026, 12, 7, 5),
  );
}

Map<String, ZhihuResponse> _happyPathResponses() {
  return <String, ZhihuResponse>{
    '/api/v4/me': _json(_read('me.json')),
    '/api/v4/members/fixture-user/favlists?offset=0&limit=20': _json(
      _read('folders_page1.json'),
    ),
    '/api/v4/members/fixture-user/favlists?offset=0&limit=1': _json(
      _read('folders_page1.json'),
    ),
    '/api/v4/collections/1001/items?offset=0&limit=20': _json(
      _read('collection_items_page1.json'),
    ),
    '/api/v4/collections/1001/items?offset=0&limit=2': _json(
      _read('collection_items_page1.json'),
    ),
    '/api/v4/collections/1001/items?offset=2&limit=2': _json(
      _read('collection_items_page2.json'),
    ),
  };
}

void main() {
  group('登录态', () {
    test('有效凭证返回 loggedIn=true，账号标识脱敏', () async {
      final FakeZhihuTransport transport = FakeZhihuTransport(
        _happyPathResponses(),
      );
      final ZhihuAdapter adapter = _buildAdapter(transport);

      final AdapterResult<LoginState> result = await adapter.checkLogin();
      expect(result.isOk, isTrue);
      expect(result.value!.loggedIn, isTrue);
      expect(result.value!.accountMasked, startsWith('已脱敏·'));
      // cookie 只在请求头里传递
      expect(transport.lastCookie, contains('z_c0='));
    });

    test('401 返回 notLoggedIn，不抛异常', () async {
      final FakeZhihuTransport transport = FakeZhihuTransport(
        <String, ZhihuResponse>{
          '/api/v4/me': _json(_read('error_401.json'), status: 401),
        },
      );
      final AdapterResult<LoginState> result = await _buildAdapter(transport)
          .checkLogin();
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.notLoggedIn);
    });

    test('缺少 z_c0 时直接返回 notLoggedIn，不发请求', () async {
      final FakeZhihuTransport transport = FakeZhihuTransport(
        <String, ZhihuResponse>{},
      );
      final ZhihuAdapter adapter = _buildAdapter(
        transport,
        credentials: ZhihuCredentials('d_c0=only-device-no-login'),
      );
      final AdapterResult<LoginState> result = await adapter.checkLogin();
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.notLoggedIn);
      expect(transport.requests, isEmpty);
    });

    test('凭证 toString 不含 cookie 值', () {
      final ZhihuCredentials credentials = ZhihuCredentials(
        'z_c0=secret-value',
      );
      expect(credentials.toString(), isNot(contains('secret-value')));
      expect(credentials.toString(), contains('len='));
    });
  });

  group('收藏夹列表', () {
    test('解析 paging 与两条收藏夹', () async {
      final FakeZhihuTransport transport = FakeZhihuTransport(
        _happyPathResponses(),
      );
      final AdapterResult<Page<ZhihuFolder>> result = await _buildAdapter(
        transport,
      ).fetchFavorites();

      expect(result.isOk, isTrue);
      final Page<ZhihuFolder> page = result.value!;
      expect(page.items.length, 2);
      expect(page.items.first.id, '1001');
      expect(page.items.first.title, '我的收藏');
      expect(page.items.first.isPublic, isFalse);
      expect(page.items.last.isPublic, isTrue);
      expect(page.total, 2);
      expect(page.hasMore, isFalse);
    });

    test('分页参数进入请求 URL', () async {
      final FakeZhihuTransport transport = FakeZhihuTransport(
        _happyPathResponses(),
      );
      await _buildAdapter(transport).fetchFavorites(offset: 0, limit: 1);
      expect(
        transport.requests.map((Uri u) => u.toString()).join('\n'),
        contains('offset=0&limit=1'),
      );
    });
  });

  group('收藏条目', () {
    test('答案与专栏两类条目都能标准化为 Item', () async {
      final FakeZhihuTransport transport = FakeZhihuTransport(
        _happyPathResponses(),
      );
      final AdapterResult<Page<Item>> result = await _buildAdapter(transport)
          .fetchFavoriteItems('1001', folderName: '我的收藏');

      expect(result.isOk, isTrue);
      final Page<Item> page = result.value!;
      expect(page.items.length, 2);
      expect(page.total, 3);
      expect(page.hasMore, isTrue);

      final Item answer = page.items.first;
      expect(answer.id, 'zhihu:9000000000000000002:favorite');
      expect(answer.contentKey, 'zhihu:9000000000000000002');
      expect(answer.platform, Platform.zhihu);
      expect(answer.sourceType, SourceType.favorite);
      expect(answer.title, '夹具问题：为什么答案会这样？');
      expect(answer.authorName, '夹具答主');
      expect(answer.summary, '这是夹具里的摘要，用于验证字段映射。');
      expect(
        answer.collectedAt,
        DateTime.parse('2025-12-24T18:39:37+08:00').toLocal(),
      );
      expect(answer.timeConfidence, TimeConfidence.exact);
      expect(answer.sourceFolderId, '1001');
      expect(answer.sourceFolderName, '我的收藏');
      expect(answer.favoriteState, StateValue.on);
      expect(answer.likeState, StateValue.unknown);
      expect(answer.importBatchId, 'zhihu-batch-fixture');
      expect(answer.status, ItemStatus.available);
      // utm 参数被去掉
      expect(answer.url, isNot(contains('utm_')));
      expect(answer.url, contains('/answer/9000000000000000002'));

      final Item article = page.items.last;
      expect(article.title, '夹具文章：收藏夹里的专栏');
      expect(article.authorName, '夹具作者');
      expect(article.coverUrl, isNull);
      expect(article.url, 'https://zhuanlan.zhihu.com/p/9100000000000000001');
    });

    test('第二页拿到最后一条，hasMore=false', () async {
      final FakeZhihuTransport transport = FakeZhihuTransport(
        _happyPathResponses(),
      );
      final AdapterResult<Page<Item>> result = await _buildAdapter(transport)
          .fetchFavoriteItems('1001', offset: 2, limit: 2);
      expect(result.isOk, isTrue);
      expect(result.value!.items.length, 1);
      expect(result.value!.hasMore, isFalse);
      expect(result.value!.items.single.title, '第二页问题');
    });

    test('收藏夹 ID 为空直接返回 parse 错误', () async {
      final FakeZhihuTransport transport = FakeZhihuTransport(
        _happyPathResponses(),
      );
      final AdapterResult<Page<Item>> result = await _buildAdapter(transport)
          .fetchFavoriteItems('');
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.parse);
      expect(transport.requests, isEmpty);
    });

    test('条目缺 url 时按 parse 分类返回失败', () async {
      final FakeZhihuTransport transport = FakeZhihuTransport(
        <String, ZhihuResponse>{
          '/api/v4/collections/1001/items?offset=0&limit=20': _json(
            '{"paging":{"is_end":true,"totals":1},"data":[{"content":{"id":"1"},"created":"2025-12-24T18:39:37+08:00"}]}',
          ),
        },
      );
      final AdapterResult<Page<Item>> result = await _buildAdapter(transport)
          .fetchFavoriteItems('1001');
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.parse);
    });
  });

  group('点赞与写操作（按 POC 结论不硬写）', () {
    test('fetchLikes 返回 unsupported 并带证据', () async {
      final FakeZhihuTransport transport = FakeZhihuTransport(
        _happyPathResponses(),
      );
      final AdapterResult<Page<Item>> result = await _buildAdapter(transport)
          .fetchLikes();
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.unsupported);
      expect(result.error!.message, contains('未找到'));
      expect(result.error!.evidence, contains('poc/records/02-zhihu.md'));
      expect(transport.requests, isEmpty);
    });

    test('write 返回 unsupported，未发起请求', () async {
      final FakeZhihuTransport transport = FakeZhihuTransport(
        _happyPathResponses(),
      );
      final AdapterResult<WriteResult> result = await _buildAdapter(transport)
          .write(
            const ZhihuWriteRequest(
              itemId: 'zhihu:1:favorite',
              action: WriteAction.favoriteOff,
            ),
          );
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.unsupported);
      expect(transport.requests, isEmpty);
    });
  });

  group('错误分类', () {
    test('500 → network', () async {
      final FakeZhihuTransport transport = FakeZhihuTransport(
        <String, ZhihuResponse>{
          '/api/v4/me': _json(_read('error_500.json'), status: 500),
        },
      );
      final AdapterResult<LoginState> result = await _buildAdapter(transport)
          .checkLogin();
      expect(result.error!.kind, AdapterErrorKind.network);
    });

    test('403 + zse-ck 挑战页 → rateLimited', () async {
      final FakeZhihuTransport transport = FakeZhihuTransport(
        <String, ZhihuResponse>{
          '/api/v4/me': _html(_read('error_403_challenge.html')),
        },
      );
      final AdapterResult<LoginState> result = await _buildAdapter(transport)
          .checkLogin();
      expect(result.error!.kind, AdapterErrorKind.rateLimited);
    });

    test('302 到登录页 → notLoggedIn', () async {
      final FakeZhihuTransport transport = FakeZhihuTransport(
        <String, ZhihuResponse>{
          '/api/v4/me': ZhihuResponse(
            statusCode: 302,
            body: '',
            location: 'https://www.zhihu.com/signin?next=%2F',
          ),
        },
      );
      final AdapterResult<LoginState> result = await _buildAdapter(transport)
          .checkLogin();
      expect(result.error!.kind, AdapterErrorKind.notLoggedIn);
    });

    test('200 但不是 JSON → parse', () async {
      final FakeZhihuTransport transport = FakeZhihuTransport(
        <String, ZhihuResponse>{
          '/api/v4/me': ZhihuResponse(
            statusCode: 200,
            body: '<html>not json</html>',
          ),
        },
      );
      final AdapterResult<LoginState> result = await _buildAdapter(transport)
          .checkLogin();
      expect(result.error!.kind, AdapterErrorKind.parse);
    });

    test('业务错误体 → apiError 带平台错误码', () async {
      final FakeZhihuTransport transport = FakeZhihuTransport(
        <String, ZhihuResponse>{
          '/api/v4/me': _json('{"error":{"code":101,"message":"身份未经过验证"}}'),
        },
      );
      final AdapterResult<LoginState> result = await _buildAdapter(transport)
          .checkLogin();
      expect(result.error!.kind, AdapterErrorKind.apiError);
      expect(result.error!.code, '101');
    });

    test('网络异常 → network，不抛异常', () async {
      final FakeZhihuTransport transport = FakeZhihuTransport(
        <String, ZhihuResponse>{},
        throwPaths: <String>{'/api/v4/me'},
      );
      final AdapterResult<LoginState> result = await _buildAdapter(transport)
          .checkLogin();
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.network);
    });
  });

  group('链接与限流', () {
    test('normalizeZhihuUrl 换域名、换复数路径、去 utm 与 fragment', () {
      expect(
        ZhihuAdapter.normalizeZhihuUrl(
          'http://api.zhihu.com/questions/1/answer/2?utm_source=x&a=1#frag',
        ),
        'http://www.zhihu.com/question/1/answer/2?a=1',
      );
    });

    test('rateLimit 与契约一致且标注未实测', () {
      final FakeZhihuTransport transport = FakeZhihuTransport(
        _happyPathResponses(),
      );
      final RateLimitPolicy policy = _buildAdapter(transport).rateLimit;
      expect(policy.batchSize, 200);
      expect(policy.intervalMs, 2000);
      expect(policy.maxRetries, 2);
      expect(policy.verified, isFalse);
      expect(policy.source, contains('D4'));
    });

    test('buildJumpUrl 用规范化网页链接（scheme 未验证不硬造）', () {
      final FakeZhihuTransport transport = FakeZhihuTransport(
        _happyPathResponses(),
      );
      final Item item = Item(
        id: 'zhihu:1:favorite',
        contentKey: 'zhihu:1',
        sourceType: SourceType.favorite,
        platform: Platform.zhihu,
        nativeId: '1',
        title: 't',
        url: 'https://www.zhihu.com/question/1/answer/2',
        jumpUrl: 'https://www.zhihu.com/question/1/answer/2',
        timeConfidence: TimeConfidence.unknown,
        status: ItemStatus.available,
        favoriteState: StateValue.on,
        likeState: StateValue.unknown,
        importedAt: DateTime.utc(2026),
        lastSeenAt: DateTime.utc(2026),
        importBatchId: 'b',
      );
      expect(
        _buildAdapter(transport).buildJumpUrl(item),
        'https://www.zhihu.com/question/1/answer/2',
      );
    });
  });
}
