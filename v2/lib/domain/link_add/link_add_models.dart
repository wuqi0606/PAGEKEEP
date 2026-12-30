import 'package:bookmarkhub_android/domain/entries/entry.dart';

// ── 草稿与结果 ───────────────────────────────────────────────────

/// 一次手动添加的草稿（确认前可改平台）。
class LinkAddDraft {
  LinkAddDraft({
    required this.rawUrl,
    required this.url,
    required this.platform,
    required this.nativeId,
    this.title,
    this.titleIsGuess = false,
  });

  /// 用户粘贴的原文。
  final String rawUrl;

  /// 规范化后的 URL（落库用这个）。
  final String url;

  /// 平台标识。
  String platform;

  /// 平台内 id。
  String nativeId;

  /// 标题候选（可能为空）。
  String? title;

  /// 标题是不是猜的（分享文本里截的）——猜的要打「标题待补」标记。
  bool titleIsGuess;

  /// 内容去重键。
  String get contentKey => '$platform:$nativeId';

  /// 条目主键（schema：平台:平台内ID:bookmark）。
  String get id => '$platform:$nativeId:bookmark';

  /// 是否认出了具体平台（不是 browser）。
  bool get recognized => platform != 'browser';
}

/// 添加结果。
class LinkAddOutcome {
  const LinkAddOutcome.added(this.entry)
      : duplicate = false,
        error = null,
        existing = null;

  const LinkAddOutcome.duplicateEntry(this.existing)
      : duplicate = true,
        error = null,
        entry = null;

  const LinkAddOutcome.failed(this.error)
      : duplicate = false,
        entry = null,
        existing = null;

  final FavEntry? entry;
  final FavEntry? existing;
  final bool duplicate;
  final String? error;
}

/// 手动添加链接的存储（真实库）。
abstract class LinkAddRepository {
  /// 按内容去重键查已有条目（#199 §5.2 的第一重判定）。
  Future<FavEntry?> findByContentKey(String contentKey);

  /// 按规范化 URL 查已有条目（第二重判定）。
  Future<FavEntry?> findByUrl(String url);

  /// 写入一条书签条目，并记一个 `kind=manual` 的批次（#199 §7）。
  Future<FavEntry> insertBookmark(LinkAddDraft draft);
}

/// `item.placeholder_title`：标题占位。
const String itemPlaceholderTitle = '（无标题）';
