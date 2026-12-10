/// 测试用的假传输：按路径回放固定 JSON，不发真实网络。
library;

import 'dart:convert';

import 'package:bookmark_hub/adapters/xiaoheihe/xiaoheihe_transport.dart';

/// 按路径映射响应的假传输。
class FakeXhhTransport implements XhhTransport {
  /// [responses] 的 key 是 `uri.path`（不带 query）。
  FakeXhhTransport(this.responses, {this.throwPaths = const <String>{}});

  /// 路径 → 响应。
  final Map<String, XhhResponse> responses;

  /// 这些路径抛出网络异常，用于测 network 分类。
  final Set<String> throwPaths;

  /// 记录收到的请求。
  final List<Uri> requests = <Uri>[];

  /// 最近一次请求携带的 cookie（测试断言用）。
  String? lastCookie;

  @override
  Future<XhhResponse> get(
    Uri uri, {
    String? cookie,
    Duration timeout = const Duration(seconds: 20),
  }) async {
    requests.add(uri);
    lastCookie = cookie;
    if (throwPaths.contains(uri.path)) {
      throw const XhhTransportException('模拟网络失败');
    }
    final XhhResponse? response = responses[uri.path];
    if (response == null) {
      throw XhhTransportException('假传输没有配置路径：${uri.path}');
    }
    return response;
  }
}

/// 构造 JSON 响应。
XhhResponse jsonResponse(Map<String, Object?> body, {int status = 200}) =>
    XhhResponse(
      statusCode: status,
      body: jsonEncode(body),
      contentType: 'application/json',
    );

/// 构造文本响应。
XhhResponse textResponse(
  String body, {
  int status = 200,
  String location = '',
}) => XhhResponse(
  statusCode: status,
  body: body,
  contentType: 'text/html',
  location: location,
);
