/// B站写执行器夹具测试：假传输回放，不发真实网络、不用真实账号。
///
/// 按「输入形态 × 分类」覆盖四分类 + 轮询两分支 + 参数边界。
library;

import 'package:bookmark_hub/core/models/item.dart';
import 'package:bookmark_hub/core/models/write_job.dart';
import 'package:bookmark_hub/write/executors/bilibili_write_executor.dart';
import 'package:bookmark_hub/write/write_executor.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_fixtures.dart';

const String _likePath = '/x/web-interface/archive/like';
const String _favPath = '/x/v3/fav/resource/deal';
const String _likeReadPath = '/x/web-interface/archive/has/like';
const String _favReadPath = '/x/v3/fav/resource/list';

BilibiliWriteExecutor _executor(
  FakeBiliWriteTransport transport, {
  int likePolls = 2,
  int favPolls = 2,
}) {
  return BilibiliWriteExecutor(
    credentials: () async => fakeCredentials(),
    transport: transport,
    clock: () => DateTime.utc(2026, 12, 7, 9),
    sleepFn: (_) async {}, // 测试消除真实等待
    pollConfig: BiliPollConfig(likeMaxPolls: likePolls, favMaxPolls: favPolls),
  );
}

void main() {
  group('四分类（如实不伪装）', () {
    test('likeOn 成功且回读确认 → succeeded，表单体含 like=1 与 csrf', () async {
      final FakeBiliWriteTransport transport = FakeBiliWriteTransport(
        postResponses: <String>[biliBody(0)],
        getScript: <String>[biliBody(0, data: 1)],
      );
      final WriteExecutionResult result = await _executor(transport)
          .execute(WriteAction.likeOn, buildBiliItem());

      expect(result.kind, WriteOutcomeKind.succeeded);
      final (String path, String body) = transport.postRequests.single;
      expect(path, _likePath);
      expect(body, contains('like=1'));
      expect(body, contains('csrf='));
      // 回读轮询发生了：has/like 至少查一次
      expect(
        transport.getRequests.map((Uri u) => u.path),
        contains(_likeReadPath),
      );
    });

    test('favoriteOn 成功且回读确认 → succeeded（mediaId 取自 sourceFolderId）', () async {
      final FakeBiliWriteTransport transport = FakeBiliWriteTransport(
        postResponses: <String>[biliBody(0)],
        getScript: <String>[
          biliBody(
            0,
            data: <String, Object?>{
              'medias': <Object?>[
                <String, Object?>{'id': 80433022, 'bvid': 'BV1wtest'},
              ],
            },
          ),
        ],
      );
      final WriteExecutionResult result = await _executor(transport)
          .execute(WriteAction.favoriteOn, buildBiliItem());

      expect(result.kind, WriteOutcomeKind.succeeded);
      final (String path, String body) = transport.postRequests.single;
      expect(path, _favPath);
      expect(body, contains('add_media_ids=49185198'));
      expect(body, contains('rid=80433022'));
      expect(
        transport.getRequests.map((Uri u) => u.path),
        contains(_favReadPath),
      );
    });

    test('写请求返回 -101 → failed(not_logged_in)，不回读', () async {
      final FakeBiliWriteTransport transport = FakeBiliWriteTransport(
        postResponses: <String>[biliBody(-101, message: '账号未登录')],
      );
      final WriteExecutionResult result = await _executor(transport)
          .execute(WriteAction.likeOn, buildBiliItem());

      expect(result.kind, WriteOutcomeKind.failed);
      expect(result.errorCode, 'not_logged_in');
      expect(transport.getRequests, isEmpty, reason: '写失败不回读');
    });

    test('写请求返回 -412 风控 → failed 且带风控码', () async {
      final FakeBiliWriteTransport transport = FakeBiliWriteTransport(
        postResponses: <String>[biliBody(-412)],
      );
      final WriteExecutionResult result = await _executor(transport)
          .execute(WriteAction.likeOn, buildBiliItem());

      expect(result.kind, WriteOutcomeKind.failed);
      expect(result.errorCode, '-412');
    });

    test('写请求返回其他业务码 → failed 带平台 message', () async {
      final FakeBiliWriteTransport transport = FakeBiliWriteTransport(
        postResponses: <String>[biliBody(-400, message: '请求错误')],
      );
      final WriteExecutionResult result = await _executor(transport)
          .execute(WriteAction.likeOn, buildBiliItem());

      expect(result.kind, WriteOutcomeKind.failed);
      expect(result.errorCode, '-400');
      expect(result.message, contains('请求错误'));
    });

    test('写请求网络异常 → unknown（结果未知，不伪装成功）', () async {
      final FakeBiliWriteTransport transport = FakeBiliWriteTransport(
        throwPost: true,
      );
      final WriteExecutionResult result = await _executor(transport)
          .execute(WriteAction.likeOn, buildBiliItem());

      expect(result.kind, WriteOutcomeKind.unknown);
      expect(result.errorCode, 'network');
    });

    test('写响应不是合法 JSON → unknown（结果未知）', () async {
      final FakeBiliWriteTransport transport = FakeBiliWriteTransport(
        postResponses: <String>['<html>blocked</html>'],
      );
      final WriteExecutionResult result = await _executor(transport)
          .execute(WriteAction.likeOn, buildBiliItem());

      expect(result.kind, WriteOutcomeKind.unknown);
      expect(result.errorCode, 'invalid_response');
    });

    test('likeOff/favoriteOff 映射到 like=2 与 del_media_ids（#11 口径）', () async {
      final FakeBiliWriteTransport likeTransport = FakeBiliWriteTransport(
        postResponses: <String>[biliBody(0)],
        getScript: <String>[biliBody(0, data: 0)],
      );
      final WriteExecutionResult offResult = await _executor(likeTransport)
          .execute(WriteAction.likeOff, buildBiliItem());
      expect(offResult.kind, WriteOutcomeKind.succeeded);
      expect(likeTransport.postRequests.single.$2, contains('like=2'));

      final FakeBiliWriteTransport favTransport = FakeBiliWriteTransport(
        postResponses: <String>[biliBody(0)],
        getScript: <String>[
          biliBody(0, data: <String, Object?>{'medias': <Object?>[]}),
        ],
      );
      final WriteExecutionResult favOffResult = await _executor(favTransport)
          .execute(WriteAction.favoriteOff, buildBiliItem());
      expect(favOffResult.kind, WriteOutcomeKind.succeeded);
      expect(
        favTransport.postRequests.single.$2,
        contains('del_media_ids=49185198'),
      );
    });
  });

  group('动作与参数边界（明确错误不是未知）', () {
    test('凭证缺失 → failed(not_logged_in)，不发请求', () async {
      final FakeBiliWriteTransport transport = FakeBiliWriteTransport();
      final BilibiliWriteExecutor executor = BilibiliWriteExecutor(
        credentials: () async => null,
        transport: transport,
        sleepFn: (_) async {},
      );
      final WriteExecutionResult result = await executor.execute(
        WriteAction.likeOn,
        buildBiliItem(),
      );

      expect(result.kind, WriteOutcomeKind.failed);
      expect(result.errorCode, 'not_logged_in');
      expect(transport.postRequests, isEmpty);
    });

    test('凭证缺 csrf（无 bili_jct）→ failed(not_logged_in)', () async {
      final FakeBiliWriteTransport transport = FakeBiliWriteTransport();
      final BilibiliWriteExecutor executor = BilibiliWriteExecutor(
        credentials: () async =>
            BiliWriteCredentials('SESSDATA=only-sessdata-no-csrf'),
        transport: transport,
        sleepFn: (_) async {},
      );
      final WriteExecutionResult result = await executor.execute(
        WriteAction.likeOn,
        buildBiliItem(),
      );

      expect(result.kind, WriteOutcomeKind.failed);
      expect(result.errorCode, 'not_logged_in');
      expect(transport.postRequests, isEmpty);
    });

    test('收藏动作缺收藏夹 ID → failed(missing_media_id)，不发请求', () async {
      final FakeBiliWriteTransport transport = FakeBiliWriteTransport();
      final Item noFolder = buildBiliItem(folderId: '');
      final WriteExecutionResult result = await _executor(transport)
          .execute(WriteAction.favoriteOn, noFolder);

      expect(result.kind, WriteOutcomeKind.failed);
      expect(result.errorCode, 'missing_media_id');
      expect(transport.postRequests, isEmpty);
    });

    test('nativeId 非 BV 且 extra 无 aid → failed(missing_aid)', () async {
      final FakeBiliWriteTransport transport = FakeBiliWriteTransport();
      final Item noAid = buildBiliItem(nativeId: 'BV1only', aid: null);
      final WriteExecutionResult result = await _executor(transport)
          .execute(WriteAction.likeOn, noAid);

      expect(result.kind, WriteOutcomeKind.failed);
      expect(result.errorCode, 'missing_aid');
      expect(transport.postRequests, isEmpty);
    });

    test('nativeId 是纯数字 aid 时直接使用（like 条目形态）', () async {
      final FakeBiliWriteTransport transport = FakeBiliWriteTransport(
        postResponses: <String>[biliBody(0)],
        getScript: <String>[biliBody(0, data: 1)],
      );
      final Item likeItem = buildBiliItem(nativeId: '80433022', aid: null);
      final WriteExecutionResult result = await _executor(transport)
          .execute(WriteAction.likeOn, likeItem);

      expect(result.kind, WriteOutcomeKind.succeeded);
      expect(transport.postRequests.single.$2, contains('aid=80433022'));
    });

    test('凭证 toString 只含长度不回显值', () {
      final BiliWriteCredentials cred = fakeCredentials();
      expect(cred.toString(), isNot(contains('fake-sessdata')));
      expect(cred.toString(), isNot(contains('fake-csrf')));
      expect(cred.toString(), contains('cookieLen='));
    });
  });

  group('写后回读轮询（#11 约 1 秒延迟口径，两分支）', () {
    test('第一次回读就确认 → succeeded，只轮询一次', () async {
      final FakeBiliWriteTransport transport = FakeBiliWriteTransport(
        postResponses: <String>[biliBody(0)],
        getScript: <String>[biliBody(0, data: 1)],
      );
      final WriteExecutionResult result = await _executor(transport)
          .execute(WriteAction.likeOn, buildBiliItem());

      expect(result.kind, WriteOutcomeKind.succeeded);
      expect(
        transport.getRequests.where((Uri u) => u.path == _likeReadPath).length,
        1,
      );
    });

    test('前几次未确认、最后一次确认 → succeeded（轮询生效）', () async {
      final FakeBiliWriteTransport transport = FakeBiliWriteTransport(
        postResponses: <String>[biliBody(0)],
        getScript: <String>[
          biliBody(0, data: 0),
          biliBody(0, data: 0),
          biliBody(0, data: 1),
        ],
      );
      final WriteExecutionResult result = await _executor(
        transport,
        likePolls: 3,
      ).execute(WriteAction.likeOn, buildBiliItem());

      expect(result.kind, WriteOutcomeKind.succeeded);
      expect(
        transport.getRequests.where((Uri u) => u.path == _likeReadPath).length,
        3,
      );
    });

    test('轮询窗口内始终未确认 → unknown(readback_timeout)，不伪装成功', () async {
      final FakeBiliWriteTransport transport = FakeBiliWriteTransport(
        postResponses: <String>[biliBody(0)],
        getScript: <String>[biliBody(0, data: 0), biliBody(0, data: 0)],
      );
      final WriteExecutionResult result = await _executor(
        transport,
        likePolls: 2,
      ).execute(WriteAction.likeOn, buildBiliItem());

      expect(result.kind, WriteOutcomeKind.unknown);
      expect(result.errorCode, 'readback_timeout');
      expect(
        transport.getRequests.where((Uri u) => u.path == _likeReadPath).length,
        2,
        reason: '轮询到窗口上限为止',
      );
    });

    test('收藏回读：medias 里出现 aid → 确认；超时未出现 → unknown', () async {
      // 确认分支
      final FakeBiliWriteTransport ok = FakeBiliWriteTransport(
        postResponses: <String>[biliBody(0)],
        getScript: <String>[
          biliBody(0, data: <String, Object?>{'medias': <Object?>[]}),
          biliBody(
            0,
            data: <String, Object?>{
              'medias': <Object?>[
                <String, Object?>{'id': 80433022},
              ],
            },
          ),
        ],
      );
      final WriteExecutionResult okResult = await _executor(
        ok,
        favPolls: 2,
      ).execute(WriteAction.favoriteOn, buildBiliItem());
      expect(okResult.kind, WriteOutcomeKind.succeeded);

      // 超时分支
      final FakeBiliWriteTransport timeout = FakeBiliWriteTransport(
        postResponses: <String>[biliBody(0)],
        getScript: <String>[
          biliBody(0, data: <String, Object?>{'medias': <Object?>[]}),
        ],
      );
      final WriteExecutionResult timeoutResult = await _executor(
        timeout,
        favPolls: 2,
      ).execute(WriteAction.favoriteOn, buildBiliItem());
      expect(timeoutResult.kind, WriteOutcomeKind.unknown);
      expect(timeoutResult.errorCode, 'readback_timeout');
    });

    test('回读网络异常 → unknown（等同于未确认）', () async {
      final FakeBiliWriteTransport transport = FakeBiliWriteTransport(
        postResponses: <String>[biliBody(0)],
        throwGet: true,
      );
      final WriteExecutionResult result = await _executor(transport)
          .execute(WriteAction.likeOn, buildBiliItem());

      expect(result.kind, WriteOutcomeKind.unknown);
      expect(result.errorCode, 'readback_timeout');
    });
  });
}
