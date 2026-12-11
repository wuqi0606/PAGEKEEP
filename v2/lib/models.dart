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
  });

  final String bvid;
  final String title;
  final String cover;
  final String upName;
  final int durationSeconds;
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
