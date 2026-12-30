/// 默认标签色值（ARGB）；迁移与旧备份缺颜色时使用。
const int defaultTagColorValue = 0xFF475569;

/// 标签领域模型（纯 Dart，颜色用 ARGB 整数，不依赖 Flutter 的 Color）。
class Tag {
  const Tag({
    required this.id,
    required this.name,
    required this.colorValue,
    this.itemCount = 0,
  });

  final String id;
  final String name;
  final int colorValue;
  final int itemCount;

  Tag copyWith({String? name, int? colorValue, int? itemCount}) => Tag(
        id: id,
        name: name ?? this.name,
        colorValue: colorValue ?? this.colorValue,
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

  Future<Tag> createTag(String name, int colorValue);

  Future<Tag> renameTag(String tagId, String name);

  Future<TagMergeResult> mergeTag(String fromId, String toId);

  /// 只解除引用，不删条目。
  Future<void> deleteTag(String tagId);
}
