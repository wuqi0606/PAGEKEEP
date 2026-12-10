/// 平台原始 JSON → 统一结构的纯函数映射。
///
/// 映射规则取自 `arch/adapter-contract.json` 的 `platforms[bilibili].normalize`：
/// - nativeId：优先 `bvid`，缺失时用 `id`/`aid`
/// - title / intro / cover / upper.name / fav_time（秒级）
/// - status：`attr == 1` 视为失效（gone），否则 available
/// 点赞列表没有收藏时间、作者字段常被平台抹掉，这里按缺失处理。
library;

import 'package:bookmark_hub/core/models/item.dart';

import 'bilibili_endpoints.dart';
import 'bilibili_types.dart';

/// 把 B站原始条目标准化成 [ItemDraft]。
///
/// 纯函数：不读网络、不读时钟、不写日志。缺 `bvid` 且缺 `aid` 时抛
/// [FormatException]（属于数据异常，不是业务异常）。
ItemDraft normalizeBilibiliItem(RawItem raw, SourceContext ctx) {
  final Map<String, Object?> json = raw.json;
  final String bvid = _asString(json['bvid']);
  final int? aid = _asInt(json['id']) ?? _asInt(json['aid']);
  if (bvid.isEmpty && aid == null) {
    throw const FormatException('B站条目缺少 bvid 与 aid');
  }

  final String nativeId = bvid.isNotEmpty ? bvid : 'av$aid';
  final String url = buildBilibiliVideoUrl(
    bvid: bvid.isEmpty ? null : bvid,
    aid: aid,
  );
  final String title = _asString(json['title']).isEmpty
      ? nativeId
      : _asString(json['title']);

  final Map<String, Object?>? upper = _asMap(json['upper']);
  final Map<String, Object?>? owner = _asMap(json['owner']);
  final String authorName = switch (raw.source) {
    RawItemSource.favorite => _asString(upper?['name']),
    RawItemSource.like => _asString(owner?['name']),
  };

  final DateTime? collectedAt = switch (raw.source) {
    RawItemSource.favorite => parseFavoriteSeconds(json['fav_time']),
    // 点赞列表没有时间字段，按缺失处理（timeConfidence=unknown）。
    RawItemSource.like => null,
  };

  final int? attr = _asInt(json['attr']);
  final ItemStatus status = attr == 1 ? ItemStatus.gone : ItemStatus.available;

  return ItemDraft(
    source: raw.source,
    nativeId: nativeId,
    title: title,
    summary: _asStringOrNull(json['intro']),
    url: url,
    jumpUrl: url,
    coverUrl: upgradeToHttps(_asStringOrNull(json['cover'])),
    authorName: authorName.isEmpty ? null : authorName,
    collectedAt: collectedAt,
    timeConfidence: collectedAt == null
        ? TimeConfidence.unknown
        : TimeConfidence.exact,
    status: status,
    sourceFolderId: raw.source == RawItemSource.favorite ? ctx.folderId : null,
    sourceFolderName: raw.source == RawItemSource.favorite
        ? ctx.folderName
        : null,
    extra: <String, Object?>{
      'bvid': bvid,
      'aid': aid,
      'attr': attr,
      'rawCover': json['cover'],
    },
  );
}

/// 收藏时间：B站 `fav_time` 是秒级 Unix 时间戳。
DateTime? parseFavoriteSeconds(Object? raw) {
  final int? seconds = _asInt(raw);
  if (seconds == null || seconds <= 0) {
    return null;
  }
  return DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);
}

/// 跳转链接：优先端内 scheme，pc/未安装时用网页地址。
String buildBilibiliJumpUrl(ItemDraft draft, {required bool preferAppScheme}) {
  if (!preferAppScheme) {
    return draft.url;
  }
  if (draft.nativeId.startsWith('BV')) {
    return buildBilibiliAppUrl(bvid: draft.nativeId);
  }
  return draft.url;
}

/// B站封面常用 `http://`，统一升级成 `https://`，避免 WebView 混合内容被拦。
String? upgradeToHttps(String? url) {
  if (url == null || url.isEmpty) {
    return null;
  }
  if (url.startsWith('http://')) {
    return 'https://${url.substring('http://'.length)}';
  }
  return url;
}

String _asString(Object? value) => value?.toString().trim() ?? '';

String? _asStringOrNull(Object? value) {
  final String text = _asString(value);
  return text.isEmpty ? null : text;
}

int? _asInt(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return int.tryParse(value?.toString() ?? '');
}

Map<String, Object?>? _asMap(Object? value) =>
    value is Map<String, Object?> ? value : null;
