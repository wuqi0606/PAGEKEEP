/// B站接口地址与限流参数，全部取自 `arch/adapter-contract.json` 的 bilibili 段。
library;

/// 接口根地址。
const String bilibiliApiBase = 'https://api.bilibili.com';

/// 网页根地址。
const String bilibiliWebBase = 'https://www.bilibili.com';

/// 登录态判定接口。
Uri bilibiliNavUri() => Uri.parse('$bilibiliApiBase/x/web-interface/nav');

/// 某人创建的收藏夹列表。
Uri bilibiliFavoriteFoldersUri(int upMid) => Uri.parse(
  '$bilibiliApiBase/x/v3/fav/folder/created/list-all?up_mid=$upMid&jsonp=jsonp',
);

/// 收藏夹内条目（分页）。
Uri bilibiliFavoriteItemsUri({
  required String mediaId,
  required int page,
  required int pageSize,
}) => Uri.parse(
  '$bilibiliApiBase/x/v3/fav/resource/list?media_id=$mediaId&pn=$page&ps=$pageSize&platform=web',
);

/// 某人点赞过的视频（分页）。
Uri bilibiliLikeListUri({
  required int mid,
  required int page,
  required int pageSize,
}) => Uri.parse(
  '$bilibiliApiBase/x/space/like/video?vmid=$mid&pn=$page&ps=$pageSize',
);

/// 视频页地址：优先 bvid，缺失时用 aid。
String buildBilibiliVideoUrl({String? bvid, int? aid}) {
  if (bvid != null && bvid.isNotEmpty) {
    return '$bilibiliWebBase/video/$bvid';
  }
  if (aid != null && aid > 0) {
    return '$bilibiliWebBase/video/av$aid';
  }
  return '$bilibiliWebBase/';
}

/// 端内跳转地址：只有拿到 bvid 才能拼 scheme，否则返回网页地址。
String buildBilibiliAppUrl({String? bvid, int? aid}) {
  if (bvid != null && bvid.isNotEmpty) {
    return 'bilibili://video/$bvid';
  }
  return buildBilibiliVideoUrl(aid: aid);
}

/// 限流参数（arch 限流表：batchSize 200 / interval 2000ms / maxRetries 2）。
///
/// 这组值来自研究对照表 D4 建议值，登录态实测未做，所以 `verified = false`；
/// 实测后回填 arch 契约，这里跟着改。
const int bilibiliBatchSize = 200;
const int bilibiliIntervalMs = 2000;
const int bilibiliMaxRetries = 2;
const String bilibiliBackoffText = '指数退避，最多 2 次，之后按建议等待 30 分钟';
const String bilibiliRateLimitSource =
    'research/平台可行性与风险对照表-v0.1.md 第 8 节 D4 建议值（公开无阈值）';

/// 平台错误码。
const int bilibiliCodeOk = 0;
const int bilibiliCodeNotLoggedIn = -101;
const int bilibiliCodePrivacyHidden = 53013;
const int bilibiliCodeRiskControl412 = -412;
const int bilibiliCodeRiskControl509 = -509;
