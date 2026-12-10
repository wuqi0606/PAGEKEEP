/// B站写执行器测试夹具：可编程假传输（GET+POST，不发真实网络）。
library;

import 'dart:convert';

import 'package:bookmark_hub/core/models/item.dart';
import 'package:bookmark_hub/write/executors/bilibili_write_executor.dart';

/// 按路径回放的假写传输：GET/POST 分开记录与回放。
class FakeBiliWriteTransport implements BiliWriteTransport {
  /// 创建。
  ///
  /// [postResponses] 按次序回放 POST 响应体（写请求），耗尽后取最后一个；
  /// [getScript] 按次序回放 GET 响应体（回读轮询），耗尽后取最后一个；
  /// 两者为 null 时按 [postByPath]/[getByPath] 回放。
  /// [throwPost] / [throwGet] 为 true 时对应请求抛网络异常。
  FakeBiliWriteTransport({
    List<String>? postResponses,
    List<String>? getScript,
    Map<String, String>? postByPath,
    Map<String, String>? getByPath,
    this.throwPost = false,
    this.throwGet = false,
  }) : postResponses = postResponses ?? const <String>[],
       getScript = getScript ?? const <String>[],
       _postByPath = postByPath ?? <String, String>{},
       _getByPath = getByPath ?? <String, String>{};

  /// 按次序回放的 POST 响应体。
  final List<String> postResponses;

  /// 按次序回放的 GET 响应体。
  final List<String> getScript;
  final Map<String, String> _postByPath;
  final Map<String, String> _getByPath;
  int _postCall = 0;
  int _getCall = 0;

  /// 抛网络异常开关。
  final bool throwPost;
  final bool throwGet;

  /// 收到的 POST 请求（路径 + 表单体）。
  final List<(String, String)> postRequests = <(String, String)>[];

  /// 收到的 GET 请求（完整 URI）。
  final List<Uri> getRequests = <Uri>[];

  @override
  Future<BiliWriteResponse> get(
    Uri uri, {
    required Map<String, String> headers,
  }) async {
    getRequests.add(uri);
    if (throwGet) {
      throw const BiliWriteTransportException('模拟回读网络失败');
    }
    return BiliWriteResponse(statusCode: 200, body: _nextGet(uri.path));
  }

  @override
  Future<BiliWriteResponse> postForm(
    Uri uri, {
    required Map<String, String> headers,
    required String body,
  }) async {
    postRequests.add((uri.path, body));
    if (throwPost) {
      throw const BiliWriteTransportException('模拟写网络失败');
    }
    return BiliWriteResponse(statusCode: 200, body: _nextPost(uri.path));
  }

  String _nextPost(String path) {
    final List<String> script = postResponses;
    if (script.isNotEmpty) {
      final int idx = _postCall < script.length - 1
          ? _postCall
          : script.length - 1;
      _postCall++;
      return script[idx];
    }
    return _postByPath[path] ?? '{"code":-1,"message":"unscripted"}';
  }

  String _nextGet(String path) {
    final List<String> script = getScript;
    if (script.isNotEmpty) {
      final int idx = _getCall < script.length - 1
          ? _getCall
          : script.length - 1;
      _getCall++;
      return script[idx];
    }
    return _getByPath[path] ?? '{"code":-1,"message":"unscripted"}';
  }
}

/// 造一条 B站收藏条目（nativeId 为 BV 号、extra 带 aid、sourceFolderId 为收藏夹）。
Item buildBiliItem({
  String nativeId = 'BV1wtest',
  String? aid = '80433022',
  String folderId = '49185198',
  StateValue? favoriteState,
  StateValue? likeState,
}) {
  final DateTime now = DateTime.utc(2026, 12, 7, 9);
  return Item(
    id: 'bilibili:$nativeId:favorite',
    contentKey: 'bilibili:$nativeId',
    sourceType: SourceType.favorite,
    platform: Platform.bilibili,
    nativeId: nativeId,
    title: '测试视频',
    url: 'https://www.bilibili.com/video/$nativeId',
    jumpUrl: 'bilibili://video/$nativeId',
    collectedAt: now,
    timeConfidence: TimeConfidence.exact,
    sourceFolderId: folderId,
    sourceFolderName: '默认收藏夹',
    status: ItemStatus.available,
    favoriteState: favoriteState ?? StateValue.on,
    likeState: likeState ?? StateValue.unknown,
    importedAt: now,
    lastSeenAt: now,
    importBatchId: 'batch-x',
    extra: aid == null ? null : <String, Object?>{'aid': aid},
  );
}

/// 构造 B站接口响应体。
String biliBody(int code, {String message = 'OK', Object? data}) {
  final Map<String, Object?> map = <String, Object?>{
    'code': code,
    'message': message,
  };
  if (data != null) {
    map['data'] = data;
  }
  return jsonEncode(map);
}

/// 造可用凭证（合成值，非真实账号；csrf 从 cookie 里的 bili_jct 解析）。
BiliWriteCredentials fakeCredentials() => BiliWriteCredentials(
  'SESSDATA=fake-sessdata-value; bili_jct=fake-csrf-token-32-chars-xxxxxxx',
);
