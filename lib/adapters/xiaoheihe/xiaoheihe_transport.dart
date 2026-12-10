/// 小黑盒 HTTP 传输层：抽象出可注入的传输接口，生产实现走 dart:io，测试用假实现。
///
/// 与知乎/贴吧传输层同构；小黑盒接口是 UTF-8 JSON，直接解码（allowMalformed
/// 容错，避免 200 + 异常字节时抛异常——#32 的退回教训）。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// 统一的 HTTP 响应。
class XhhResponse {
  /// 创建响应。
  const XhhResponse({
    required this.statusCode,
    required this.body,
    this.contentType = '',
    this.location = '',
  });

  /// 状态码。
  final int statusCode;

  /// 响应体（UTF-8 宽容解码后的文本）。
  final String body;

  /// Content-Type。
  final String contentType;

  /// 重定向目标（302 时用于分类）。
  final String location;

  /// 把响应体解析为 JSON 对象；解析失败返回 null（由上层归 parse 分类）。
  Map<String, Object?>? decodeJson() {
    try {
      final Object? decoded = jsonDecode(body);
      if (decoded is Map<String, Object?>) {
        return decoded;
      }
      if (decoded is Map) {
        return decoded.map(
          (Object? k, Object? v) => MapEntry<String, Object?>('$k', v),
        );
      }
      return null;
    } on FormatException {
      return null;
    }
  }
}

/// 传输异常：只表示网络层失败，由适配器映射成 `AdapterErrorKind.network`。
class XhhTransportException implements Exception {
  /// 创建异常。
  const XhhTransportException(this.message);

  /// 可读原因（不含凭证）。
  final String message;

  @override
  String toString() => 'XhhTransportException($message)';
}

/// 可注入的传输接口。
abstract class XhhTransport {
  /// 发 GET 请求；[cookie] 为空表示匿名请求。
  Future<XhhResponse> get(
    Uri uri, {
    String? cookie,
    Duration timeout = const Duration(seconds: 20),
  });
}

/// 生产实现：dart:io 的 HttpClient。
///
/// 说明：只读 GET，不跟随重定向（302 需要上层判断），不打印任何请求头，避免
/// cookie 落日志。
class HttpXhhTransport implements XhhTransport {
  /// 创建传输实现。
  HttpXhhTransport({HttpClient? client}) : _client = client ?? HttpClient();

  final HttpClient _client;

  /// 固定 UA，与 POC 一致。
  static const String userAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

  @override
  Future<XhhResponse> get(
    Uri uri, {
    String? cookie,
    Duration timeout = const Duration(seconds: 20),
  }) async {
    try {
      final HttpClientRequest request = await _client
          .getUrl(uri)
          .timeout(timeout);
      request.followRedirects = false;
      request.headers.set('User-Agent', userAgent);
      request.headers.set('Accept', 'application/json, text/plain, */*');
      request.headers.set('Referer', 'https://www.xiaoheihe.cn/');
      if (cookie != null && cookie.isNotEmpty) {
        request.headers.set('Cookie', cookie);
      }
      final HttpClientResponse response = await request.close().timeout(
        timeout,
      );
      final List<int> bytes = await response
          .fold<List<int>>(
            <int>[],
            (List<int> acc, List<int> chunk) => acc..addAll(chunk),
          )
          .timeout(timeout);
      return XhhResponse(
        statusCode: response.statusCode,
        body: utf8.decode(bytes, allowMalformed: true),
        contentType: response.headers.contentType?.mimeType ?? '',
        location: response.headers.value('location') ?? '',
      );
    } on TimeoutException {
      throw const XhhTransportException('请求超时');
    } on SocketException catch (e) {
      throw XhhTransportException('网络错误：${e.message}');
    } on HttpException catch (e) {
      throw XhhTransportException('HTTP 错误：${e.message}');
    }
  }
}
