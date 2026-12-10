/// 测试用的假传输：按路径回放固定字节响应，不发真实网络。
library;

import 'package:bookmark_hub/adapters/tieba/tieba_transport.dart';

/// 按路径映射响应的假传输。
class FakeTiebaTransport implements TiebaTransport {
  /// [responses] 的 key 是 `uri.path?uri.query`（query 为空时只有 path）。
  FakeTiebaTransport(this.responses, {this.throwPaths = const <String>{}});

  /// 路径 → 响应。
  final Map<String, TiebaResponse> responses;

  /// 这些路径抛出网络异常，用于测 network 分类。
  final Set<String> throwPaths;

  /// 记录收到的请求。
  final List<Uri> requests = <Uri>[];

  /// 最近一次请求携带的 cookie（测试断言用）。
  String? lastCookie;

  @override
  Future<TiebaResponse> get(
    Uri uri, {
    String? cookie,
    Duration timeout = const Duration(seconds: 20),
  }) async {
    requests.add(uri);
    lastCookie = cookie;
    final String key = uri.query.isEmpty
        ? uri.path
        : '${uri.path}?${uri.query}';
    if (throwPaths.contains(key) || throwPaths.contains(uri.path)) {
      throw const TiebaTransportException('模拟网络失败');
    }
    final TiebaResponse? response = responses[key] ?? responses[uri.path];
    if (response == null) {
      throw TiebaTransportException('假传输没有配置路径：$key');
    }
    return response;
  }
}

/// 构造响应（字节由调用方提供；GBK 编码见 tieba_adapter_test.dart 的 gbkEncode）。
TiebaResponse bytesResponse(
  List<int> bytes, {
  int status = 200,
  String contentType = 'text/html',
  String location = '',
}) => TiebaResponse(
  statusCode: status,
  bodyBytes: bytes,
  contentType: contentType,
  location: location,
);
