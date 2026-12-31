import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/domain/link_add/link_add_url_utils.dart';
import 'package:bookmarkhub_android/domain/link_add/link_add_models.dart';

/// 手动添加的编排：识别 → 去重 → 入库。
class LinkAddService {
  LinkAddService(this.repository);

  final LinkAddRepository repository;

  /// 从粘贴内容解析出草稿（不写库）。
  ///
  /// 返回 null 表示**提取不到链接**；`LinkAddDraft` 里 `platform` 一定是
  /// 认出的平台或 `browser`（不静默按错平台存）。
  LinkAddDraft? parse(String pasted, {String? platformOverride}) {
    final String? url = extractFirstUrl(pasted);
    if (url == null) return null;
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      return null;
    }
    final String normalized = normalizeUrl(url);
    final LinkPlatformMatch match = detectPlatform(normalized);
    final String platform = platformOverride ?? match.platform;
    // 换了平台就按**那个平台**的 id 规则重算（id 是主键的一部分）。
    final String nativeId = nativeIdForPlatform(normalized, platform);
    final String? title = titleCandidateFromShareText(pasted, url);
    return LinkAddDraft(
      rawUrl: url,
      url: normalized,
      platform: platform,
      nativeId: nativeId,
      title: title,
      titleIsGuess: title != null,
    );
  }

  /// 确认添加：先查重，再写库。
  Future<LinkAddOutcome> add(LinkAddDraft draft) async {
    final FavEntry? sameKey = await repository.findByContentKey(
      draft.contentKey,
    );
    if (sameKey != null) return LinkAddOutcome.duplicateEntry(sameKey);
    final FavEntry? sameUrl = await repository.findByUrl(draft.url);
    if (sameUrl != null) return LinkAddOutcome.duplicateEntry(sameUrl);
    try {
      final FavEntry entry = await repository.insertBookmark(draft);
      return LinkAddOutcome.added(entry);
    } catch (error) {
      return LinkAddOutcome.failed('$error');
    }
  }
}
