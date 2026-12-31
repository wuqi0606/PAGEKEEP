import 'dart:convert';

import 'package:http/http.dart' as http;

/// 一次取数的结果：只留状态码与正文，够判业务码与解析 JSON。
class HttpTextResponse {
  const HttpTextResponse({required this.statusCode, required this.body});

  final int statusCode;
  final String body;
}

/// 取数抽象。
///
/// 真实实现走 `package:http`；测试注入假实现，不打真实平台——
/// 同步管线要断言「连跑两次第二次全是跳过重复」，靠的是可控的取数而不是真人账号。
abstract class HttpTransport {
  Future<HttpTextResponse> get(
    Uri url, {
    Map<String, String> headers = const <String, String>{},
  });
}

/// 真实取数实现。
///
/// 默认超时 30 秒：#189 §2.2 实测 B 站接口在网络抖动时出现过 20 秒超时，
/// 超时给到 30 秒并由调用方决定是否重试。
class RealHttpTransport implements HttpTransport {
  const RealHttpTransport({this.timeout = const Duration(seconds: 30)});

  final Duration timeout;

  @override
  Future<HttpTextResponse> get(
    Uri url, {
    Map<String, String> headers = const <String, String>{},
  }) async {
    final http.Response response = await http
        .get(url, headers: headers)
        .timeout(timeout);
    return HttpTextResponse(
      statusCode: response.statusCode,
      body: response.body,
    );
  }
}

/// 解析 JSON 对象；不是对象时返回 null（不抛，交给调用方按业务码判断）。
Map<String, dynamic>? decodeObject(String body) {
  try {
    final Object? decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) return decoded;
  } catch (_) {
    return null;
  }
  return null;
}

/// 取出数组；不是数组时返回空列表。
List<Object?> decodeList(Object? value) {
  if (value is List<Object?>) return value;
  return const <Object?>[];
}

/// 把可能为 null 的字段转成字符串；null 与空串都算「没有值」。
String asText(Object? value) {
  if (value == null) return '';
  if (value is String) return value;
  return '$value';
}

/// 空串按 null 处理（平台字段缺失与「给了空串」在写库时等价）。
String? nullIfEmpty(String? value) {
  if (value == null) return null;
  final String trimmed = value.trim();
  return trimmed.isEmpty ? null : value;
}
