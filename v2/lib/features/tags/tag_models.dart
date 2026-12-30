import 'package:material_ui/material_ui.dart';
import 'package:bookmarkhub_android/features/tags/tag_strings.dart';

/// 8 个预设色（#156 `tag.color_rule`）。

const int tagNameMaxLength = 24;

/// 名称校验：空白、长度、控制字符；重名由仓库判断。
String? validateTagName(String raw) {
  final String name = raw.trim();
  if (name.isEmpty) return tagNamingRule;
  if (name.runes.length > tagNameMaxLength) return tagNamingRule;
  if (RegExp(r'[\x00-\x1F\x7F]').hasMatch(name)) return tagNamingRule;
  return null;
}

// ── 模型与仓库 ─────────────────────────────────────────────────────

class Tag {
  const Tag({
    required this.id,
    required this.name,
    required this.color,
    this.itemCount = 0,
  });

  final String id;
  final String name;
  final Color color;
  final int itemCount;

  Tag copyWith({String? name, Color? color, int? itemCount}) => Tag(
        id: id,
        name: name ?? this.name,
        color: color ?? this.color,
        itemCount: itemCount ?? this.itemCount,
      );
}

class TagDuplicateException implements Exception {
  const TagDuplicateException(this.name);

  final String name;
}

class TagMergeResult {
  const TagMergeResult({
    required this.target,
    required this.movedItems,
  });

  final Tag target;
  final int movedItems;
}

abstract class TagRepository {
  Future<List<Tag>> loadTags();

  Future<Tag> createTag(String name, Color color);

  Future<Tag> renameTag(String tagId, String name);

  Future<TagMergeResult> mergeTag(String fromId, String toId);

  /// 只解除引用，不删条目。
  Future<void> deleteTag(String tagId);
}
