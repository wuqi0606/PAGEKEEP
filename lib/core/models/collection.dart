/// 本地集合实体与集合仓储的边界异常。
///
/// 集合是用户在本应用内手动组织的容器（类似歌单），只存本地、不回写平台；
/// 条目与集合是多对多关系，关联行带集合内顺序（见 [CollectionRepository]）。
///
/// 表结构来源：`arch/schema.sql` 的 `collections` 与 `collection_items`；
/// 本实现按 #70 卡面把关联表命名为 `item_collections`（与 `item_tags` 同风格），
/// 列与语义和 arch 方案一致。
library;

/// 本地集合。
class Collection {
  /// 创建集合实体。
  const Collection({
    required this.id,
    required this.name,
    this.description,
    this.coverItemId,
    this.sortOrder = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  /// 本地主键。
  final String id;

  /// 集合名（唯一，大小写不敏感）。
  final String name;

  /// 描述，可空。
  final String? description;

  /// 封面条目引用（条目 id；只做引用，不做外键约束：条目软删后封面仍可保留）。
  final String? coverItemId;

  /// 排序：越小越靠前。
  final int sortOrder;

  /// 创建时间（UTC）。
  final DateTime createdAt;

  /// 最近更新时间（UTC）。
  final DateTime updatedAt;

  /// 复制并替换部分字段。
  Collection copyWith({
    String? name,
    String? description,
    String? coverItemId,
    int? sortOrder,
    DateTime? updatedAt,
  }) {
    return Collection(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      coverItemId: coverItemId ?? this.coverItemId,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// 集合名冲突：同一名称（忽略大小写）已被另一个集合占用。
class CollectionNameConflictException implements Exception {
  /// 创建异常。
  const CollectionNameConflictException(this.name);

  /// 冲突的名称。
  final String name;

  @override
  String toString() => 'CollectionNameConflictException($name)';
}

/// 集合不存在。
class CollectionNotFoundException implements Exception {
  /// 创建异常。
  const CollectionNotFoundException(this.id);

  /// 查找用的集合 id。
  final String id;

  @override
  String toString() => 'CollectionNotFoundException($id)';
}
