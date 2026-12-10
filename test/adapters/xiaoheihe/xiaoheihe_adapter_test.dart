/// 小黑盒只读适配器夹具测试：固定 JSON 回放，不发真实网络、不用真实账号。
library;

import 'package:bookmark_hub/adapters/xiaoheihe/xiaoheihe_adapter.dart';
import 'package:bookmark_hub/adapters/xiaoheihe/xiaoheihe_credentials.dart';
import 'package:bookmark_hub/adapters/xiaoheihe/xiaoheihe_models.dart';
import 'package:bookmark_hub/adapters/xiaoheihe/xiaoheihe_result.dart';
import 'package:bookmark_hub/adapters/xiaoheihe/xiaoheihe_transport.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_transport.dart';

const String _fixedNonce = '2B81EA33B45BA438DB1E4DFC5375B5D6';

XiaoheiheAdapter _buildAdapter(
  FakeXhhTransport transport, {
  XhhCredentials? credentials,
}) {
  return XiaoheiheAdapter(
    transport: transport,
    credentials: () async => credentials,
    clock: () =>
        DateTime.fromMillisecondsSinceEpoch(1770287253000, isUtc: true),
    nonceFactory: () => _fixedNonce,
  );
}

Map<String, Object?> _profileBody({
  required int userid,
  String status = 'ok',
}) => <String, Object?>{
  'status': status,
  'msg': status == 'ok' ? '' : '请登录后使用该功能',
  'result': <String, Object?>{
    'account_detail': <String, Object?>{
      'username': '玩家$userid',
      'userid': userid,
      'ip_location': 'IP: 湖北',
      'signature': '',
      'bbs_info': <String, Object?>{
        'follow_num': 0,
        'fan_num': 1,
        'awd_num': 0,
        'be_favoured_num': 0,
        'post_link_num': 0,
      },
    },
  },
};

Map<String, XhhResponse> _profileResponses({
  required int userid,
  String status = 'ok',
}) => <String, XhhResponse>{
  '/bbs/app/profile/user/profile': jsonResponse(
    _profileBody(userid: userid, status: status),
  ),
};

void main() {
  group('登录态（POC 第一节口径）', () {
    test('带 Cookie 且返回 userid 与本人一致 → loggedIn=true，账号脱敏', () async {
      final FakeXhhTransport transport = FakeXhhTransport(
        _profileResponses(userid: 90000001),
      );
      final AdapterResult<LoginState> result = await _buildAdapter(
        transport,
        credentials: XhhCredentials('heybox_id=90000001; pkey=fixture'),
      ).checkLogin();
      expect(result.isOk, isTrue);
      expect(result.value!.loggedIn, isTrue);
      expect(result.value!.accountMasked, startsWith('已脱敏·'));
      expect(transport.lastCookie, contains('heybox_id='));
      // 判定请求的 userid 参数来自凭证的 heybox_id
      expect(transport.requests.single.queryParameters['userid'], '90000001');
    });

    test('匿名（公开资料 status=ok 但 userid 是别人的）→ 未登录，不把 ok 当登录', () async {
      // 公开资料匿名也返回 ok（poc 第一节：匿名读公开资料也算 ok），
      // 判定只能靠「返回 userid == 本人 heybox_id」。
      final FakeXhhTransport transport = FakeXhhTransport(<String, XhhResponse>{
        '/bbs/app/profile/user/profile': jsonResponse(
          _profileBody(userid: 90000001),
        ),
      });
      final AdapterResult<LoginState> result = await _buildAdapter(transport)
          .checkLogin();
      expect(result.isOk, isTrue);
      expect(result.value!.loggedIn, isFalse);
      expect(result.value!.accountMasked, isNull);
    });

    test('缺 heybox_id 直接返回未登录，不发请求', () async {
      final FakeXhhTransport transport = FakeXhhTransport(
        <String, XhhResponse>{},
      );
      final AdapterResult<LoginState> result = await _buildAdapter(
        transport,
        credentials: XhhCredentials('pkey=only-no-id'),
      ).checkLogin();
      expect(result.isOk, isTrue);
      expect(result.value!.loggedIn, isFalse);
      expect(transport.requests, isEmpty);
    });

    test('status=login → notLoggedIn，不抛异常', () async {
      final FakeXhhTransport transport = FakeXhhTransport(<String, XhhResponse>{
        '/bbs/app/profile/user/profile': jsonResponse(<String, Object?>{
          'status': 'login',
          'msg': '请登录后使用该功能',
        }),
      });
      final AdapterResult<LoginState> result = await _buildAdapter(
        transport,
        credentials: XhhCredentials('heybox_id=90000001'),
      ).checkLogin();
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.notLoggedIn);
    });

    test('凭证 toString 只含长度，不含 cookie 值', () {
      final XhhCredentials credentials = XhhCredentials(
        'heybox_id=secret-id; pkey=secret-value',
      );
      expect(credentials.toString(), isNot(contains('secret-value')));
      expect(credentials.toString(), contains('len='));
    });
  });

  group('公开资料与动态（POC 已验证读取）', () {
    test('fetchProfile 解析 username/userid/ip_location', () async {
      final FakeXhhTransport transport = FakeXhhTransport(
        _profileResponses(userid: 90000001),
      );
      final AdapterResult<XhhProfile> result = await _buildAdapter(transport)
          .fetchProfile(userid: 90000001);
      expect(result.isOk, isTrue);
      expect(result.value!.username, '玩家90000001');
      expect(result.value!.userid, 90000001);
      expect(result.value!.ipLocation, 'IP: 湖北');
    });

    test('fetchMoments 解析条目与游标；缺 linkid 的条目跳过', () async {
      final FakeXhhTransport transport = FakeXhhTransport(<String, XhhResponse>{
        '/bbs/app/profile/events': jsonResponse(<String, Object?>{
          'status': 'ok',
          'result': <String, Object?>{
            'moments': <Object?>[
              <String, Object?>{
                'linkid': '12345',
                'title': '某攻略帖',
                'create_at': 1770287253,
                'share_url': 'https://api.xiaoheihe.cn/bbs/app/link/12345',
                'content_type': 'link',
              },
              <String, Object?>{'title': '缺主键的条目'},
            ],
            'lastval': 'next-cursor-1',
          },
        }),
      });
      final AdapterResult<Page<XhhMoment>> result = await _buildAdapter(
        transport,
      ).fetchMoments(userid: 90000001);
      expect(result.isOk, isTrue);
      expect(result.value!.items.length, 1, reason: '缺 linkid 的条目跳过');
      expect(result.value!.items.first.linkId, '12345');
      expect(result.value!.items.first.title, '某攻略帖');
      expect(result.value!.cursor, 'next-cursor-1');
      expect(result.value!.hasMore, isTrue);
    });

    test('签名参数进入请求 URL：hkey/_time/nonce 与公共参数齐全', () async {
      final FakeXhhTransport transport = FakeXhhTransport(
        _profileResponses(userid: 90000001),
      );
      await _buildAdapter(transport).fetchProfile(userid: 90000001);
      final Uri uri = transport.requests.single;
      expect(uri.host, 'api.xiaoheihe.cn');
      expect(uri.queryParameters['hkey'], 'S30IS57');
      expect(uri.queryParameters['_time'], '1770287253');
      expect(uri.queryParameters['nonce'], _fixedNonce);
      expect(uri.queryParameters['os_type'], 'web');
      expect(uri.queryParameters['app'], 'heybox');
      expect(
        uri.queryParameters['device_id'],
        '2c2fef8385ccef915e3b3caf94e3aa06',
      );
    });

    test('status=show_captcha → rateLimited，不做绕过', () async {
      final FakeXhhTransport transport = FakeXhhTransport(<String, XhhResponse>{
        '/bbs/app/profile/events': jsonResponse(<String, Object?>{
          'status': 'show_captcha',
          'msg': '',
        }),
      });
      final AdapterResult<Page<XhhMoment>> result = await _buildAdapter(
        transport,
      ).fetchMoments(userid: 90000001);
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.rateLimited);
      expect(result.error!.code, 'show_captcha');
    });

    test('status=failed → apiError 带平台 msg', () async {
      final FakeXhhTransport transport = FakeXhhTransport(<String, XhhResponse>{
        '/bbs/app/profile/events': jsonResponse(<String, Object?>{
          'status': 'failed',
          'msg': '该内容已被删除',
        }),
      });
      final AdapterResult<Page<XhhMoment>> result = await _buildAdapter(
        transport,
      ).fetchMoments(userid: 90000001);
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.apiError);
      expect(result.error!.message, contains('该内容已被删除'));
    });

    test('200 但 body 不是 JSON → parse，不抛异常', () async {
      final FakeXhhTransport transport = FakeXhhTransport(<String, XhhResponse>{
        '/bbs/app/profile/events': textResponse('<html>unexpected</html>'),
      });
      final AdapterResult<Page<XhhMoment>> result = await _buildAdapter(
        transport,
      ).fetchMoments(userid: 90000001);
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.parse);
    });

    test('404 → unsupported；500 → network；传输异常 → network，均不抛异常', () async {
      final AdapterResult<Page<XhhMoment>> r404 = await _buildAdapter(
        FakeXhhTransport(<String, XhhResponse>{
          '/bbs/app/profile/events': textResponse('not found', status: 404),
        }),
      ).fetchMoments(userid: 90000001);
      expect(r404.error!.kind, AdapterErrorKind.unsupported);

      final AdapterResult<Page<XhhMoment>> r500 = await _buildAdapter(
        FakeXhhTransport(<String, XhhResponse>{
          '/bbs/app/profile/events': textResponse('oops', status: 500),
        }),
      ).fetchMoments(userid: 90000001);
      expect(r500.error!.kind, AdapterErrorKind.network);

      final AdapterResult<Page<XhhMoment>> rNet = await _buildAdapter(
        FakeXhhTransport(
          <String, XhhResponse>{},
          throwPaths: <String>{'/bbs/app/profile/events'},
        ),
      ).fetchMoments(userid: 90000001);
      expect(rNet.error!.kind, AdapterErrorKind.network);

      final AdapterResult<Page<XhhMoment>> r302 = await _buildAdapter(
        FakeXhhTransport(<String, XhhResponse>{
          '/bbs/app/profile/events': textResponse(
            '',
            status: 302,
            location: 'https://www.xiaoheihe.cn/',
          ),
        }),
      ).fetchMoments(userid: 90000001);
      expect(r302.error!.kind, AdapterErrorKind.rateLimited);
    });
  });

  group('不支持的能力（按 POC/#11 结论不硬写）', () {
    test('收藏列表：返回 unsupported 带证据路径，不发请求', () async {
      final FakeXhhTransport transport = FakeXhhTransport(
        <String, XhhResponse>{},
      );
      final AdapterResult<Page<XhhMoment>> result = await _buildAdapter(
        transport,
        credentials: XhhCredentials('heybox_id=90000001'),
      ).fetchFavorites();
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.unsupported);
      expect(result.error!.evidence, contains('poc/records/05-xiaoheihe.md'));
      expect(result.error!.evidence, contains('poc/evidence/11-xiaoheihe.log'));
      expect(result.error!.message, contains('404'));
      expect(transport.requests, isEmpty);
    });

    test('点赞列表：返回 unsupported 带原因，不发请求', () async {
      final FakeXhhTransport transport = FakeXhhTransport(
        <String, XhhResponse>{},
      );
      final AdapterResult<Page<XhhMoment>> result = await _buildAdapter(
        transport,
        credentials: XhhCredentials('heybox_id=90000001'),
      ).fetchLikes();
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.unsupported);
      expect(
        result.error!.evidence,
        contains('poc/records/05-xiaoheihe.md 第五节'),
      );
      expect(transport.requests, isEmpty);
    });
  });

  group('跳转链接与限流', () {
    test('网页回退链接；应用 scheme 按契约产出（标注未验证）', () {
      final XiaoheiheAdapter adapter = _buildAdapter(
        FakeXhhTransport(<String, XhhResponse>{}),
      );
      expect(
        adapter.buildJumpUrl('12345'),
        'https://www.xiaoheihe.cn/app/bbs/link/12345',
      );
      expect(
        adapter.buildJumpUrl('12345', preferAppScheme: true),
        'heybox://link/12345',
      );
    });

    test('限流参数与 arch 契约一致（100/2000ms/2 次，D4 出处，未实测）', () {
      final RateLimitPolicy policy = _buildAdapter(
        FakeXhhTransport(<String, XhhResponse>{}),
      ).rateLimit;
      expect(policy.batchSize, 100);
      expect(policy.intervalMs, 2000);
      expect(policy.maxRetries, 2);
      expect(policy.verified, isFalse);
      expect(policy.source, contains('D4'));
      expect(policy.backoff, contains('show_captcha'));
    });
  });
}
