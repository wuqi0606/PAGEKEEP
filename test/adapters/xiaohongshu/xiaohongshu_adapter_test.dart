/// 小红书只读适配器夹具测试：固定 JSON 回放，不开真实页面、不发真实网络、不用真实账号。
library;

import 'dart:io';

import 'package:bookmark_hub/adapters/xiaohongshu/xiaohongshu_adapter.dart';
import 'package:bookmark_hub/adapters/xiaohongshu/xiaohongshu_credentials.dart';
import 'package:bookmark_hub/adapters/xiaohongshu/xiaohongshu_interceptor.dart';
import 'package:bookmark_hub/adapters/xiaohongshu/xiaohongshu_interceptor_script.dart';
import 'package:bookmark_hub/adapters/xiaohongshu/xiaohongshu_models.dart';
import 'package:bookmark_hub/adapters/xiaohongshu/xiaohongshu_result.dart';
import 'package:bookmark_hub/core/models/item.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_channel.dart';

const String _fixtures = 'test/adapters/xiaohongshu/fixtures';

String _read(String name) => File('$_fixtures/$name').readAsStringSync();

XhsAdapter _buildAdapter(
  FakeXhsWebViewChannel channel, {
  XhsCredentials? credentials,
}) {
  return XhsAdapter(
    channel: channel,
    credentials: () async =>
        credentials ?? XhsCredentials('web_session=fixture; a1=fixture-device'),
    batchIdFactory: () => 'xhs-batch-fixture',
    clock: () => DateTime.utc(2026, 12, 7, 7),
  );
}

void main() {
  group('凭证', () {
    test('toString 不含 cookie 值', () {
      final XhsCredentials credentials = XhsCredentials(
        'web_session=secret-value; a1=x',
      );
      expect(credentials.toString(), isNot(contains('secret-value')));
      expect(credentials.toString(), contains('len='));
    });

    test('缺 web_session 时 isUsable=false', () {
      expect(XhsCredentials('a1=only-device').isUsable, isFalse);
      expect(XhsCredentials('web_session=s1').isUsable, isTrue);
    });
  });

  group('登录态（#11 实测口径：页面内 user.loggedIn）', () {
    test('页面返回 loggedIn=true 时判定已登录，账号标识脱敏', () async {
      final FakeXhsWebViewChannel channel = FakeXhsWebViewChannel(<String>[
        _read('me_login_state.json'),
      ]);
      final AdapterResult<LoginState> result = await _buildAdapter(channel)
          .checkLogin();

      expect(result.isOk, isTrue);
      expect(result.value!.loggedIn, isTrue);
      expect(result.value!.accountMasked, startsWith('已脱敏·'));
      expect(result.value!.accountMasked, isNot(contains('5ff0e6d3')));
      // cookie 只在通道参数里传递
      expect(channel.opens.single.$2, contains('web_session='));
      // 用完关闭通道
      expect(channel.closeCount, 1);
    });

    test('页面返回 loggedIn=false 时返回成功但未登录，不抛异常', () async {
      final FakeXhsWebViewChannel channel = FakeXhsWebViewChannel(<String>[
        _read('me_login_state_loggedout.json'),
      ]);
      final AdapterResult<LoginState> result = await _buildAdapter(channel)
          .checkLogin();

      expect(result.isOk, isTrue);
      expect(result.value!.loggedIn, isFalse);
      expect(result.value!.accountMasked, isNull);
    });

    test('缺 web_session 直接返回 notLoggedIn，不打开页面', () async {
      final FakeXhsWebViewChannel channel = FakeXhsWebViewChannel(<String>[]);
      final XhsAdapter adapter = _buildAdapter(
        channel,
        credentials: XhsCredentials('a1=only-device-no-login'),
      );
      final AdapterResult<LoginState> result = await adapter.checkLogin();

      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.notLoggedIn);
      expect(channel.opens, isEmpty);
    });

    test('页面返回带 JS error 的状态 → parse', () async {
      final FakeXhsWebViewChannel channel = FakeXhsWebViewChannel(<String>[
        '{"loggedIn":false,"userId":"","inAntiSpamChecking":false,"error":"TypeError: x is not a function"}',
      ]);
      final AdapterResult<LoginState> result = await _buildAdapter(channel)
          .checkLogin();

      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.parse);
    });

    test('通道打开失败 → network，不抛异常', () async {
      final FakeXhsWebViewChannel channel = FakeXhsWebViewChannel(<String>[
        _read('me_login_state.json'),
      ], throwOnOpen: true);
      final AdapterResult<LoginState> result = await _buildAdapter(channel)
          .checkLogin();

      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.network);
      // 失败也要关闭通道
      expect(channel.closeCount, 1);
    });

    test('反作弊检查中只透出信号，不当作登录失败', () async {
      final FakeXhsWebViewChannel channel = FakeXhsWebViewChannel(<String>[
        _read('me_login_state_antispam.json'),
      ]);
      final AdapterResult<LoginState> result = await _buildAdapter(channel)
          .checkLogin();

      expect(result.isOk, isTrue);
      expect(result.value!.loggedIn, isTrue);
      expect(result.value!.inAntiSpamChecking, isTrue);
    });
  });

  group('收藏列表与点赞列表（按 #11 结论不硬写）', () {
    test('fetchFavorites 返回 unsupported 并带证据路径，不发请求', () async {
      final FakeXhsWebViewChannel channel = FakeXhsWebViewChannel(<String>[]);
      final AdapterResult<Page<Item>> result = await _buildAdapter(channel)
          .fetchFavorites();

      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.unsupported);
      expect(result.error!.message, contains('未捕获'));
      expect(result.error!.evidence, contains('poc/records/04-xiaohongshu.md'));
      expect(result.error!.evidence, contains('11-xiaohongshu.log'));
      expect(channel.opens, isEmpty);
    });

    test('fetchLikes 返回 unsupported 并带证据路径，不发请求', () async {
      final FakeXhsWebViewChannel channel = FakeXhsWebViewChannel(<String>[]);
      final AdapterResult<Page<Item>> result = await _buildAdapter(channel)
          .fetchLikes();

      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.unsupported);
      expect(result.error!.message, contains('未确认'));
      expect(result.error!.evidence, contains('poc/records/04-xiaohongshu.md'));
      expect(channel.opens, isEmpty);
    });

    test('write 返回 unsupported，未打开页面', () async {
      final FakeXhsWebViewChannel channel = FakeXhsWebViewChannel(<String>[]);
      final AdapterResult<WriteResult> result = await _buildAdapter(channel)
          .write(
            const XhsWriteRequest(
              itemId: 'xiaohongshu:1:favorite',
              action: 'favorite_off',
            ),
          );

      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.unsupported);
      expect(result.error!.evidence, contains('第五'));
      expect(channel.opens, isEmpty);
    });
  });

  group('拦截报文解析（纯逻辑，与 POC pickNotes 对齐）', () {
    test('三种载体（user_posted/user_faved/feed）的笔记都被解析', () {
      final List<CapturedRecord> records = XhsInterceptor.parseDump(
        _read('captures.json'),
      );
      expect(records.length, 5);

      final List<XhsNote> notes = XhsInterceptor.extractNotes(records);
      // homefeed 是噪声路径，坏 body 记录跳过
      expect(notes.length, 3);
      expect(notes.map((XhsNote n) => n.noteId).toList(), <String>[
        '6a6f85340000000025011284',
        '6b7f8534000000002501abcd',
        '6c8f8534000000002501ef01',
      ]);
    });

    test('字段解析：displayTitle/camelCase、cover 兜底 image_list、毫秒时间', () {
      final List<XhsNote> notes = XhsInterceptor.extractNotes(
        XhsInterceptor.parseDump(_read('captures.json')),
      );
      final XhsNote first = notes.first;
      expect(first.title, '夹具笔记：周末露营装备清单');
      expect(first.coverUrl, 'https://example.invalid/cover1.jpg');
      expect(first.authorName, '夹具用户A');
      expect(first.collectedAtMs, 1796600000000);
      expect(first.sourcePath, '/api/sns/web/v1/user_posted');

      final XhsNote camel = notes[1];
      expect(camel.title, '夹具笔记：城市咖啡地图');
      expect(camel.authorName, '夹具用户B');

      final XhsNote imageList = notes[2];
      expect(imageList.title, '夹具笔记：深夜自习室');
      expect(imageList.coverUrl, 'https://example.invalid/cover3.jpg');
      expect(imageList.collectedAtMs, isNull);
    });

    test('重复 noteId 去重', () {
      final List<XhsNote> notes = XhsInterceptor.extractNotes(
        XhsInterceptor.parseDump(_read('captures_dedup.json')),
      );
      expect(notes.length, 1);
    });

    test('非法 dump（非 JSON / 非数组）返回空列表不抛异常', () {
      expect(XhsInterceptor.parseDump('不是 JSON'), isEmpty);
      expect(XhsInterceptor.parseDump('{"a":1}'), isEmpty);
      expect(XhsInterceptor.parseDump(''), isEmpty);
    });

    test('路径不在 /api/sns/web/v1/ 下的记录被丢弃', () {
      final CapturedRecord? record = XhsInterceptor.parseRecord(
        <String, Object?>{
          'kind': 'fetch',
          'method': 'GET',
          'path': 'https://as.xiaohongshu.com/api/sec/v1/ds',
          'status': 200,
          'body': '{}',
        },
      );
      expect(record, isNull);
    });

    test('登录状态解析：非法 JSON 返回 null 不抛异常', () {
      expect(XhsInterceptor.parseLoginStateJson('坏值'), isNull);
      expect(XhsInterceptor.parseLoginStateJson('[1,2]'), isNull);
    });
  });

  group('normalizeDump 与字段映射', () {
    test('截获报文标准化为 Item，毫秒时间转 ISO 8601（UTC）', () {
      final FakeXhsWebViewChannel channel = FakeXhsWebViewChannel(<String>[]);
      final AdapterResult<Page<Item>> result = _buildAdapter(channel)
          .normalizeDump(_read('captures.json'));

      expect(result.isOk, isTrue);
      final Page<Item> page = result.value!;
      expect(page.items.length, 3);
      expect(page.total, 3);
      expect(page.hasMore, isFalse);

      final Item first = page.items.first;
      expect(first.id, 'xiaohongshu:6a6f85340000000025011284:favorite');
      expect(first.contentKey, 'xiaohongshu:6a6f85340000000025011284');
      expect(first.platform, Platform.xiaohongshu);
      expect(first.sourceType, SourceType.favorite);
      expect(first.nativeId, '6a6f85340000000025011284');
      expect(first.title, '夹具笔记：周末露营装备清单');
      expect(
        first.url,
        'https://www.xiaohongshu.com/explore/6a6f85340000000025011284',
      );
      expect(first.jumpUrl, first.url);
      expect(first.coverUrl, 'https://example.invalid/cover1.jpg');
      expect(first.authorName, '夹具用户A');
      expect(first.collectedAt, DateTime.utc(2026, 12, 6, 23, 33, 20));
      expect(first.timeConfidence, TimeConfidence.exact);
      expect(first.favoriteState, StateValue.on);
      expect(first.likeState, StateValue.unknown);
      expect(first.status, ItemStatus.available);
      expect(first.importBatchId, 'xhs-batch-fixture');

      final Item noTime = page.items.last;
      expect(noTime.collectedAt, isNull);
      expect(noTime.timeConfidence, TimeConfidence.unknown);
    });

    test('非法 dump → parse 失败', () {
      final AdapterResult<Page<Item>> result = _buildAdapter(
        FakeXhsWebViewChannel(<String>[]),
      ).normalizeDump('坏报文');
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.parse);
    });

    test('缺 noteId 的条目 → parse 失败，不静默丢弃', () {
      final AdapterResult<Page<Item>> result = _buildAdapter(
        FakeXhsWebViewChannel(<String>[]),
      ).normalizeDump(_read('captures_missing_id.json'));
      expect(result.isFailure, isTrue);
      expect(result.error!.kind, AdapterErrorKind.parse);
      expect(result.error!.message, contains('noteId'));
    });
  });

  group('链接与限流', () {
    test('buildJumpUrl 默认网页链接；scheme 形态合法才给端内链接（未验证默认不用）', () {
      final XhsAdapter adapter = _buildAdapter(
        FakeXhsWebViewChannel(<String>[]),
      );
      expect(
        adapter.buildJumpUrl('6a6f85340000000025011284'),
        'https://www.xiaohongshu.com/explore/6a6f85340000000025011284',
      );
      expect(
        adapter.buildJumpUrl('6a6f85340000000025011284', preferAppScheme: true),
        'xhsdiscover://item/6a6f85340000000025011284',
      );
      // 非法 ID 回退网页链接
      expect(
        adapter.buildJumpUrl('bad_id', preferAppScheme: true),
        'https://www.xiaohongshu.com/explore/bad_id',
      );
    });

    test('rateLimit 与契约一致且标注未实测', () {
      final RateLimitPolicy policy = _buildAdapter(
        FakeXhsWebViewChannel(<String>[]),
      ).rateLimit;
      expect(policy.batchSize, 200);
      expect(policy.intervalMs, 3000);
      expect(policy.maxRetries, 1);
      expect(policy.verified, isFalse);
      expect(policy.source, contains('4.4'));
    });

    test('注入脚本包含 hook 与 loginState 关键点，且可重复注入安全', () {
      final String script = _buildAdapter(FakeXhsWebViewChannel(<String>[]))
          .interceptorScript;
      expect(script, contains('XMLHttpRequest'));
      expect(script, contains('window.fetch'));
      expect(script, contains('user.loggedIn'));
      expect(script, contains('__XHS_COLLECTOR__'));
      expect(script, contains('XhsCollectorBridge'));
      // 幂等守卫：重复注入直接 return
      expect(script, contains('if (window.__XHS_COLLECTOR__) return;'));
      // 与 POC 常量一致：只读 v0.1 不含自动点击入口调用
      expect(kXhsInterceptorScript, contains('triggerCollect'));
    });
  });
}
