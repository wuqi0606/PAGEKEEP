import 'dart:convert';

import 'package:bookmarkhub_android/core/http_transport.dart';
import 'package:bookmarkhub_android/domain/auth/credential_store.dart';

/// 假取数：按 URL 子串匹配返回预设响应，并记录请求过的 URL。
///
/// 顺序敏感：先命中的规则生效（`/api/v4/me` 要排在 `/api/v4/members/` 前面，
/// 否则会被更宽的规则吃掉）。
class FakeTransport implements HttpTransport {
  FakeTransport(this.routes);

  /// (URL 子串, 响应) 规则表。
  final List<(String, FakeResponse)> routes;

  /// 请求过的 URL（用来断言「没登录的平台不发请求」）。
  final List<Uri> requests = <Uri>[];

  /// 每次请求带的头（用来断言 Cookie 从凭证存储来，不来自别处）。
  final List<Map<String, String>> headers = <Map<String, String>>[];

  @override
  Future<HttpTextResponse> get(
    Uri url, {
    Map<String, String> headers = const <String, String>{},
  }) async {
    requests.add(url);
    this.headers.add(headers);
    final String target = url.toString();
    // 最长匹配优先：否则 `/api/v4/me` 会把 `/api/v4/members/` 也吃掉。
    String? best;
    FakeResponse? response;
    for (final (String pattern, FakeResponse candidate) in routes) {
      if (!target.contains(pattern)) continue;
      if (best == null || pattern.length > best.length) {
        best = pattern;
        response = candidate;
      }
    }
    if (response != null) {
      return HttpTextResponse(
        statusCode: response.statusCode,
        body: response.body,
      );
    }
    return const HttpTextResponse(statusCode: 404, body: '{}');
  }
}

/// 假响应。
class FakeResponse {
  const FakeResponse(this.body, {this.statusCode = 200});

  /// JSON 文本。
  final String body;
  final int statusCode;

  /// 直接给一个 Map，省得手写转义。
  factory FakeResponse.json(Map<String, Object?> body) =>
      FakeResponse(jsonEncode(body));
}

/// 假凭证存储：记录读过哪些平台，返回预设 Cookie。
class FakeCredentialStore implements CredentialStore {
  FakeCredentialStore(this.cookies);

  /// 平台 → Cookie。
  final Map<String, String> cookies;

  /// 读过的平台（按顺序）。
  final List<String> readPlatforms = <String>[];

  @override
  Future<String?> loadCookie(String platform) async {
    readPlatforms.add(platform);
    return cookies[platform];
  }
}
