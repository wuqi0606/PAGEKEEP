import 'package:bookmarkhub_android/domain/entries/entry.dart';

/// 搜索结果条数上限（#181 §6 第 189 行）。
///
/// **该值来自 #181 文档自定、尚未实测校准**——V1 搜索页的真实上限是 100
/// （`app/lib/pages/collect/search_page.dart:60` 的 `_resultLimit = 100`，#212 实测），
/// 500 是 V2 的规划值，**不要当成已验证的数**。
const int searchResultLimit = 500;

/// 兜底扫描行数上限（#181 §6 第 190 行）。
///
/// **该值来自 #181 文档自定、尚未实测校准**——两个工程当前都没有这个上限
/// （#212 实测），V2 按规划值实现。
const int searchScanLimit = 2000;

/// 搜索词长度上限（#181 §3.3：超出截断到 64 并提示，不发起搜索）。
const int searchKeywordMaxLength = 64;

/// 参与匹配的关键词个数上限（#181 §3.4：最多 5 个词，超出只取前 5 个）。
const int searchMaxKeywords = 5;

// ── 文案（按 #230 登记在 copy/ 里的 key 名引用）──────────────────────

/// `search.limit_note`：结果被 500 条截断时提示。
const String searchLimitNote = '结果较多，只显示前 500 条；加上筛选或更精确的关键词能更快找到';

/// `search.like_fallback_note`：兜底扫描触到 2,000 行上限时提示。
const String searchLikeFallbackNote = '结果可能不完整';

/// 一次检索的结果。
class SearchOutcome {
  const SearchOutcome({
    required this.entries,
    required this.totalCount,
    required this.returnedCount,
    required this.truncatedByResultLimit,
    required this.truncatedByScanLimit,
  });

  /// 命中的条目（最多 [searchResultLimit] 条）。
  final List<FavEntry> entries;

  /// 命中总数（在扫描范围内**数出来**的，不是实现返回的字段）。
  final int totalCount;

  /// 实际返回条数。
  final int returnedCount;

  /// 是否被结果条数上限截断（此时该显示 [searchLimitNote]）。
  final bool truncatedByResultLimit;

  /// 是否触到兜底扫描行数上限（此时该显示 [searchLikeFallbackNote]）。
  final bool truncatedByScanLimit;

  /// 结果被截断时该显示的提示；**没被截断就是空列表**（提示不是常驻的）。
  ///
  /// 两个提示是**两个独立的事实**，可能同时成立（#181 §6 的两行）：
  /// - [searchLimitNote]：结果条数被 500 的上限截断了；
  /// - [searchLikeFallbackNote]：兜底扫描触到了 2,000 行的上限，**命中集合本身可能不全**。
  /// 两个都成立时**两条都给**——后者更根本（连命中数都未必准）。
  List<String> get notices {
    final List<String> result = <String>[];
    if (truncatedByResultLimit) result.add(searchLimitNote);
    if (truncatedByScanLimit) result.add(searchLikeFallbackNote);
    return result;
  }

  /// 截断时最要紧的那一句提示（两条都成立时给「结果可能不完整」）。
  String? get notice {
    final List<String> all = notices;
    return all.isEmpty ? null : all.last;
  }
}

/// 把搜索词拆成关键词（#181 §3.3 与 §3.4）。
///
/// - 去首尾空白；纯空白等于未输入（返回空列表）；
/// - 半角空格与全角空格都算分隔符；
/// - 最多 [searchMaxKeywords] 个词，超出只取前 5 个。
List<String> splitSearchKeywords(String raw) {
  final String trimmed = raw.trim();
  if (trimmed.isEmpty) return const <String>[];
  final List<String> words = trimmed
      .split(RegExp(r'[ 　]+'))
      .where((String word) => word.isNotEmpty)
      .toList();
  if (words.length <= searchMaxKeywords) return words;
  return words.sublist(0, searchMaxKeywords);
}

/// 搜索词是否超过长度上限（#181 §3.3：超出截断到 64 并提示，不发起搜索）。
bool isSearchKeywordTooLong(String raw) =>
    raw.trim().length > searchKeywordMaxLength;
