class TrashItem {
  const TrashItem({
    required this.id,
    required this.title,
    required this.platform,
    required this.deletedAt,
    required this.expiresAt,
    this.tags = const <String>[],
    this.note = '',
    this.collectionName = '',
    this.collectionAvailable = true,
  });

  final String id;
  final String title;
  final String platform;

  /// 本机确认删除的那一刻，倒计时从这里起算。
  final DateTime deletedAt;
  final DateTime expiresAt;

  /// 删除只是打标记，标签与备注原样保留。
  final List<String> tags;
  final String note;
  final String collectionName;

  /// 原集合是否仍可用；不可用时恢复回收藏箱。
  final bool collectionAvailable;
}

abstract class TrashRepository {
  /// 当前时间（测试可注入固定时钟）。
  DateTime now();

  Future<List<TrashItem>> loadItems();

  /// 清理已到期项，返回清理条数。
  Future<int> cleanupExpired();

  /// 恢复并返回原条目（不删标签与备注），找不到返回 null。
  Future<TrashItem?> restore(String id);

  Future<void> purge(String id);

  Future<void> empty();
}
