/// 内容身份解析：标题、问题 ID、内容类型统一收口在这里。
///
/// 各平台列表 API 的标题位置不一致（知乎回答的标题在 `question.title`），
/// 适配器与详情抓取都走同一套优先级，避免两处解析规则漂移。
library;

/// 解析知乎条目的标题。
///
/// 优先级：`content.title` → `content.question.title` → `object.title`
/// → `object.question.title` → `summary`（摘要兜底）。
String resolveZhihuTitle({
  required Map<String, dynamic> content,
  Map<String, dynamic>? object,
  String? summary,
}) {
  final Map<String, dynamic>? contentQuestion =
      content['question'] is Map
          ? Map<String, dynamic>.from(content['question'] as Map)
          : null;
  final Object? rawObject = object;
  final Map<String, dynamic>? objectMap = rawObject is Map
      ? Map<String, dynamic>.from(rawObject)
      : null;
  final Map<String, dynamic>? objectQuestion =
      objectMap?['question'] is Map
          ? Map<String, dynamic>.from(objectMap!['question'] as Map)
          : null;
  return firstNonEmptyText(<Object?>[
        content['title'],
        contentQuestion?['title'],
        objectMap?['title'],
        objectQuestion?['title'],
        summary,
      ]) ??
      '';
}

String? firstNonEmptyText(List<Object?> values) {
  for (final Object? value in values) {
    final String text = value == null ? '' : '$value'.trim();
    if (text.isNotEmpty) return text;
  }
  return null;
}