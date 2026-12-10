/// 知乎 HTTP 传输层：抽象出可注入的传输接口，生产实现走 dart:io，测试用假实现。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// 统一的 HTTP 响应。
class ZhihuResponse {
  /// 创建响应。
  const ZhihuResponse({
    required this.statusCode,
    required this.body,
    this.contentType = '',
    this.location = '',
  });

  /// 状态码。
  final int statusCode;

  /// 响应体原文。
  final String body;

  /// Content-Type（用于识别 403 挑战页）。
  final String contentType;

  /// 重定向目标（302 到登录/风控页时用于分类）。
  final String location;
}

/// 传输异常：只表示网络层失败，由适配器映射成 `AdapterErrorKind.network`。
class ZhihuTransportException implements Exception {
  /// 创建异常。
  const ZhihuTransportException(this.message);

  /// 可读原因（不含凭证）。
  final String message;

  @override
  String toString() => 'ZhihuTransportException($message)';
}

/// 可注入的传输接口。
abstract class ZhihuTransport {
  /// 发 GET 请求；[cookie] 为空表示匿名请求。
  Future<ZhihuResponse> get(
    Uri uri, {
    String? cookie,
    Duration timeout = const Duration(seconds: 20),
  });
}

/// 生产实现：dart:io 的 HttpClient。
///
/// 说明：只读 GET，不跟随重定向（知乎 302 表示登录/风控，需要上层判断），
/// 不打印任何请求头，避免 cookie 落日志。
class HttpZhihuTransport implements ZhihuTransport {
  /// 创建传输实现。
  HttpZhihuTransport({HttpClient? client}) : _client = client ?? HttpClient();

  final HttpClient _client;

  /// 固定 UA，避免被当成脚本。
  static const String userAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

  @override
  Future<ZhihuResponse> get(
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
      request.headers.set('Referer', 'https://www.zhihu.com/');
      if (cookie != null && cookie.isNotEmpty) {
        request.headers.set('Cookie', cookie);
      }
      final HttpClientResponse response = await request.close().timeout(
        timeout,
      );
      final String body = await response
          .transform(const Utf8Decoder(allowMalformed: true))
          .join()
          .timeout(timeout);
      return ZhihuResponse(
        statusCode: response.statusCode,
        body: body,
        contentType: response.headers.contentType?.mimeType ?? '',
        location: response.headers.value('location') ?? '',
      );
    } on TimeoutException {
      throw const ZhihuTransportException('请求超时');
    } on SocketException catch (e) {
      throw ZhihuTransportException('网络错误：${e.message}');
    } on HttpException catch (e) {
      throw ZhihuTransportException('HTTP 错误：${e.message}');
    }
  }
}
