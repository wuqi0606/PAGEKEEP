/// 贴吧 HTTP 传输层：抽象出可注入的传输接口，生产实现走 dart:io，测试用假实现。
///
/// 与知乎适配器的传输层同构，区别是贴吧网页是 GBK 编码：传输层返回**原始字节**，
/// 由适配器按内容选择解码器（newmoindex 是 UTF-8 JSON；/f/like/mylike 是 GBK HTML），
/// 不在传输层偷偷按 UTF-8 解码导致乱码。
library;

import 'dart:async';
import 'dart:io';

/// 统一的 HTTP 响应（body 为原始字节）。
class TiebaResponse {
  /// 创建响应。
  const TiebaResponse({
    required this.statusCode,
    required this.bodyBytes,
    this.contentType = '',
    this.location = '',
  });

  /// 状态码。
  final int statusCode;

  /// 响应体原始字节。
  final List<int> bodyBytes;

  /// Content-Type（用于识别 JSON 与 HTML）。
  final String contentType;

  /// 重定向目标（302 到 tb/error.html 等时用于分类）。
  final String location;

  /// 按 GBK 解码响应体。
  ///
  /// [decoder] 由调用方注入（生产用 TiebaGbkDecoder，测试可直接注入假实现），
  /// 传输层自身不做解码。
  String decodeBodyGbk(String Function(List<int>) decoder) =>
      decoder(bodyBytes);
}

/// 传输异常：只表示网络层失败，由适配器映射成 `AdapterErrorKind.network`。
class TiebaTransportException implements Exception {
  /// 创建异常。
  const TiebaTransportException(this.message);

  /// 可读原因（不含凭证）。
  final String message;

  @override
  String toString() => 'TiebaTransportException($message)';
}

/// 可注入的传输接口。
abstract class TiebaTransport {
  /// 发 GET 请求；[cookie] 为空表示匿名请求。
  Future<TiebaResponse> get(
    Uri uri, {
    String? cookie,
    Duration timeout = const Duration(seconds: 20),
  });
}

/// 生产实现：dart:io 的 HttpClient。
///
/// 说明：只读 GET，不跟随重定向（贴吧 302 表示登录墙/失效入口，需要上层判断），
/// 不打印任何请求头，避免 cookie 落日志。
class HttpTiebaTransport implements TiebaTransport {
  /// 创建传输实现。
  HttpTiebaTransport({HttpClient? client}) : _client = client ?? HttpClient();

  final HttpClient _client;

  /// 固定 UA，避免被当成脚本。
  static const String userAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

  @override
  Future<TiebaResponse> get(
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
      request.headers.set('Accept', 'application/json, text/html, */*');
      request.headers.set('Referer', 'https://tieba.baidu.com/');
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
      return TiebaResponse(
        statusCode: response.statusCode,
        bodyBytes: bytes,
        contentType: response.headers.contentType?.mimeType ?? '',
        location: response.headers.value('location') ?? '',
      );
    } on TimeoutException {
      throw const TiebaTransportException('请求超时');
    } on SocketException catch (e) {
      throw TiebaTransportException('网络错误：${e.message}');
    } on HttpException catch (e) {
      throw TiebaTransportException('HTTP 错误：${e.message}');
    }
  }
}
