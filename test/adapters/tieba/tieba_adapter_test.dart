/// 贴吧只读适配器夹具测试：固定字节/JSON 回放，不发真实网络、不用真实账号。
library;

import 'dart:convert';

import 'package:bookmark_hub/adapters/tieba/tieba_adapter.dart';
import 'package:bookmark_hub/adapters/tieba/tieba_credentials.dart';
import 'package:bookmark_hub/adapters/tieba/tieba_gbk_decoder.dart';
import 'package:bookmark_hub/adapters/tieba/tieba_gbk_table.dart';
import 'package:bookmark_hub/adapters/tieba/tieba_models.dart';
import 'package:bookmark_hub/adapters/tieba/tieba_result.dart';
import 'package:bookmark_hub/adapters/tieba/tieba_transport.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_transport.dart';

TiebaResponse _json(Map<String, Object?> body, {int status = 200}) =>
    TiebaResponse(
      statusCode: status,
      bodyBytes: utf8.encode(jsonEncode(body)),
      contentType: 'application/json',
    );

TiebaResponse _gbk(String html, {int status = 200, String location = ''}) =>
    TiebaResponse(
      statusCode: status,
      bodyBytes: gbkEncode(html),
      contentType: 'text/html',
      location: location,
    );

/// 用 Dart 侧逐字符 GBK 编码测试夹具（只用到测试文本里的常见汉字，与 WHATWG
/// 表共有槽一致；表本身已由 Python 交叉核对保证正确）。
List<int> gbkEncode(String text) {
  // 通过查询表把字符串反向编码：kTiebaGbkTable 是「字节对 → 码点」的表。
  // 测试夹具直接用固定的已知字节串（与 gbk 解码测试同源），这里提供一个
  // 反查函数供 HTML 夹具使用。
  final List<int> out = <int>[];
  for (final int unit in text.codeUnits) {
    final int? pair = _encodeChar(unit);
    if (pair != null) {
      out
        ..add((pair >> 8) & 0xff)
        ..add(pair & 0xff);
    } else if (unit < 0x80) {
      out.add(unit);
    } else {
      throw StateError('夹具文本含 GBK 表反查失败的字符：U+${unit.toRadixString(16)}');
    }
  }
  return out;
}

int? _encodeChar(int unit) {
  for (int lead = 0x81; lead <= 0xfe; lead++) {
    for (int trail = 0x40; trail <= 0xfe; trail++) {
      if (trail == 0x7f) {
        continue;
      }
      final int slot =
          (lead - 0x81) * 190 + (trail < 0x7f ? trail - 0x40 : trail - 0x41);
      if (kTableProbe.codeUnitAt(slot) == unit) {
        return (lead << 8) | trail;
      }
    }
  }
  return null;
}

/// 直接引用生成的表做反查（与 lib 侧同一数据源）。
const String kTableProbe = kTiebaGbkTable;

TiebaAdapter _buildAdapter(
  FakeTiebaTransport transport, {
  TiebaCredentials? credentials,
}) {
  return TiebaAdapter(
    transport: transport,
    credentials: () async => credentials,
  );
}

Map<String, TiebaResponse> _loginResponses({required bool loggedIn}) {
  // 匿名实测形状（poc/records/03-tieba.md 第一节）：未登录也下发 tbs。
  final Map<String, Object?> body = loggedIn
      ? <String, Object?>{
          'error': 'success',
          'data': <String, Object?>{
            'uid': '1234567890',
            'tbs': 'abc123def456ab',
            'is_login': true,
            'like_forum': <Object?>[
              <String, Object?>{
                'forum_name': '2ch',
                'forum_id': 839326,
                'user_level': '8',
                'is_like': true,
              },
            ],
          },
        }
      : <String, Object?>{
          'error': 'not logined!',
          'data': <String, Object?>{
            'is_login': false,
            'tbs': '26-char-tbs-anonymous',
          },
        };
  return <String, TiebaResponse>{'/mo/q/newmoindex?kw=': _json(body)};
}

void main() {
  group('登录态（口径：只看 data.uid）', () {
    test('有 uid 返回 loggedIn=true，账号脱敏，tbs 状态记录', () async {
      final FakeTiebaTransport transport = FakeTiebaTransport(
        _loginResponses(loggedIn: true),
      );
      final AdapterResult<LoginState> result = await _buildAdapter(
        transport,
        credentials: TiebaCredentials('BDUSS=fixture; STOKEN=fixture'),
      ).checkLogin();
      expect(result.isOk, isTrue);
      expect(result.value!.loggedIn, isTrue);
      expect(result.value!.accountMasked, startsWith('已脱敏·'));
      expect(result.value!.tbsAvailable, isTrue);
      expect(transport.lastCookie, contains('BDUSS='));
    });

    test('「有 tbs 无 uid」是未登录，不是已登录（poc 第八节口径）', () async {
      final FakeTiebaTransport transport = FakeTiebaTransport(
        _loginResponses(loggedIn: false),
      );
      final AdapterResult<LoginState> result = await _buildAdapter(transport)
          .checkLogin();
      expect(result.isOk, isTrue);
      expect(result.value!.loggedIn, isFalse);
      expect(result.value!.accountMasked, isNull);
      expect(result.value!.tbsAvailable, isTrue, reason: '匿名也下发 tbs，但不能作为登录依据');
    });

    test('凭证 toString 只含长度，不含 cookie 值', () {
      final TiebaCredentials credentials = TiebaCredentials(
        'BDUSS=secret-value; STOKEN=x',
      );
      expect(credentials.toString(), isNot(contains('secret-value')));
      expect(credentials.toString(), contains('len='));
    });

    test(
      '缺 BDUSS 时 isUsable=false；checkLogin 匿名也能调（requireLogin=false）',
      () async {
        final FakeTiebaTransport transport = FakeTiebaTransport(
          _loginResponses(loggedIn: false),
        );
        final AdapterResult<LoginState> result = await _buildAdapter(
          transport,
          credentials: TiebaCredentials('BAIDUID=only-device'),
        ).checkLogin();
        expect(result.isOk, isTrue);
        expect(result.value!.loggedIn, isFalse);
      },
    );

    test('登录态接口 403 归类为 rateLimited', () async {
      final FakeTiebaTransport transport = FakeTiebaTransport(
        <String, TiebaResponse>{
          '/mo/q/newmoindex?kw=': TiebaResponse(
            statusCode: 403,
            bodyBytes: utf8.encode('百度安全验证'),
            contentType: 'text/html',
          ),
        },
      );
      final AdapterResult<LoginState> result = await _buildAdapter(transport)
          .checkLogin();
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.rateLimited);
    });

    test('200 但 body 是 GBK 字节 → parse 失败结果，不抛异常（utf8 宽容解码）', () async {
      // newmoindex 理论上返回 UTF-8 JSON；若风控页返回 200 + GBK 字节
      // （0xB9 0xDC… 是「管理」的 GBK 编码，非合法 UTF-8），修复前
      // utf8.decode 会抛 FormatException 把异常抛给调用方。
      final FakeTiebaTransport transport = FakeTiebaTransport(
        <String, TiebaResponse>{
          '/mo/q/newmoindex?kw=': TiebaResponse(
            statusCode: 200,
            bodyBytes: <int>[0xB9, 0xDC, 0xC0, 0xED, 0xCE, 0xD2],
            contentType: 'text/html',
          ),
        },
      );
      final AdapterResult<LoginState> result = await _buildAdapter(transport)
          .checkLogin();
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.parse);
    });

    test('200 但 body 不是 JSON（可解码文本）→ parse 失败结果，不抛异常', () async {
      final FakeTiebaTransport transport = FakeTiebaTransport(
        <String, TiebaResponse>{
          '/mo/q/newmoindex?kw=': TiebaResponse(
            statusCode: 200,
            bodyBytes: utf8.encode('<html>安全验证页</html>'),
            contentType: 'text/html',
          ),
        },
      );
      final AdapterResult<LoginState> result = await _buildAdapter(transport)
          .checkLogin();
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.parse);
    });
  });

  group('我喜欢的吧（GBK 解码 + 登录墙判定）', () {
    test('GBK 登录墙：没有 tl_list/j_forum_list → notLoggedIn，不当作空列表', () async {
      final FakeTiebaTransport transport = FakeTiebaTransport(
        <String, TiebaResponse>{
          '/f/like/mylike?pn=1': _gbk(
            '<html><head><title>管理我喜欢的吧_百度贴吧</title></head>'
            '<body><div class="login_wall">请先登录</div></body></html>',
          ),
        },
      );
      final AdapterResult<Page<TiebaLikedForum>> result = await _buildAdapter(
        transport,
        credentials: TiebaCredentials('BDUSS=fixture'),
      ).fetchLikedForums();
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.notLoggedIn);
      expect(result.error!.message, contains('登录墙'));
    });

    test('GBK 正常列表：有 tl_list 标记 → 解析出吧名，吧链接规范化', () async {
      final String html =
          '<html><head><title>我喜欢的吧</title></head><body>'
          '<div class="tl_list">'
          '<ul><li><a href="/f?kw=%E5%8E%9F%E7%A5%9E" title="原神">原神</a></li>'
          '<li><a href="/f?kw=warframe" title="warframe">warframe</a></li>'
          '</ul></div></body></html>';
      final FakeTiebaTransport transport = FakeTiebaTransport(
        <String, TiebaResponse>{'/f/like/mylike?pn=1': _gbk(html)},
      );
      final AdapterResult<Page<TiebaLikedForum>> result = await _buildAdapter(
        transport,
        credentials: TiebaCredentials('BDUSS=fixture'),
      ).fetchLikedForums();
      expect(result.isOk, isTrue, reason: result.error?.message ?? '');
      final Page<TiebaLikedForum> page = result.value!;
      expect(page.items.length, 2);
      expect(page.items[0].name, '原神');
      expect(
        page.items[0].detailUrl,
        'https://tieba.baidu.com/f?kw=%E5%8E%9F%E7%A5%9E',
      );
      expect(page.items[1].name, 'warframe');
    });

    test('GBK 字节级样例：标题「管理我喜欢的吧」按 GBK 解码（字节来自 Python gbk 编码器）', () async {
      // 标题字节：b9 dc c0 ed ce d2 cf b2 bb b6 b5 c4 b0 c9（Python gbk 编码）
      final List<int> bytes = <int>[
        0xb9, 0xdc, 0xc0, 0xed, 0xce, 0xd2, 0xcf, 0xb2, //
        0xbb, 0xb6, 0xb5, 0xc4, 0xb0, 0xc9,
      ];
      final String decoded = kTiebaGbkDecoder.decode(bytes);
      expect(decoded, '管理我喜欢的吧');
    });

    test('302 到 tb/error.html → notLoggedIn', () async {
      final FakeTiebaTransport transport = FakeTiebaTransport(
        <String, TiebaResponse>{
          '/f/like/mylike?pn=1': TiebaResponse(
            statusCode: 302,
            bodyBytes: const <int>[],
            contentType: 'text/html',
            location: 'https://tieba.baidu.com/tb/error.html',
          ),
        },
      );
      final AdapterResult<Page<TiebaLikedForum>> result = await _buildAdapter(
        transport,
        credentials: TiebaCredentials('BDUSS=fixture'),
      ).fetchLikedForums();
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.notLoggedIn);
    });

    test('403 百度安全验证 → rateLimited，不当作登录问题', () async {
      final FakeTiebaTransport transport = FakeTiebaTransport(
        <String, TiebaResponse>{
          '/f/like/mylike?pn=1': TiebaResponse(
            statusCode: 403,
            bodyBytes: gbkEncode('<html><body>百度安全验证</body></html>'),
            contentType: 'text/html',
          ),
        },
      );
      final AdapterResult<Page<TiebaLikedForum>> result = await _buildAdapter(
        transport,
        credentials: TiebaCredentials('BDUSS=fixture'),
      ).fetchLikedForums();
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.rateLimited);
    });

    test('缺 BDUSS 时直接返回 notLoggedIn，不发请求', () async {
      final FakeTiebaTransport transport = FakeTiebaTransport(
        <String, TiebaResponse>{},
      );
      final AdapterResult<Page<TiebaLikedForum>> result = await _buildAdapter(
        transport,
      ).fetchLikedForums();
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.notLoggedIn);
      expect(transport.requests, isEmpty);
    });

    test('pn<1 返回 parse 错误，不发请求', () async {
      final FakeTiebaTransport transport = FakeTiebaTransport(
        <String, TiebaResponse>{},
      );
      final AdapterResult<Page<TiebaLikedForum>> result = await _buildAdapter(
        transport,
        credentials: TiebaCredentials('BDUSS=fixture'),
      ).fetchLikedForums(pn: 0);
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.parse);
      expect(transport.requests, isEmpty);
    });

    test('分页参数进入请求 URL', () async {
      final String html =
          '<div class="j_forum_list"><a href="/f?kw=test">test</a></div>';
      final FakeTiebaTransport transport = FakeTiebaTransport(
        <String, TiebaResponse>{'/f/like/mylike?pn=2': _gbk(html)},
      );
      await _buildAdapter(
        transport,
        credentials: TiebaCredentials('BDUSS=fixture'),
      ).fetchLikedForums(pn: 2);
      expect(
        transport.requests.single.toString(),
        contains('/f/like/mylike?pn=2'),
      );
    });
  });

  group('不支持的能力（按 POC 结论不硬写）', () {
    test('收藏的帖子：返回 unsupported 带证据路径，不发请求', () async {
      final FakeTiebaTransport transport = FakeTiebaTransport(
        <String, TiebaResponse>{},
      );
      final AdapterResult<Page<TiebaLikedForum>> result = await _buildAdapter(
        transport,
        credentials: TiebaCredentials('BDUSS=fixture'),
      ).fetchFavorites();
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.unsupported);
      expect(result.error!.evidence, contains('poc/records/03-tieba.md 第八节'));
      expect(result.error!.evidence, contains('poc/evidence/11-tieba.log'));
      expect(result.error!.message, contains('302'));
      expect(transport.requests, isEmpty);
    });

    test('点赞列表：返回 unsupported 带原因，不发请求', () async {
      final FakeTiebaTransport transport = FakeTiebaTransport(
        <String, TiebaResponse>{},
      );
      final AdapterResult<Page<TiebaLikedForum>> result = await _buildAdapter(
        transport,
        credentials: TiebaCredentials('BDUSS=fixture'),
      ).fetchLikes();
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.unsupported);
      expect(result.error!.evidence, contains('poc/records/03-tieba.md 第三节'));
      expect(transport.requests, isEmpty);
    });
  });

  group('跳转链接与限流', () {
    test('网页回退链接：tieba.baidu.com/p/{tid}', () {
      final TiebaAdapter adapter = _buildAdapter(
        FakeTiebaTransport(<String, TiebaResponse>{}),
      );
      expect(
        adapter.buildJumpUrl('123456'),
        'https://tieba.baidu.com/p/123456',
      );
    });

    test('应用 scheme：tieba://thread?tid={tid}（仅合法 tid）', () {
      final TiebaAdapter adapter = _buildAdapter(
        FakeTiebaTransport(<String, TiebaResponse>{}),
      );
      expect(
        adapter.buildJumpUrl('123456', preferAppScheme: true),
        'tieba://thread?tid=123456',
      );
      expect(
        adapter.buildJumpUrl('abc', preferAppScheme: true),
        'https://tieba.baidu.com/p/abc',
      );
    });

    test('限流参数与 arch 契约一致且标注未实测', () {
      final TiebaAdapter adapter = _buildAdapter(
        FakeTiebaTransport(<String, TiebaResponse>{}),
      );
      final RateLimitPolicy policy = adapter.rateLimit;
      expect(policy.batchSize, 200);
      expect(policy.intervalMs, 2000);
      expect(policy.maxRetries, 2);
      expect(policy.verified, isFalse);
      expect(policy.source, contains('D4 建议值'));
    });
  });

  group('错误分类（返回结果对象，不抛异常）', () {
    test('传输层异常 → network', () async {
      final FakeTiebaTransport transport = FakeTiebaTransport(
        <String, TiebaResponse>{},
        throwPaths: <String>{'/f/like/mylike?pn=1'},
      );
      final AdapterResult<Page<TiebaLikedForum>> result = await _buildAdapter(
        transport,
        credentials: TiebaCredentials('BDUSS=fixture'),
      ).fetchLikedForums();
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.network);
    });

    test('500 → network 可重试语义（分类为 network）', () async {
      final FakeTiebaTransport transport = FakeTiebaTransport(
        <String, TiebaResponse>{
          '/f/like/mylike?pn=1': TiebaResponse(
            statusCode: 500,
            bodyBytes: utf8.encode('error'),
            contentType: 'text/html',
          ),
        },
      );
      final AdapterResult<Page<TiebaLikedForum>> result = await _buildAdapter(
        transport,
        credentials: TiebaCredentials('BDUSS=fixture'),
      ).fetchLikedForums();
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.network);
      expect(result.error!.code, '500');
    });
  });
}
