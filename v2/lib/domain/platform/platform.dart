/// 登录态判定四档（业务口径 #138 §6）。
enum LoginStatus { valid, notLoggedIn, riskControl, networkError }

/// 平台标识（schema 的 platform 枚举值）。
const String platformBilibili = 'bilibili';
const String platformZhihu = 'zhihu';
const String platformXiaoheihe = 'xiaoheihe';
const String platformXiaohongshu = 'xiaohongshu';

/// 标题占位文案。
///
/// #179 §6.1 规定「title 为空但 url 非空」时用占位 `item.placeholder_title`「（无标题）」；
/// #142 §3.4 对知乎写的是「未命名内容」。本卡按主理人委托的 #179 §6 执行，
/// 并在交单里标出这处文档漂移。两份文档都要求同时打 `extra.titleMissing`。
const String placeholderTitle = '（无标题）';

/// 端内跳转地址（#142 §5）。
///
/// 电脑端直接用网页地址；安卓端优先 APP scheme（未装 App 时由界面回退到 `url`）。
/// 五条 scheme 都还没有真机验证（#142 §5.2 红线），所以只在安卓端启用。
String buildJumpUrl({
  required String platform,
  required String nativeId,
  required String url,
  required bool isAndroid,
}) {
  if (!isAndroid) return url;
  switch (platform) {
    case 'bilibili':
      return 'bilibili://video/$nativeId';
    case 'zhihu':
      return 'zhihu://answers/$nativeId';
    case 'xiaoheihe':
      return 'heybox://link/$nativeId';
    case 'xiaohongshu':
      return 'xhsdiscover://item/$nativeId';
  }
  return url;
}

/// 秒级时间戳 → ISO 8601 带时区（UTC，`Z` 后缀）。
String formatEpochSeconds(int seconds) => DateTime.fromMillisecondsSinceEpoch(
  seconds * 1000,
  isUtc: true,
).toIso8601String();

/// 平台给的收藏时间 → ISO 8601 带时区。
///
/// 两种形态都见过：知乎给 ISO 8601 原值（#136 §4.4.2 实测「ISO 8601 带时区」），
/// B 站给秒级时间戳。已是带时区的 ISO 就原样保留（#142「不做格式重排」）。
String? formatPlatformTime(Object? raw) {
  if (raw is num) return formatEpochSeconds(raw.toInt());
  if (raw is String) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    // 平台有时把秒级时间戳放在字符串里；必须先按数字解析，
    // 否则 DateTime.tryParse('1575513105') 会把它当成公元 157551 年。
    final int? epoch = int.tryParse(trimmed);
    if (epoch != null) return formatEpochSeconds(epoch);
    final DateTime? parsed = DateTime.tryParse(trimmed);
    if (parsed == null) return null;
    if (_hasTimezone(trimmed)) return trimmed;
    // 没有时区信息的字符串按 UTC 处理，补上 `Z` 让格式统一。
    return parsed.toUtc().toIso8601String();
  }
  return null;
}

bool _hasTimezone(String value) {
  if (value.endsWith('Z') || value.endsWith('z')) return true;
  final int timeSep = value.indexOf('T');
  if (timeSep < 0) return false;
  final String tail = value.substring(timeSep);
  return tail.contains('+') || (tail.lastIndexOf('-') > 0);
}

/// 按 #142 映射后的统一条目（写库之前）。
class PlatformItem {
  const PlatformItem({
    required this.platform,
    required this.nativeId,
    required this.sourceType,
    required this.title,
    required this.url,
    required this.jumpUrl,
    this.summary,
    this.coverUrl,
    this.authorName,
    this.authorUrl,
    this.collectedAt,
    this.timeConfidence = 'unknown',
    this.sourceFolderId,
    this.sourceFolderName,
    this.status = 'available',
    this.favoriteState = 'on',
    this.likeState = 'unknown',
    this.extra = const <String, Object?>{},
  });

  final String platform;
  final String nativeId;
  final String sourceType;
  final String title;
  final String url;
  final String jumpUrl;
  final String? summary;
  final String? coverUrl;
  final String? authorName;
  final String? authorUrl;
  final String? collectedAt;
  final String timeConfidence;
  final String? sourceFolderId;
  final String? sourceFolderName;
  final String status;
  final String favoriteState;
  final String likeState;
  final Map<String, Object?> extra;

  /// #142 §2：`id` = 平台:平台内ID:来源类型。
  String get id => '$platform:$nativeId:$sourceType';

  /// #142 §2：`contentKey` = 平台:平台内ID。
  String get contentKey => '$platform:$nativeId';
}

/// 平台收藏夹（平台接口返回的那一份）。
///
/// 名字与 `sync_units.dart` 的 `PlatformFolder`（界面用的那份）刻意区分开，
/// 免得同一个仓里两个同名类各说各话。
class RemoteFolder {
  const RemoteFolder({
    required this.id,
    required this.name,
    this.count = 0,
    this.isPublic,
  });

  final String id;
  final String name;

  /// 收藏夹内条目数（平台侧计数）。
  final int count;

  /// 是否公开（知乎收藏夹有 `is_public`；其它平台没有这个概念）。
  final bool? isPublic;
}

/// 一页取数的结果：本页条目与「还有没有下一页」。
class FetchPage {
  const FetchPage({required this.items, this.hasMore = false});

  final List<PlatformItem> items;
  final bool hasMore;
}

/// 平台账号公开资料：账号面板展示头像、昵称与个人中心入口。
class PlatformProfile {
  const PlatformProfile({
    required this.platform,
    required this.profileUrl,
    this.displayName,
    this.avatarUrl,
  });

  final String platform;
  final String? displayName;
  final String? avatarUrl;
  final String profileUrl;
}

/// 平台适配器：登录态 → 收藏夹列表 → 夹内条目。
abstract class PlatformAdapter {
  /// 平台标识（schema 枚举值）。
  String get platform;

  /// 展示用平台名。
  String get label;

  /// 登录必需的 Cookie 字段（#138 §4 逐平台）。
  List<String> get requiredCookieKeys;

  /// 登录态校验。
  Future<LoginStatus> checkLogin();

  /// 读取账号资料；默认不支持，返回 null 由界面退回本地缓存。
  Future<PlatformProfile?> fetchProfile() async => null;

  /// 收藏夹列表。
  Future<List<RemoteFolder>> listFolders();

  /// 取一页夹内条目（`page` 从 1 开始）。
  ///
  /// 分页交给调用者，是为了按 #159 §4.1 的「连续 2 页无变更即停」控制扫描深度。
  Future<FetchPage> fetchPage(RemoteFolder folder, int page);

  /// 夹内条目（已按 #142 映射）；一路翻到没有下一页。
  Future<List<PlatformItem>> fetchItems(RemoteFolder folder) async {
    final List<PlatformItem> items = <PlatformItem>[];
    for (int page = 1; page <= maxPagesPerSync; page++) {
      final FetchPage result = await fetchPage(folder, page);
      items.addAll(result.items);
      if (!result.hasMore) break;
      if (items.length >= maxItemsPerSync) break;
    }
    return items;
  }

  /// 一次同步最多拉多少条（#159 §2.1 的 1,000 条上限）。
  int get maxItemsPerSync => 1000;

  /// 一次同步最多翻多少页（#159 §2.1 的 50 页上限）。
  int get maxPagesPerSync => 50;
}

/// 平台适配器工厂：给 Cookie，返回一个适配器。
typedef AdapterFactory = PlatformAdapter Function(String cookie);
