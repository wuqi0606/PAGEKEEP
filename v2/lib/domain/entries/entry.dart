/// 数据模型（B 站 API 的轻量映射，只映射用得到的字段）。
library;

import 'dart:convert';

import 'package:bookmarkhub_android/domain/search/search.dart';

/// 收藏夹/收藏夹分组。
class Folder {
  Folder({required this.id, required this.title, required this.mediaCount});

  final int id;
  final String title;
  final int mediaCount;
}

/// 收藏夹内的一个视频单元。
class UnitVideo {
  UnitVideo({
    required this.bvid,
    required this.title,
    required this.cover,
    required this.upName,
    required this.durationSeconds,
    this.summary = '',
    this.favTime,
  });

  final String bvid;
  final String title;
  final String cover;
  final String upName;
  final int durationSeconds;

  /// 简介（B 站 `intro`，不是完整正文）。
  final String summary;

  /// 收藏时间（B 站 `fav_time`，秒级时间戳）。
  final int? favTime;
}

/// 平台标识 → 展示用平台名（收藏箱、检索结果、手动添加共用一份）。
const Map<String, String> platformLabels = <String, String>{
  'bilibili': 'B站',
  'zhihu': '知乎',
  'xiaohongshu': '小红书',
  'xiaoheihe': '小黑盒',
  'tieba': '贴吧',
  'browser': '浏览器',
};

/// 行 → 展示条目（收藏箱、检索结果、手动添加共用一份映射）。
///
/// `note` 与 `tags` 也一并带出来：**内存侧检索**（[FavEntry.matches]）与库层
/// `searchItems` 的字段范围必须一致，#181 §2.1 的七类里就有备注与标签名。
FavEntry favEntryFromRow(Map<String, Object?> row) {
  final String platformKey = (row['platform'] as String?) ?? '';
  final Map<String, Object?> extra = decodeExtraMap(row['extra']);
  return FavEntry(
    id: (row['nativeId'] as String?) ?? (row['id'] as String),
    rowId: (row['id'] as String?) ?? '',
    title: (row['title'] as String?) ?? '',
    platform: platformLabels[platformKey] ?? '未知平台',
    platformKey: platformKey,
    url: (row['url'] as String?) ?? '',
    contentType: (extra['type'] as String?) ?? '',
    questionId: extra['questionId']?.toString(),
    summary: (row['summary'] as String?) ?? '',
    authorName: (row['authorName'] as String?) ?? '',
    sourceFolderId: (row['sourceFolderId'] as String?) ?? '',
    sourceFolderName: (row['sourceFolderName'] as String?) ?? '',
    note: (row['note'] as String?) ?? '',
    tags: _decodeTags(row['tags']),
    titleMissing: extra['titleMissing'] == true,
    collectedAt: row['collectedAt'] == null
        ? null
        : DateTime.tryParse(row['collectedAt'] as String),
    coverUrl: row['coverUrl'] as String?,
    available: (row['status'] as String?) != 'gone',
  );
}

/// 解析 `items.extra` 列（JSON 对象）。
///
/// 坏数据返回空 map，不让一条坏 JSON 拖垮写入或展示。
Map<String, Object?> decodeExtraMap(Object? raw) {
  if (raw is! String || raw.isEmpty) return <String, Object?>{};
  try {
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map) return <String, Object?>{};
    final Map<String, Object?> result = <String, Object?>{};
    for (final MapEntry<dynamic, dynamic> entry in decoded.entries) {
      result['${entry.key}'] = entry.value;
    }
    return result;
  } on FormatException {
    return <String, Object?>{};
  }
}

/// `tags` 列存的是标签名的 JSON 数组；坏数据当成没有标签，不让它拖垮展示。
List<String> _decodeTags(Object? raw) {
  if (raw is! String || raw.isEmpty) return const <String>[];
  try {
    final Object? decoded = jsonDecode(raw);
    if (decoded is! List) return const <String>[];
    return decoded.map((Object? tag) => '$tag').toList();
  } on FormatException {
    return const <String>[];
  }
}

/// 收藏箱里的一条统一条目（展示用，字段口径见
/// `docs/biz/五平台收藏字段到统一条目模型映射表.md`）。
class FavEntry {
  const FavEntry({
    required this.id,
    required this.title,
    required this.platform,
    this.platformKey = '',
    this.rowId = '',
    this.url = '',
    this.contentType = '',
    this.questionId,
    this.summary = '',
    this.authorName = '',
    this.sourceFolderId = '',
    this.sourceFolderName = '',
    this.note = '',
    this.tags = const <String>[],
    this.titleMissing = false,
    this.collectedAt,
    this.coverUrl,
    this.available = true,
  });

  final String id;
  final String title;

  /// `items` 表那一行的主键（`row['id']`）。**改标题要靠它定位到行**。
  ///
  /// 不用 `contentKey`：那一列只有 NOT NULL、**没有 UNIQUE**，同一内容可能有多行
  /// （favorite / like / comment 共用一个 contentKey），按它更新会一次改多行。
  /// 从 API 直接造出来的条目（没有库行）这里是空串，此时不提供改标题入口。
  final String rowId;

  /// 展示用平台名，如「B站」。
  final String platform;

  /// 平台内部标识（bilibili / zhihu / ...）；来自数据库 platform 列。
  final String platformKey;

  /// 平台原始链接（打开原站、正文抓取都会用到）。
  final String url;

  /// 知乎等内容类型：answer / article / pin；其它平台为空。
  final String contentType;
  final String? questionId;
  final String summary;
  final String authorName;

  /// 来源收藏夹在平台内的 ID；同步单元靠它把条目与单元对应起来。
  final String sourceFolderId;
  final String sourceFolderName;

  /// 用户自己写的备注（#181 §2.1：备注必须能搜到，否则用户写了等于白写）。
  final String note;

  /// 标签名（#181 §2.1：按标签名命中）。
  final List<String> tags;

  /// 这条的标题是不是我们补的（占位或猜的），由 `extra.titleMissing` 推出
  /// （#231 §5.2 的第一根线）。为真时界面在标题后带「标题待补」标记。
  final bool titleMissing;

  final DateTime? collectedAt;
  final String? coverUrl;

  /// 失效条目（如 B 站 `attr==1`）在列表里降透明度展示。
  final bool available;

  /// 搜索命中：判断某条条目是否命中关键词（#181 §2.1 的七类字段）。
  ///
  /// **这是内存侧的判定，字段范围必须与库层 `searchItems` 一致**，
  /// 否则「界面文件过滤」与「库里检索」两条路径会给出不同结果。
  /// 口径：
  /// - 七类字段：标题 / 正文·简介 / 作者 / 备注 / 标签名 / 来源夹 / 平台显示名；
  /// - **多词 AND、单词语内「任一字段命中」（#181 §3.4）**——不是整串子串匹配；
  /// - 大小写不敏感（与库层 `COLLATE NOCASE` 对齐）。
  bool matches(String keyword) {
    final List<String> words = splitSearchKeywords(keyword);
    if (words.isEmpty) return true;
    final List<String> fields = <String>[
      title,
      summary,
      authorName,
      note,
      tags.join(' '),
      sourceFolderName,
      platform,
    ].map((String value) => value.toLowerCase()).toList();
    return words.every(
      (String word) => fields.any(
        (String field) => field.contains(word.toLowerCase()),
      ),
    );
  }
}

/// 播放直链结果（视频/音频分离）。
class PlayUrl {
  PlayUrl(
      {required this.videoUrl,
      required this.audioUrl,
      required this.backupUrls});

  final String? videoUrl;
  final String? audioUrl;
  final List<String> backupUrls;
}
