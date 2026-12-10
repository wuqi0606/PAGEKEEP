/// 页面文案注入层：可见文字全部按 key 从 copy/ui-strings.json 取，页面不写死文案。
///
/// 依据 #35 P-01/P-02/P-05/P-06/P-07/P-20 的「文案引用」表与 #38 已验收的
/// 文案清单：页面文件里只出现 copy key，不出现中文界面文字；占位符
/// （{n}、{count}、{platform} 等）由 [OnboardCopy.format] 替换。
/// 缺 key 时 fail-fast 抛 [MissingCopyKey]，不在页面里静默降级成空串。
library;

import 'dart:convert';

/// 缺文案 key 的失败（页面接线时就能发现，不用等到渲染才看到空白）。
class MissingCopyKey extends Error {
  /// 记录缺失的 key。
  MissingCopyKey(this.key);

  /// 缺失的 key。
  final String key;

  @override
  String toString() => 'MissingCopyKey: $key';
}

/// 页面文案源。
///
/// 生产由外壳/路由卡用 [OnboardCopy.fromJson] 载入 copy/ui-strings.json 注入；
/// 测试载入同一份文件（app/test/pages/onboard/copy_fixture.dart），
/// 保证「页面用到的 key 一定在 copy/ 里」可机检。
class OnboardCopy {
  /// 用 key → 文本映射创建。
  OnboardCopy(Map<String, String> texts)
    : _texts = Map<String, String>.unmodifiable(texts);

  /// 解析 copy/ui-strings.json 的形状：`{"meta":..., "strings":[{"key","text"},...]}`。
  factory OnboardCopy.fromJson(String raw) {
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
    return OnboardCopy(texts);
  }

  final Map<String, String> _texts;

  /// 已载入的 key 集合（测试断言用）。
  Iterable<String> get keys => _texts.keys;

  /// 取文案；缺 key 抛 [MissingCopyKey]。
  String text(String key) {
    final String? value = _texts[key];
    if (value == null) {
      throw MissingCopyKey(key);
    }
    return value;
  }

  /// 是否有这条文案（用于同一语义的新旧 key 过渡：新 key 尚未进外壳快照时
  /// 回退旧 key，避免外壳少注入一条就整页抛 [MissingCopyKey]）。
  bool has(String key) => _texts.containsKey(key);

  /// 取文案并替换占位符（{n}、{count}、{platform} 等）。
  String format(String key, Map<String, String> vars) {
    String result = text(key);
    vars.forEach((String name, String value) {
      result = result.replaceAll('{$name}', value);
    });
    return result;
  }
}
