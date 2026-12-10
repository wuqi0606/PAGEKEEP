/// HTTP 传输层抽象。
///
/// 适配器只依赖这个接口，单测注入固定夹具，**不发起真实网络请求**；生产环境用
/// [HttpBilibiliTransport]（`dart:io`，不引第三方依赖）。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// 一次响应。
class TransportResponse {
  /// 创建响应。
  const TransportResponse({
    required this.statusCode,
    required this.body,
    this.headers = const <String, String>{},
  });

  /// HTTP 状态码。
  final int statusCode;

  /// 响应体文本。
  final String body;

  /// 响应头（小写键）。
  final Map<String, String> headers;

  /// 解析 JSON（失败返回 null）。
  Object? decodeJson() {
    try {
      return jsonDecode(body);
    } on FormatException {
      return null;
    }
  }
}

/// 传输层失败（连接、超时等），由适配器统一分类成网络错误。
class TransportException implements Exception {
  /// 创建异常。
  const TransportException(this.message, {this.cause});

  /// 说明。
  final String message;

  /// 原始异常。
  final Object? cause;

  @override
  String toString() => 'TransportException: $message';
}

/// 传输层接口。
abstract class BilibiliTransport {
  /// 发起 GET 请求。
  Future<TransportResponse> get(
    Uri uri, {
    Map<String, String> headers = const <String, String>{},
  });
}

/// 真实网络实现（生产用；单测不要用）。
class HttpBilibiliTransport implements BilibiliTransport {
  /// 创建传输层。
  HttpBilibiliTransport({this.timeout = const Duration(seconds: 15)});

  /// 单次请求超时。
  final Duration timeout;

  @override
  Future<TransportResponse> get(
    Uri uri, {
    Map<String, String> headers = const <String, String>{},
  }) async {
    final HttpClient client = HttpClient()..connectionTimeout = timeout;
    try {
      final HttpClientRequest request = await client
          .getUrl(uri)
          .timeout(timeout);
      headers.forEach(request.headers.set);
      final HttpClientResponse response = await request.close().timeout(
        timeout,
      );
      final String body = await utf8.decoder
          .bind(response)
          .join()
          .timeout(timeout);
      final Map<String, String> responseHeaders = <String, String>{};
      response.headers.forEach((String name, List<String> values) {
        responseHeaders[name.toLowerCase()] = values.join(',');
      });
      return TransportResponse(
        statusCode: response.statusCode,
        body: body,
        headers: responseHeaders,
      );
    } on TimeoutException {
      throw const TransportException('请求超时');
    } on SocketException catch (e) {
      throw TransportException('连接失败', cause: e);
    } on HttpException catch (e) {
      throw TransportException('HTTP 异常', cause: e);
    } finally {
      client.close(force: true);
    }
  }
}
