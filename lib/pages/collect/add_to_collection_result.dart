/// 「加入集合」结果（集合选择器 → P-08 页面）。
///
/// 页面要拿到结果才能出 toast 与失败横幅：成功 n 条、已在集合中 m 条、
/// 失败条目 id 列表（重试只重发这些 id，不重发整批）。
library;

/// 一次「加入集合」的结果。
///
/// [added] 是真正写入的条数（toast 里的 n），[skipped] 是已在集合中或
/// 已经软删本地而跳过的条数（toast 里的 m），[failedItemIds] 是写入失败的
/// 条目 id：页面据此出失败横幅，重试时**只重发这些 id**，不重发整批，
/// 否则已加入的条目会被再算一遍、计数会漂。
class AddToCollectionResult {
  /// 创建结果。
  const AddToCollectionResult({
    required this.collectionId,
    required this.collectionName,
    required this.added,
    required this.skipped,
    required this.failedItemIds,
  });

  /// 写入目标集合 id（重试用）。
  final String collectionId;

  /// 写入目标集合名（toast 用）。
  final String collectionName;

  /// 写入成功条数。
  final int added;

  /// 已在集合中 / 已软删而跳过的条数。
  final int skipped;

  /// 写入失败的条目 id（未写入、可重试）。
  final List<String> failedItemIds;

  /// 是否有没写进去的条目。
  bool get hasFailure => failedItemIds.isNotEmpty;
}
