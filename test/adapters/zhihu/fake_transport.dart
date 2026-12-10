/// 测试用的假传输：按路径回放固定 JSON，不发真实网络。
library;

import 'package:bookmark_hub/adapters/zhihu/zhihu_transport.dart';

/// 按路径映射响应的假传输。
class FakeZhihuTransport implements ZhihuTransport {
  /// [responses] 的 key 是 `uri.path` 或 `uri.path?uri.query`。
  FakeZhihuTransport(this.responses, {this.throwPaths = const <String>{}});

  /// 路径 → 响应。
  final Map<String, ZhihuResponse> responses;

  /// 这些路径抛出网络异常，用于测 network 分类。
  final Set<String> throwPaths;

  /// 记录收到的请求。
  final List<Uri> requests = <Uri>[];

  /// 最近一次请求携带的 cookie（测试断言用）。
  String? lastCookie;

  @override
  Future<ZhihuResponse> get(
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
      throw const ZhihuTransportException('模拟网络失败');
    }
    final ZhihuResponse? response = responses[key] ?? responses[uri.path];
    if (response == null) {
      throw ZhihuTransportException('假传输没有配置路径：$key');
    }
    return response;
  }
}
