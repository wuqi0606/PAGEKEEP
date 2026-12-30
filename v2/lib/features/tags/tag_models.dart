import 'package:bookmarkhub_android/features/tags/tag_strings.dart';

export 'package:bookmarkhub_android/domain/tags/tag.dart';

const int tagNameMaxLength = 24;

/// 名称校验：空白、长度、控制字符；重名由仓库判断。
String? validateTagName(String raw) {
  final String name = raw.trim();
  if (name.isEmpty) return tagNamingRule;
  if (name.runes.length > tagNameMaxLength) return tagNamingRule;
  if (RegExp(r'[\x00-\x1F\x7F]').hasMatch(name)) return tagNamingRule;
  return null;
}
