import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:bookmarkhub_android/data/platform/adapters.dart';
import 'package:bookmarkhub_android/core/http_transport.dart';
import 'package:bookmarkhub_android/data/platform/xiaoheihe_signer.dart';

class _QueueTransport implements HttpTransport {
  _QueueTransport(this.responses);

  final List<HttpTextResponse> responses;
  final List<Uri> requests = <Uri>[];
  final List<Map<String, String>> headers = <Map<String, String>>[];

  @override
  Future<HttpTextResponse> get(
    Uri url, {
    Map<String, String> headers = const <String, String>{},
  }) async {
    requests.add(url);
    this.headers.add(headers);
    if (responses.isEmpty) {
      throw StateError('没有更多假响应');
    }
    return responses.removeAt(0);
  }
}

Map<String, Object?> _okPage(
  List<Map<String, Object?>> links, {
  int totalPage = 1,
}) => <String, Object?>{
  'status': 'ok',
  'msg': '',
  'result': links,
  'total_page': totalPage,
};

HttpTextResponse _json(Object body) =>
    HttpTextResponse(statusCode: 200, body: jsonEncode(body));

void main() {
  const String cookie = 'heybox_id=555; user_pkey=TOKEN';

  group('小黑盒签名', () {
    test('固定向量与参考实现一致', () {
      expect(
        XiaoheiheSigner.hkey(
          path: '/bbs/web/profile/favours',
          timestamp: 1790000000,
          nonce: '0123456789ABCDEF0123456789ABCDEF',
        ),
        'PI10384',
      );
    });

    test('随机 nonce 为 32 位大写十六进制', () {
      expect(XiaoheiheSigner.randomNonce(), matches(RegExp(r'^[0-9A-F]{32}$')));
    });
  });

  group('XiaoheiheAdapter 请求与解析', () {
    const String nonce = '0123456789ABCDEF0123456789ABCDEF';
    final DateTime fixedTime = DateTime.fromMillisecondsSinceEpoch(
      1790000000 * 1000,
      isUtc: true,
    );

    test('signedUri 带齐环境参数、hkey 与 heybox_id', () {
      final XiaoheiheAdapter adapter = XiaoheiheAdapter(
        transport: _QueueTransport(const <HttpTextResponse>[]),
        cookie: cookie,
        clock: () => fixedTime,
        nonceFactory: () => nonce,
      );
      final Uri uri = adapter.signedUri(
        '/bbs/web/profile/favours',
        <String, String>{'limit': '20', 'offset': '0', 'userid': '555'},
      );
      expect(uri.host, 'api.xiaoheihe.cn');
      expect(uri.path, '/bbs/web/profile/favours');
      expect(uri.queryParameters['heybox_id'], '555');
      expect(uri.queryParameters['userid'], '555');
      expect(uri.queryParameters['_time'], '1790000000');
      expect(uri.queryParameters['nonce'], nonce);
      expect(uri.queryParameters['hkey'], 'PI10384');
      expect(uri.queryParameters['app'], 'heybox');
      expect(uri.queryParameters['x_app'], 'heybox_website');
    });

    test('Cookie 解析大小写不敏感并能取备用账号字段', () {
      expect(
        XiaoheiheAdapter.cookieValue('HEYBOX_ID=9; x=1', 'heybox_id'),
        '9',
      );
      expect(
        XiaoheiheAdapter.cookieValue('a=1; user_heybox_id=8', 'user_heybox_id'),
        '8',
      );
      expect(XiaoheiheAdapter.cookieValue('a=1', 'heybox_id'), '');
    });

    test('checkLogin：无 heybox_id 直接判未登录且不发请求', () async {
      final _QueueTransport transport = _QueueTransport(
        const <HttpTextResponse>[],
      );
      final XiaoheiheAdapter adapter = XiaoheiheAdapter(
        transport: transport,
        cookie: 'user_pkey=ONLY',
      );
      expect(await adapter.checkLogin(), LoginStatus.notLoggedIn);
      expect(transport.requests, isEmpty);
    });

    test('checkLogin：ok 有效、login 未登录、验证参数失败按网络失败、验证码按风控', () async {
      final _QueueTransport transport = _QueueTransport(<HttpTextResponse>[
        _json(<String, Object?>{
          'status': 'ok',
          'result': <String, Object?>{'total': 0},
        }),
        _json(<String, Object?>{'status': 'login', 'msg': '请先登录'}),
        _json(<String, Object?>{'status': 'failed', 'msg': '验证参数错误'}),
        _json(<String, Object?>{'status': 'show_captcha', 'msg': '请完成安全验证'}),
      ]);
      final XiaoheiheAdapter adapter = XiaoheiheAdapter(
        transport: transport,
        cookie: cookie,
      );

      expect(await adapter.checkLogin(), LoginStatus.valid);
      expect(await adapter.checkLogin(), LoginStatus.notLoggedIn);
      expect(await adapter.checkLogin(), LoginStatus.networkError);
      expect(await adapter.checkLogin(), LoginStatus.riskControl);
      expect(transport.requests, hasLength(4));
      expect(transport.requests.first.queryParameters['limit'], '1');
      expect(transport.headers.first['Cookie'], cookie);
    });

    test('listFolders 返回唯一「全部收藏」与总数', () async {
      final _QueueTransport transport = _QueueTransport(<HttpTextResponse>[
        _json(<String, Object?>{
          'status': 'ok',
          'result': <String, Object?>{
            'total': 21,
            'links': <Object?>[
              <String, Object?>{'linkid': '1', 'title': 't'},
            ],
          },
        }),
      ]);
      final XiaoheiheAdapter adapter = XiaoheiheAdapter(
        transport: transport,
        cookie: cookie,
        clock: () => fixedTime,
        nonceFactory: () => nonce,
      );
      final List<RemoteFolder> folders = await adapter.listFolders();
      expect(folders, hasLength(1));
      expect(folders.single.id, xiaoheiheAllFolderId);
      expect(folders.single.name, xiaoheiheAllFolderName);
      expect(folders.single.count, 21);
      expect(transport.requests.single.queryParameters['limit'], '1');
    });

    test('fetchPage 解析标题/摘要/作者/封面/话题并正确分页', () async {
      final List<Map<String, Object?>> firstPage = <Map<String, Object?>>[
        <String, Object?>{
          'linkid': '7001',
          'title': '测试帖子',
          'description': '<p>正文摘要 &amp; 更多</p>',
          'link_user': '作者甲',
          'link_user_id': '12345',
          'thumbs': <Object?>['https://cdn.max-c.com/cover.jpg'],
          'topics': <Object?>[
            <String, Object?>{'name': '艾尔登法环'},
          ],
          'create_at': '1767000000',
          'link_award_num': 12,
          'comment_num': 3,
        },
        <String, Object?>{
          'linkid': 7002,
          'link': <String, Object?>{'title': '嵌套标题', 'description': '嵌套摘要'},
          'user': <String, Object?>{'username': '作者乙', 'heybox_id': '222'},
          'imgs': <Object?>['https://cdn.max-c.com/img2.jpg'],
        },
        for (int i = 0; i < 18; i++)
          <String, Object?>{'linkid': '${7100 + i}', 'title': '填充$i'},
      ];
      final _QueueTransport transport = _QueueTransport(<HttpTextResponse>[
        _json(_okPage(firstPage, totalPage: 2)),
        _json(
          _okPage(<Map<String, Object?>>[
            <String, Object?>{
              'linkid': '7200',
              'title': '',
              'description': '<b>只有描述</b>',
            },
          ], totalPage: 2),
        ),
      ]);
      final XiaoheiheAdapter adapter = XiaoheiheAdapter(
        transport: transport,
        cookie: cookie,
        clock: () => fixedTime,
        nonceFactory: () => nonce,
      );
      const RemoteFolder folder = RemoteFolder(
        id: xiaoheiheAllFolderId,
        name: xiaoheiheAllFolderName,
      );

      final FetchPage page1 = await adapter.fetchPage(folder, 1);
      expect(page1.items, hasLength(20));
      // 真实响应首页可能不足 limit（20 < 100），应继续按顶层 total_page 翻页。
      expect(page1.hasMore, isTrue);
      expect(transport.requests.first.queryParameters['limit'], '100');
      expect(transport.requests.first.queryParameters['offset'], '0');
      expect(transport.requests.first.queryParameters['userid'], '555');

      final PlatformItem first = page1.items.first;
      expect(first.platform, platformXiaoheihe);
      expect(first.nativeId, '7001');
      expect(first.title, '测试帖子');
      expect(first.summary, '正文摘要 & 更多');
      expect(first.coverUrl, 'https://cdn.max-c.com/cover.jpg');
      expect(first.authorName, '作者甲');
      expect(
        first.authorUrl,
        'https://www.xiaoheihe.cn/app/user/profile/12345',
      );
      expect(first.url, 'https://www.xiaoheihe.cn/app/bbs/link/7001');
      expect(first.jumpUrl, 'https://www.xiaoheihe.cn/app/bbs/link/7001');
      expect(first.collectedAt, formatEpochSeconds(1767000000));
      expect(first.timeConfidence, 'exact');
      expect(first.sourceFolderId, xiaoheiheAllFolderId);
      expect(first.sourceFolderName, xiaoheiheAllFolderName);
      expect(first.extra['topic'], '艾尔登法环');
      expect(first.extra['publishTime'], '1767000000');
      expect(first.extra['awardCount'], 12);
      expect(first.extra['commentCount'], 3);

      final PlatformItem second = page1.items[1];
      expect(second.nativeId, '7002');
      expect(second.title, '嵌套标题');
      expect(second.summary, '嵌套摘要');
      expect(second.authorName, '作者乙');
      expect(second.authorUrl, 'https://www.xiaoheihe.cn/app/user/profile/222');
      expect(second.coverUrl, 'https://cdn.max-c.com/img2.jpg');

      final FetchPage page2 = await adapter.fetchPage(folder, 2);
      expect(page2.items, hasLength(1));
      expect(page2.items.single.title, '只有描述');
      expect(page2.hasMore, isFalse);
      expect(transport.requests[1].queryParameters['offset'], '100');
    });

    test('安卓端 jumpUrl 走 heybox scheme，桌面端回退网页', () {
      final XiaoheiheAdapter android = XiaoheiheAdapter(
        transport: _QueueTransport(const <HttpTextResponse>[]),
        cookie: cookie,
        isAndroid: true,
      );
      final XiaoheiheAdapter desktop = XiaoheiheAdapter(
        transport: _QueueTransport(const <HttpTextResponse>[]),
        cookie: cookie,
        isAndroid: false,
      );
      const RemoteFolder folder = RemoteFolder(
        id: xiaoheiheAllFolderId,
        name: xiaoheiheAllFolderName,
      );
      // 直接验证公开的 buildJumpUrl 口径。
      expect(
        buildJumpUrl(
          platform: platformXiaoheihe,
          nativeId: '7001',
          url: 'https://www.xiaoheihe.cn/app/bbs/link/7001',
          isAndroid: true,
        ),
        'heybox://link/7001',
      );
      expect(
        buildJumpUrl(
          platform: platformXiaoheihe,
          nativeId: '7001',
          url: 'https://www.xiaoheihe.cn/app/bbs/link/7001',
          isAndroid: false,
        ),
        'https://www.xiaoheihe.cn/app/bbs/link/7001',
      );
      expect(folder.id, xiaoheiheAllFolderId);
      expect(android.isAndroid, isTrue);
      expect(desktop.isAndroid, isFalse);
    });
  });
}
