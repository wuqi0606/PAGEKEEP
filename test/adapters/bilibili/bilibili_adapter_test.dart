import 'dart:io' as io;

import 'package:bookmark_hub/adapters/bilibili/bilibili_adapter.dart';
import 'package:bookmark_hub/adapters/bilibili/bilibili_transport.dart';
import 'package:bookmark_hub/adapters/bilibili/bilibili_types.dart';
import 'package:flutter_test/flutter_test.dart';

/// 记录请求、按夹具返回的传输层。所有测试都用它，**不发真实网络请求**。
class _FakeTransport implements BilibiliTransport {
  _FakeTransport(this.handler);

  final Future<TransportResponse> Function(Uri uri, Map<String, String> headers)
  handler;
  final List<Uri> calls = <Uri>[];
  final List<Map<String, String>> sentHeaders = <Map<String, String>>[];

  @override
  Future<TransportResponse> get(
    Uri uri, {
    Map<String, String> headers = const <String, String>{},
  }) {
    calls.add(uri);
    sentHeaders.add(Map<String, String>.of(headers));
    return handler(uri, headers);
  }
}

String _read(String name) =>
    io.File('test/adapters/bilibili/fixtures/$name').readAsStringSync();

/// 按 URL 片段匹配夹具，未命中返回 404。
BilibiliTransport _fixtureTransport(Map<String, String> tokens) =>
    _FakeTransport((Uri uri, Map<String, String> headers) async {
      for (final MapEntry<String, String> entry in tokens.entries) {
        if (uri.toString().contains(entry.key)) {
          return TransportResponse(statusCode: 200, body: _read(entry.value));
        }
      }
      return const TransportResponse(statusCode: 404, body: '{}');
    });

const CredentialRef _cred = CredentialRef(cookie: 'SESSDATA=abc; bili_jct=def');

void main() {
  group('checkLogin', () {
    test('已登录：返回 mid 与昵称', () async {
      final BilibiliAdapter adapter = BilibiliAdapter(
        transport: _fixtureTransport(<String, String>{
          '/x/web-interface/nav': 'nav_logged_in.json',
        }),
      );
      final AdapterResult<LoginState> result = await adapter.checkLogin(_cred);
      expect(result.isOk, isTrue);
      expect(result.valueOrNull!.isLoggedIn, isTrue);
      expect(result.valueOrNull!.mid, 8047632);
      expect(result.valueOrNull!.uname, '测试小号');
    });

    test('未登录（-101）是正常结果而不是失败', () async {
      final BilibiliAdapter adapter = BilibiliAdapter(
        transport: _fixtureTransport(<String, String>{
          '/x/web-interface/nav': 'nav_logged_out.json',
        }),
      );
      final AdapterResult<LoginState> result = await adapter.checkLogin(
        const CredentialRef(),
      );
      expect(result.isOk, isTrue);
      expect(result.valueOrNull!.isLoggedIn, isFalse);
      expect(result.valueOrNull!.mid, isNull);
    });

    test('风控（-412）返回失败结果，不抛异常', () async {
      final BilibiliAdapter adapter = BilibiliAdapter(
        transport: _fixtureTransport(<String, String>{
          '/x/web-interface/nav': 'risk_412.json',
        }),
      );
      final AdapterResult<LoginState> result = await adapter.checkLogin(_cred);
      expect(result.isOk, isFalse);
      expect(result.errorOrNull!.kind, AdapterErrorKind.riskControl);
      expect(result.errorOrNull!.code, -412);
      expect(result.errorOrNull!.retryable, isFalse);
    });
  });

  group('fetchFavoriteFolders', () {
    test('解析收藏夹 id、标题、条目数', () async {
      final BilibiliAdapter adapter = BilibiliAdapter(
        transport: _fixtureTransport(<String, String>{
          '/x/v3/fav/folder/created/list-all': 'fav_folders.json',
        }),
      );
      final AdapterResult<List<FavoriteFolder>> result = await adapter
          .fetchFavoriteFolders(upMid: 8047632);
      final List<FavoriteFolder> folders = result.valueOrNull!;
      expect(folders, hasLength(2));
      expect(folders.first.id, '4026748432');
      expect(folders.first.title, '默认收藏夹');
      expect(folders.first.mediaCount, 3);
      expect(folders[1].title, '学习');
    });
  });

  group('fetchFavorites 分页', () {
    test('第一页 has_more=true，页码与页大小进请求', () async {
      final _FakeTransport transport = _fixtureTransport(<String, String>{
        '/x/v3/fav/resource/list': 'fav_items_page1.json',
      }) as _FakeTransport;
      final BilibiliAdapter adapter = BilibiliAdapter(transport: transport);

      final AdapterResult<Page<RawItem>> result = await adapter.fetchFavorites(
        folderId: '4026748432',
        limit: 5,
      );
      final Page<RawItem> page = result.valueOrNull!;
      expect(page.items, hasLength(2));
      expect(page.hasMore, isTrue);
      expect(page.page, 1);
      expect(page.total, 3);
      expect(
        transport.calls.single.toString(),
        contains('media_id=4026748432'),
      );
      expect(transport.calls.single.toString(), contains('pn=1'));
      expect(transport.calls.single.toString(), contains('ps=5'));
    });

    test('第二页 has_more=false，游标 next() 递增页码', () async {
      final _FakeTransport transport = _fixtureTransport(<String, String>{
        '/x/v3/fav/resource/list': 'fav_items_page2.json',
      }) as _FakeTransport;
      final BilibiliAdapter adapter = BilibiliAdapter(transport: transport);

      final AdapterResult<Page<RawItem>> result = await adapter.fetchFavorites(
        folderId: '4026748432',
        cursor: const FetchCursor(page: 1).next(),
        limit: 5,
      );
      final Page<RawItem> page = result.valueOrNull!;
      expect(page.items, hasLength(1));
      expect(page.hasMore, isFalse);
      expect(page.page, 2);
      expect(transport.calls.single.toString(), contains('pn=2'));
      // 原始 JSON 原样保留，交给 normalize 处理。
      expect(page.items.single.json['title'], '只有 aid 没有 bvid 的条目');
      expect(page.items.single.source, RawItemSource.favorite);
    });
  });

  group('fetchLikes', () {
    test('解析点赞列表', () async {
      final BilibiliAdapter adapter = BilibiliAdapter(
        transport: _fixtureTransport(<String, String>{
          '/x/space/like/video': 'like_items.json',
        }),
      );
      final AdapterResult<Page<RawItem>> result = await adapter.fetchLikes(
        mid: 8047632,
      );
      final Page<RawItem> page = result.valueOrNull!;
      expect(page.items, hasLength(2));
      expect(page.items.first.source, RawItemSource.like);
      expect(page.items.first.json['bvid'], 'BV14z411i76U');
      expect(page.hasMore, isFalse);
      expect(page.total, 2);
    });

    test('隐私未公开（53013）分类为 privacyHidden', () async {
      final BilibiliAdapter adapter = BilibiliAdapter(
        transport: _fixtureTransport(<String, String>{
          '/x/space/like/video': 'like_private.json',
        }),
      );
      final AdapterResult<Page<RawItem>> result = await adapter.fetchLikes(
        mid: 2,
      );
      expect(result.isOk, isFalse);
      expect(result.errorOrNull!.kind, AdapterErrorKind.privacyHidden);
      expect(result.errorOrNull!.code, 53013);
      expect(result.errorOrNull!.retryable, isFalse);
    });
  });

  group('错误分类', () {
    test('传输层超时/连接失败 → network 且可重试', () async {
      final BilibiliAdapter adapter = BilibiliAdapter(
        transport: _FakeTransport(
          (Uri uri, Map<String, String> headers) async =>
              throw const TransportException('请求超时'),
        ),
      );
      final AdapterResult<List<FavoriteFolder>> result = await adapter
          .fetchFavoriteFolders(upMid: 1);
      expect(result.errorOrNull!.kind, AdapterErrorKind.network);
      expect(result.errorOrNull!.retryable, isTrue);
    });

    test('HTTP 500 → network 可重试；HTTP 412 → riskControl 不可重试', () async {
      final BilibiliAdapter serverError = BilibiliAdapter(
        transport: _FakeTransport(
          (Uri uri, Map<String, String> headers) async =>
              const TransportResponse(statusCode: 500, body: 'oops'),
        ),
      );
      final AdapterResult<Page<RawItem>> bad = await serverError.fetchLikes(
        mid: 1,
      );
      expect(bad.errorOrNull!.kind, AdapterErrorKind.network);
      expect(bad.errorOrNull!.retryable, isTrue);

      final BilibiliAdapter blocked = BilibiliAdapter(
        transport: _FakeTransport(
          (Uri uri, Map<String, String> headers) async =>
              const TransportResponse(statusCode: 412, body: ''),
        ),
      );
      final AdapterResult<Page<RawItem>> risk = await blocked.fetchLikes(
        mid: 1,
      );
      expect(risk.errorOrNull!.kind, AdapterErrorKind.riskControl);
      expect(risk.errorOrNull!.retryable, isFalse);
    });

    test('非 JSON 响应 → parse', () async {
      final BilibiliAdapter adapter = BilibiliAdapter(
        transport: _FakeTransport(
          (Uri uri, Map<String, String> headers) async =>
              const TransportResponse(
                statusCode: 200,
                body: '<html>不是 JSON</html>',
              ),
        ),
      );
      final AdapterResult<Page<RawItem>> result = await adapter.fetchFavorites(
        folderId: '1',
      );
      expect(result.errorOrNull!.kind, AdapterErrorKind.parse);
    });

    test('未知平台码 → unknown 并带出 code', () async {
      final BilibiliAdapter adapter = BilibiliAdapter(
        transport: _FakeTransport(
          (Uri uri, Map<String, String> headers) async =>
              const TransportResponse(
                statusCode: 200,
                body: '{"code":-400,"message":"请求错误","data":null}',
              ),
        ),
      );
      final AdapterResult<Page<RawItem>> result = await adapter.fetchFavorites(
        folderId: '1',
      );
      expect(result.errorOrNull!.kind, AdapterErrorKind.unknown);
      expect(result.errorOrNull!.code, -400);
    });
  });

  group('凭证只做内存注入', () {
    test('带凭证的请求有 Cookie 头，随后的匿名请求不再携带', () async {
      final _FakeTransport transport = _fixtureTransport(<String, String>{
        '/x/web-interface/nav': 'nav_logged_in.json',
      }) as _FakeTransport;
      final BilibiliAdapter adapter = BilibiliAdapter(transport: transport);

      await adapter.checkLogin(_cred);
      await adapter.checkLogin(const CredentialRef());

      expect(
        transport.sentHeaders.first['Cookie'],
        'SESSDATA=abc; bili_jct=def',
      );
      expect(
        transport.sentHeaders.first['Referer'],
        'https://www.bilibili.com/',
      );
      expect(transport.sentHeaders.last.containsKey('Cookie'), isFalse);
    });
  });

  test('限流参数与 arch 限流表一致', () {
    final RateLimitPolicy policy = BilibiliAdapter(
      transport: _FakeTransport(
        (Uri uri, Map<String, String> h) async =>
            const TransportResponse(statusCode: 200, body: '{}'),
      ),
    ).rateLimit;
    expect(policy.batchSize, 200);
    expect(policy.interval, const Duration(milliseconds: 2000));
    expect(policy.maxRetries, 2);
    expect(policy.verified, isFalse);
    expect(policy.source, contains('D4'));
  });

  test('normalize 与 buildJumpUrl 走纯函数', () {
    final BilibiliAdapter adapter = BilibiliAdapter(
      transport: _FakeTransport(
        (Uri uri, Map<String, String> h) async =>
            const TransportResponse(statusCode: 200, body: '{}'),
      ),
    );
    final RawItem raw = RawItem(
      source: RawItemSource.favorite,
      json: const <String, Object?>{
        'bvid': 'BV1nB3u6tERu',
        'title': 't',
        'fav_time': 1785146610,
      },
    );
    final ItemDraft draft = adapter.normalize(
      raw,
      const SourceContext(source: RawItemSource.favorite),
    );
    expect(draft.nativeId, 'BV1nB3u6tERu');
    expect(
      adapter.buildJumpUrl(draft, preferAppScheme: true),
      'bilibili://video/BV1nB3u6tERu',
    );
    expect(
      adapter.buildJumpUrl(draft),
      'https://www.bilibili.com/video/BV1nB3u6tERu',
    );
  });
}
