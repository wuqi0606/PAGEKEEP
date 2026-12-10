/// 登录域页面文案注入层：可见文字全部按 key 从 copy/ui-strings.json 取。
///
/// 依据 #53《登录接入交互规格 v0.1》第 6 节「文案 key 映射」与 #38 文案清单：
/// 页面只出现 copy key 与 [LoginCopy.format] 的占位符替换，不写死界面文字；
/// 缺 key 时 fail-fast 抛 [MissingLoginCopyKey]，不静默降级成空串。
library;

import 'dart:convert';

/// 缺文案 key 的失败（接线阶段即可发现）。
class MissingLoginCopyKey extends Error {
  /// 记录缺失的 key。
  MissingLoginCopyKey(this.key);

  /// 缺失的 key。
  final String key;

  @override
  String toString() => 'MissingLoginCopyKey: $key';
}

/// 登录域页面文案源。
class LoginCopy {
  /// 用 key → 文本映射创建。
  LoginCopy(Map<String, String> texts)
    : _texts = Map<String, String>.unmodifiable(texts);

  /// 解析 copy/ui-strings.json 的形状：`{"meta":..., "strings":[{"key","text"},...]}`。
  factory LoginCopy.fromJson(String raw) {
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('copy file top level is not an object');
    }
    final Object? strings = decoded['strings'];
    if (strings is! List<Object?>) {
      throw const FormatException('copy file has no strings array');
    }
    final Map<String, String> texts = <String, String>{};
    for (final Object? entry in strings) {
      if (entry is! Map<String, Object?>) {
        continue;
      }
      final Object? key = entry['key'];
      final Object? text = entry['text'];
      if (key is String && text is String) {
        texts[key] = text;
      }
    }
    return LoginCopy(texts);
  }

  final Map<String, String> _texts;

  /// 已载入的 key 集合（测试断言用）。
  Iterable<String> get keys => _texts.keys;

  /// 取文案；缺 key 抛 [MissingLoginCopyKey]。
  String text(String key) {
    final String? value = _texts[key];
    if (value == null) {
      throw MissingLoginCopyKey(key);
    }
    return value;
  }

  /// 取文案并替换占位符（{n}、{platform}、{i}、{count}、{time} 等）。
  String format(String key, Map<String, String> vars) {
    String result = text(key);
    vars.forEach((String name, String value) {
      result = result.replaceAll('{$name}', value);
    });
    return result;
  }
}
