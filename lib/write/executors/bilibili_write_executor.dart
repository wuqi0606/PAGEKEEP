/// B站写执行器 v0.1——#40 [WriteExecutor] 抽象的第一个真执行器。
///
/// 动作范围（严格按 #11 实测，poc/evidence/11-bilibili.log）：
/// - [WriteAction.likeOn]（like=1）、[WriteAction.likeOff]（like=2）：
///   `POST /x/web-interface/archive/like`，#11 净零实测通过；
/// - [WriteAction.favoriteOn]（add_media_ids）、[WriteAction.favoriteOff]
///   （del_media_ids）：`POST /x/v3/fav/resource/deal`，#11 净零实测通过；
/// - **favoriteOn/off 需要收藏夹 ID（media_id）**：B站收藏条目的
///   `sourceFolderId`（#28 落库字段，收藏明细必然来自收藏夹），缺失时返回
///   `failed`（参数缺失是明确错误，不是未知）。
///
/// 写后回读轮询（#11 实测口径）：写接口返回成功后服务端有约 1 秒延迟，
/// 读一次就下结论会误判，必须轮询——点赞用 `archive/has/like`（最多 8 次、
/// 间隔 1 秒，带 t= 绕缓存），收藏用 `fav/resource/list` 是否含该 aid
/// （最多 6 次、间隔 0.8 秒）。最终回读确认则 `succeeded`；
/// 写请求本身超时/网络失败，或回读超时未确认，保持 `unknown`
/// （unknown 不自动重试，交给路由层人工「重新检查」）。
///
/// 凭证：Cookie（SESSDATA + bili_jct 作 csrf）只在内存注入，不落盘、
/// toString 不回显；路由层不经手（#40 约定）。
///
/// 传输：本卡自带 [BiliWriteTransport] 抽象（GET+POST 表单），生产实现
/// [HttpBiliWriteTransport] 走 dart:io；单测注入假实现，**不发真实网络**。
/// 开发中曾复用 #28 的 GET-only 传输并直接用 dart:io 发 POST——单测会打
/// 真实接口，已废弃该写法（见 git 无关，教训记录在本文件历史注释已移除）。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../core/models/item.dart';
import '../../core/models/write_job.dart';
import '../write_executor.dart';

/// B站写传输抽象：GET（回读）+ POST 表单（写请求）。
abstract class BiliWriteTransport {
  /// 发 GET 请求（回读用）。
  Future<BiliWriteResponse> get(
    Uri uri, {
    required Map<String, String> headers,
  });

  /// 发 POST 表单请求（写用；[body] 为 urlencoded 文本）。
  Future<BiliWriteResponse> postForm(
    Uri uri, {
    required Map<String, String> headers,
    required String body,
  });
}

/// 单次响应。
class BiliWriteResponse {
  /// 创建响应。
  const BiliWriteResponse({required this.statusCode, required this.body});

  /// HTTP 状态码。
  final int statusCode;

  /// 响应体文本。
  final String body;

  /// 解析为 JSON 对象（失败返回 null）。
  Map<String, Object?>? decodeJson() {
    try {
      final Object? decoded = jsonDecode(body);
      if (decoded is Map<String, Object?>) {
        return decoded;
      }
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry<String, Object?>('$k', v));
      }
      return null;
    } on FormatException {
      return null;
    }
  }
}

/// 写传输失败（网络层），由执行器映射为 unknown。
class BiliWriteTransportException implements Exception {
  /// 创建异常。
  const BiliWriteTransportException(this.message);

  /// 可读原因（不含凭证）。
  final String message;

  @override
  String toString() => 'BiliWriteTransportException($message)';
}

/// 生产实现：dart:io；不跟随重定向，不打印请求头（避免 cookie 落日志）。
class HttpBiliWriteTransport implements BiliWriteTransport {
  /// 创建传输（[timeout] 单次请求超时）。
  HttpBiliWriteTransport({this.timeout = const Duration(seconds: 15)});

  /// 单次请求超时。
  final Duration timeout;

  @override
  Future<BiliWriteResponse> get(
    Uri uri, {
    required Map<String, String> headers,
  }) async {
    final HttpClient client = HttpClient()..connectionTimeout = timeout;
    try {
      final HttpClientRequest request = await client
          .getUrl(uri)
          .timeout(timeout);
      request.followRedirects = false;
      headers.forEach(request.headers.set);
      final HttpClientResponse response = await request.close().timeout(
        timeout,
      );
      final String body = await utf8.decoder
          .bind(response)
          .join()
          .timeout(timeout);
      return BiliWriteResponse(statusCode: response.statusCode, body: body);
    } on TimeoutException {
      throw const BiliWriteTransportException('请求超时');
    } on SocketException catch (e) {
      throw BiliWriteTransportException('连接失败：${e.message}');
    } on HttpException catch (e) {
      throw BiliWriteTransportException('HTTP 异常：${e.message}');
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<BiliWriteResponse> postForm(
    Uri uri, {
    required Map<String, String> headers,
    required String body,
  }) async {
    final HttpClient client = HttpClient()..connectionTimeout = timeout;
    try {
      final HttpClientRequest request = await client
          .postUrl(uri)
          .timeout(timeout);
      request.followRedirects = false;
      headers.forEach(request.headers.set);
      final List<int> bodyBytes = utf8.encode(body);
      request.headers.set('Content-Type', 'application/x-www-form-urlencoded');
      request.headers.contentLength = bodyBytes.length;
      await request.addStream(Stream<List<int>>.value(bodyBytes));
      final HttpClientResponse response = await request.close().timeout(
        timeout,
      );
      final String text = await utf8.decoder
          .bind(response)
          .join()
          .timeout(timeout);
      return BiliWriteResponse(statusCode: response.statusCode, body: text);
    } on TimeoutException {
      throw const BiliWriteTransportException('写请求超时');
    } on SocketException catch (e) {
      throw BiliWriteTransportException('写请求连接失败：${e.message}');
    } on HttpException catch (e) {
      throw BiliWriteTransportException('写请求 HTTP 异常：${e.message}');
    } finally {
      client.close(force: true);
    }
  }
}

/// B站写执行器。
class BilibiliWriteExecutor implements WriteExecutor {
  /// 创建执行器。
  ///
  /// [credentials] 每次执行时取最新凭证（Cookie 原文，含 SESSDATA 与 bili_jct）；
  /// 为空或不完整时返回 `failed`（未登录，错误码 not_logged_in）。
  /// [transport] 必须注入（生产 [HttpBiliWriteTransport]，测试假实现）；
  /// [clock] 与 [sleepFn] 便于测试固定时间与消除真实等待；
  /// [pollConfig] 轮询参数（测试可缩短）。
  BilibiliWriteExecutor({
    required Future<BiliWriteCredentials?> Function() credentials,
    required BiliWriteTransport transport,
    DateTime Function()? clock,
    Future<void> Function(Duration)? sleepFn,
    BiliPollConfig pollConfig = const BiliPollConfig(),
  }) : this._(
         credentials,
         transport,
         clock ?? DateTime.now,
         sleepFn ?? _defaultSleep,
         pollConfig,
       );

  BilibiliWriteExecutor._(
    this._credentials,
    this._transport,
    this._clock,
    this._sleep,
    this._poll,
  );

  final Future<BiliWriteCredentials?> Function() _credentials;
  final BiliWriteTransport _transport;
  final DateTime Function() _clock;
  final Future<void> Function(Duration) _sleep;
  final BiliPollConfig _poll;

  static const String _api = 'https://api.bilibili.com';

  @override
  Future<WriteExecutionResult> execute(WriteAction action, Item item) async {
    // 凭证：缺失或不完整 → 明确失败（未登录），不是未知。
    final BiliWriteCredentials? cred = await _credentials();
    if (cred == null || !cred.isUsable) {
      return const WriteExecutionResult.failed(
        errorCode: 'not_logged_in',
        message: '缺少 B站凭证（SESSDATA/bili_jct），请先登录',
      );
    }

    // 请求构造：不支持的 action 或参数缺失 → failed（明确错误，不是未知）。
    final _BiliWriteRequest? request = _buildRequest(action, item, cred);
    if (request == null) {
      if (_needsMediaId(action) && _mediaIdOf(item) == null) {
        return const WriteExecutionResult.failed(
          errorCode: 'missing_media_id',
          message: '收藏动作需要收藏夹 ID（sourceFolderId），条目缺失',
        );
      }
      if (_aidOf(item) == null) {
        return const WriteExecutionResult.failed(
          errorCode: 'missing_aid',
          message: '条目缺 aid（nativeId 非 BV 号且 extra 无 aid），无法构造写请求',
        );
      }
      return WriteExecutionResult.unsupported(
        message: '动作 ${action.wire} 未在 #11 实测范围内实现，不猜测接口',
      );
    }

    // 单次写请求。
    final Map<String, Object?>? json;
    try {
      final BiliWriteResponse response = await _transport.postForm(
        Uri.parse('$_api${request.path}'),
        headers: <String, String>{
          'Cookie': cred.cookie,
          'Referer': 'https://www.bilibili.com/',
        },
        body: request.formBody,
      );
      json = response.decodeJson();
      if (json == null) {
        return const WriteExecutionResult.unknown(
          errorCode: 'invalid_response',
          message: '写响应不是合法 JSON，结果未知',
        );
      }
    } on BiliWriteTransportException catch (e) {
      // 网络层失败：结果未知（请求可能已到达平台）。
      return WriteExecutionResult.unknown(
        errorCode: 'network',
        message: '写请求网络失败：${e.message}',
      );
    }

    // 平台业务码分类：0 成功；-101 未登录；-412/-509 风控；其他为明确失败。
    final int code = _intOf(json['code']) ?? -1;
    if (code == 0) {
      final bool confirmed = await _pollReadback(action, item, cred);
      return confirmed
          ? const WriteExecutionResult.succeeded()
          : WriteExecutionResult.unknown(
              errorCode: 'readback_timeout',
              message: '写请求已返回成功但回读未在轮询窗口内确认，保持「待确认」',
            );
    }
    if (code == -101) {
      return const WriteExecutionResult.failed(
        errorCode: 'not_logged_in',
        message: 'B站返回 -101 账号未登录',
      );
    }
    if (code == -412 || code == -509) {
      return WriteExecutionResult.failed(
        errorCode: '$code',
        message: '命中B站风控（$code），不要自动重试',
      );
    }
    return WriteExecutionResult.failed(
      errorCode: '$code',
      message: json['message']?.toString() ?? 'B站返回错误码 $code',
    );
  }

  bool _needsMediaId(WriteAction action) =>
      action == WriteAction.favoriteOn || action == WriteAction.favoriteOff;

  /// 构造写请求（路径 + 表单体）；不支持的 action 返回 null。
  _BiliWriteRequest? _buildRequest(
    WriteAction action,
    Item item,
    BiliWriteCredentials cred,
  ) {
    final String? aid = _aidOf(item);
    if (aid == null) {
      return null;
    }
    switch (action) {
      case WriteAction.likeOn:
      case WriteAction.likeOff:
        // like=1 点赞 / like=2 取消（#11 口径）。
        final int like = action == WriteAction.likeOn ? 1 : 2;
        return _BiliWriteRequest(
          path: '/x/web-interface/archive/like',
          formBody:
              'aid=$aid&like=$like&csrf=${Uri.encodeQueryComponent(cred.csrf)}',
        );
      case WriteAction.favoriteOn:
      case WriteAction.favoriteOff:
        final String? mediaId = _mediaIdOf(item);
        if (mediaId == null) {
          return null;
        }
        // 收藏：add_media_ids；取消收藏：del_media_ids（#11 口径）。
        final String addIds = action == WriteAction.favoriteOn ? mediaId : '';
        final String delIds = action == WriteAction.favoriteOff ? mediaId : '';
        return _BiliWriteRequest(
          path: '/x/v3/fav/resource/deal',
          formBody:
              'rid=$aid&type=2&add_media_ids=$addIds&del_media_ids=$delIds&csrf=${Uri.encodeQueryComponent(cred.csrf)}',
        );
    }
  }

  /// 从条目取 aid：nativeId 是纯数字直接用；BV 号经 extra.aid。
  String? _aidOf(Item item) {
    final String native = item.nativeId;
    if (RegExp(r'^\d+$').hasMatch(native)) {
      return native;
    }
    final Object? extraAid = item.extra?['aid'];
    if (extraAid != null && RegExp(r'^\d+$').hasMatch('$extraAid')) {
      return '$extraAid';
    }
    return null;
  }

  /// 收藏夹 ID：优先 item.extra.mediaId，其次 sourceFolderId（#28 落库字段）。
  String? _mediaIdOf(Item item) {
    final Object? mediaId = item.extra?['mediaId'];
    if (mediaId != null && '$mediaId'.isNotEmpty) {
      return '$mediaId';
    }
    final String? folderId = item.sourceFolderId;
    if (folderId != null && folderId.isNotEmpty) {
      return folderId;
    }
    return null;
  }

  /// 写后回读轮询；确认返回 true，超时/异常返回 false（→ unknown）。
  Future<bool> _pollReadback(
    WriteAction action,
    Item item,
    BiliWriteCredentials cred,
  ) async {
    try {
      if (action == WriteAction.likeOn || action == WriteAction.likeOff) {
        final String? aid = _aidOf(item);
        if (aid == null) {
          return false;
        }
        final int expected = action == WriteAction.likeOn ? 1 : 0;
        for (int i = 0; i < _poll.likeMaxPolls; i++) {
          if (i > 0) {
            await _sleep(_poll.likeInterval);
          }
          final BiliWriteResponse r = await _transport.get(
            Uri.parse(
              '$_api/x/web-interface/archive/has/like?aid=$aid&t=${_clock().millisecondsSinceEpoch}',
            ),
            headers: <String, String>{'Cookie': cred.cookie},
          );
          final int? value = _intOf(_asMap(r.decodeJson())?['data']);
          if (value == expected) {
            return true;
          }
        }
        return false;
      }
      // 收藏：查收藏夹明细里是否含该 aid。
      final String? aid = _aidOf(item);
      final String? mediaId = _mediaIdOf(item);
      if (aid == null || mediaId == null) {
        return false;
      }
      final bool expectedIn = action == WriteAction.favoriteOn;
      for (int i = 0; i < _poll.favMaxPolls; i++) {
        if (i > 0) {
          await _sleep(_poll.favInterval);
        }
        final BiliWriteResponse r = await _transport.get(
          Uri.parse(
            '$_api/x/v3/fav/resource/list?media_id=$mediaId&pn=1&ps=20&platform=web',
          ),
          headers: <String, String>{'Cookie': cred.cookie},
        );
        final Map<String, Object?>? data = _asMap(
          _asMap(r.decodeJson())?['data'],
        );
        final List<Object?> medias =
            (data?['medias'] as List<Object?>?) ?? <Object?>[];
        final bool contains = medias.any(
          (Object? m) => _asMap(m) != null && '${_asMap(m)!['id']}' == aid,
        );
        if (contains == expectedIn) {
          return true;
        }
      }
      return false;
    } on Object {
      return false; // 回读网络异常等同于未确认 → unknown。
    }
  }

  static int? _intOf(Object? value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    return int.tryParse('$value');
  }

  static Map<String, Object?>? _asMap(Object? value) {
    if (value is Map<String, Object?>) {
      return value;
    }
    if (value is Map) {
      return value.map((k, v) => MapEntry<String, Object?>('$k', v));
    }
    return null;
  }

  static Future<void> _defaultSleep(Duration d) => Future<void>.delayed(d);
}

/// 单次写请求（路径 + 表单体）。
class _BiliWriteRequest {
  const _BiliWriteRequest({required this.path, required this.formBody});

  /// 接口路径（不带域名）。
  final String path;

  /// urlencoded 表单体。
  final String formBody;
}

/// B站写凭证：只在内存，不落盘；toString 只含长度不回显值。
class BiliWriteCredentials {
  /// 创建凭证：从整段 Cookie 原文解析 csrf（bili_jct）。
  BiliWriteCredentials(this.cookie) : csrf = _extractCsrf(cookie);

  /// 整段 Cookie 原文（含 SESSDATA）。
  final String cookie;

  /// csrf 令牌（cookie 里的 bili_jct 值；没有为空串）。
  final String csrf;

  /// SESSDATA 与 bili_jct 齐备才算可用。
  bool get isUsable =>
      RegExp('(?:^|;\\s*)SESSDATA=[^;]+').hasMatch(cookie) && csrf.isNotEmpty;

  static String _extractCsrf(String cookie) {
    final RegExpMatch? m = RegExp('(?:^|;\\s*)bili_jct=([^;]+)')
        .firstMatch(cookie);
    return m?.group(1) ?? '';
  }

  @override
  String toString() =>
      'BiliWriteCredentials(cookieLen=${cookie.length}, csrfLen=${csrf.length})';
}

/// 回读轮询参数（默认按 #11 实测口径：约 1 秒延迟、轮询到确认为止）。
class BiliPollConfig {
  /// 创建配置。
  const BiliPollConfig({
    this.likeMaxPolls = 8,
    this.likeInterval = const Duration(seconds: 1),
    this.favMaxPolls = 6,
    this.favInterval = const Duration(milliseconds: 800),
  });

  /// 点赞回读最大轮询次数（#11 脚本同值）。
  final int likeMaxPolls;

  /// 点赞回读间隔。
  final Duration likeInterval;

  /// 收藏回读最大轮询次数。
  final int favMaxPolls;

  /// 收藏回读间隔。
  final Duration favInterval;
}
