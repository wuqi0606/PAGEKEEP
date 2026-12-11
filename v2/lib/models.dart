/// 数据模型（B 站 API 的轻量映射，只映射用得到的字段）。
library;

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

/// 收藏箱里的一条统一条目（展示用，字段口径见
/// `docs/biz/五平台收藏字段到统一条目模型映射表.md`）。
class FavEntry {
  const FavEntry({
    required this.id,
    required this.title,
    required this.platform,
    this.summary = '',
    this.authorName = '',
    this.sourceFolderName = '',
    this.collectedAt,
    this.coverUrl,
    this.available = true,
  });

  final String id;
  final String title;

  /// 展示用平台名，如「B站」。
  final String platform;
  final String summary;
  final String authorName;
  final String sourceFolderName;
  final DateTime? collectedAt;
  final String? coverUrl;

  /// 失效条目（如 B 站 `attr==1`）在列表里降透明度展示。
  final bool available;

  /// 搜索命中：名称 / 正文 / 作者 / 来源夹四类任一包含关键词。
  bool matches(String keyword) {
    final String key = keyword.trim().toLowerCase();
    if (key.isEmpty) return true;
    return title.toLowerCase().contains(key) ||
        summary.toLowerCase().contains(key) ||
        authorName.toLowerCase().contains(key) ||
        sourceFolderName.toLowerCase().contains(key);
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
