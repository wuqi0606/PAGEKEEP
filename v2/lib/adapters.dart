import 'dart:io';

import 'package:html/parser.dart' as html_parser;

import 'content/identity.dart';
import 'http_transport.dart';
import 'xiaoheihe_signer.dart';

/// 登录态判定四档（业务口径 #138 §6）。
enum LoginStatus { valid, notLoggedIn, riskControl, networkError }

/// 平台标识（schema 的 platform 枚举值）。
const String platformBilibili = 'bilibili';
const String platformZhihu = 'zhihu';
const String platformXiaoheihe = 'xiaoheihe';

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
  }
  return url;
}

/// 秒级时间戳 → ISO 8601 带时区（UTC，`Z` 后缀）。
String formatEpochSeconds(int seconds) =>
    DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true)
        .toIso8601String();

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

// ── B 站 ────────────────────────────────────────────────────────────

/// B 站适配器：登录态（nav）→ 收藏夹列表 → 夹内分页。
///
/// 端点与字段口径来自 #189 实测与 #142 §3.3：
/// 收藏夹 `x/v3/fav/folder/created/list-all`，夹内 `x/v3/fav/resource/list`，
/// 条目字段 `bvid` / `title` / `cover` / `upper.name` / `upper.mid` / `intro` /
/// `fav_time` / `attr`。
class BilibiliAdapter extends PlatformAdapter {
  BilibiliAdapter({
    required this.transport,
    required this.cookie,
    bool? isAndroid,
  }) : isAndroid = isAndroid ?? Platform.isAndroid;

  final HttpTransport transport;
  final String cookie;
  final bool isAndroid;

  /// 登录用户的 mid（收藏夹列表端点要它）。
  int? _mid;

  static const String _referer = 'https://www.bilibili.com/';
  static const String _ua =
      'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) '
      'Chrome/128.0.0.0 Mobile Safari/537.36';

  @override
  String get platform => 'bilibili';

  @override
  String get label => 'B站';

  @override
  List<String> get requiredCookieKeys => const <String>['SESSDATA'];

  Map<String, String> get _headers => <String, String>{
        'Referer': _referer,
        'User-Agent': _ua,
        if (cookie.isNotEmpty) 'Cookie': cookie,
      };

  @override
  Future<LoginStatus> checkLogin() async {
    final HttpTextResponse? response = await _get(
      Uri.parse('https://api.bilibili.com/x/web-interface/nav'),
    );
    if (response == null) return LoginStatus.networkError;
    final Map<String, dynamic>? body = decodeObject(response.body);
    final Object? code = body?['code'];
    if (code is int) {
      if (code == 0) {
        _mid = _midFrom(body);
        return LoginStatus.valid;
      }
      if (code == -101) return LoginStatus.notLoggedIn;
      // -412 / -509 是风控码，不能当成登录过期（#138 §4.3.3）。
      if (code == -412 || code == -509) return LoginStatus.riskControl;
    }
    if (response.statusCode == 401) return LoginStatus.notLoggedIn;
    if (response.statusCode == 403) return LoginStatus.riskControl;
    return LoginStatus.networkError;
  }

  /// nav 响应里的登录用户 mid。
  static int? _midFrom(Map<String, dynamic>? body) {
    final Object? data = body?['data'];
    if (data is! Map<String, dynamic>) return null;
    final Object? mid = data['mid'];
    if (mid is int) return mid;
    return int.tryParse('$mid');
  }

  @override
  Future<List<RemoteFolder>> listFolders() async {
    // 收藏夹列表端点要 `up_mid={mid}`：传 0 会被平台拒（实测返回 code=-400）。
    final int? mid = _mid ?? await _fetchMid();
    if (mid == null) return const <RemoteFolder>[];
    final HttpTextResponse? response = await _get(
      Uri.parse(
        'https://api.bilibili.com/x/v3/fav/folder/created/list-all?up_mid=$mid',
      ),
    );
    if (response == null) return const <RemoteFolder>[];
    final Map<String, dynamic>? body = decodeObject(response.body);
    if (body?['code'] != 0) return const <RemoteFolder>[];
    final Map<String, dynamic>? data = body?['data'] as Map<String, dynamic>?;
    final List<Object?> list = decodeList(data?['list']);
    final List<RemoteFolder> folders = <RemoteFolder>[];
    for (final Object? raw in list) {
      if (raw is! Map<String, dynamic>) continue;
      final String id = asText(raw['id']);
      if (id.isEmpty) continue;
      folders.add(RemoteFolder(
        id: id,
        name: asText(raw['title']),
        count: (raw['media_count'] as int?) ?? 0,
      ));
    }
    return folders;
  }

  /// 没探过活就先调一次 nav，把 mid 拿回来。
  Future<int?> _fetchMid() async {
    final HttpTextResponse? response = await _get(
      Uri.parse('https://api.bilibili.com/x/web-interface/nav'),
    );
    if (response == null) return null;
    final int? mid = _midFrom(decodeObject(response.body));
    _mid = mid;
    return mid;
  }

  @override
  Future<FetchPage> fetchPage(RemoteFolder folder, int page) async {
    final HttpTextResponse? response = await _get(
      Uri.parse(
        'https://api.bilibili.com/x/v3/fav/resource/list'
        '?media_id=${folder.id}&pn=$page&ps=20',
      ),
    );
    if (response == null) return const FetchPage(items: <PlatformItem>[]);
    final Map<String, dynamic>? body = decodeObject(response.body);
    if (body?['code'] != 0) {
      return const FetchPage(items: <PlatformItem>[]);
    }
    final Map<String, dynamic>? data = body?['data'] as Map<String, dynamic>?;
    final List<Object?> medias = decodeList(data?['medias']);
    final List<PlatformItem> items = <PlatformItem>[];
    for (final Object? raw in medias) {
      if (raw is! Map<String, dynamic>) continue;
      items.add(_toItem(raw, folder));
    }
    return FetchPage(items: items, hasMore: data?['has_more'] == true);
  }

  PlatformItem _toItem(Map<String, dynamic> raw, RemoteFolder folder) {
    final String bvid = asText(raw['bvid']);
    final Map<String, dynamic> upper =
        (raw['upper'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    final Object? mid = upper['mid'];
    final Object? favTime = raw['fav_time'];
    final int attr = (raw['attr'] as int?) ?? 0;
    final String url = 'https://www.bilibili.com/video/$bvid';
    return PlatformItem(
      platform: platform,
      nativeId: bvid,
      sourceType: 'favorite',
      title: _stripHighlight(asText(raw['title'])),
      url: url,
      jumpUrl: buildJumpUrl(
        platform: platform,
        nativeId: bvid,
        url: url,
        isAndroid: isAndroid,
      ),
      summary: nullIfEmpty(asText(raw['intro'])),
      coverUrl: nullIfEmpty(asText(raw['cover'])),
      authorName: nullIfEmpty(asText(upper['name'])),
      authorUrl:
          mid == null ? null : 'https://space.bilibili.com/${asText(mid)}',
      collectedAt: formatPlatformTime(favTime),
      timeConfidence: favTime == null ? 'unknown' : 'exact',
      sourceFolderId: folder.id,
      sourceFolderName: folder.name,
      // #142 §3.3：attr==1 落 status=gone。
      status: attr == 1 ? 'gone' : 'available',
      favoriteState: 'on',
      likeState: 'unknown',
      extra: <String, Object?>{
        'attr': attr,
        'cnt_info': raw['cnt_info'],
        'duration': raw['duration'],
      },
    );
  }

  /// B 站搜索命中词会把标题包成 `<em class="keyword">`，落库前去掉标签。
  static String _stripHighlight(String title) =>
      title.replaceAll('<em class="keyword">', '').replaceAll('</em>', '');

  Future<HttpTextResponse?> _get(Uri url) async {
    try {
      return await transport.get(url, headers: _headers);
    } catch (_) {
      return null;
    }
  }
}

// ── 知乎 ────────────────────────────────────────────────────────────

/// 知乎适配器：登录态（/api/v4/me）→ 收藏夹列表（favlists）→ 夹内条目。
///
/// 端点与字段口径来自 #189 实测与 #142 §3.4：
/// - `favlists` 端点**只要 Cookie 就通，不需要 `x-zse-96`**（#189 §3.1 实测）；
/// - 夹内条目 `answer` 类的 `title` 来自 `question.title`，文章类取 `title`，
///   两者都缺失时退回摘要，避免把平台正常条目当「无标题」。
class ZhihuAdapter extends PlatformAdapter {
  ZhihuAdapter({
    required this.transport,
    required this.cookie,
    bool? isAndroid,
  }) : isAndroid = isAndroid ?? Platform.isAndroid;

  final HttpTransport transport;
  final String cookie;
  final bool isAndroid;

  String? _urlToken;

  @override
  String get platform => 'zhihu';

  @override
  String get label => '知乎';

  @override
  List<String> get requiredCookieKeys => const <String>['z_c0'];

  Map<String, String> get _headers => <String, String>{
        'User-Agent':
            'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) '
                'Chrome/128.0.0.0 Mobile Safari/537.36',
        if (cookie.isNotEmpty) 'Cookie': cookie,
      };

  @override
  Future<LoginStatus> checkLogin() async {
    final HttpTextResponse? response = await _get(
      Uri.parse('https://www.zhihu.com/api/v4/me'),
    );
    if (response == null) return LoginStatus.networkError;
    // 401 判未登录/过期；403 多半是被风控（#138 §4.4.3）。
    if (response.statusCode == 401) return LoginStatus.notLoggedIn;
    if (response.statusCode == 403) return LoginStatus.riskControl;
    if (response.statusCode != 200) return LoginStatus.networkError;
    final Map<String, dynamic>? body = decodeObject(response.body);
    _urlToken = nullIfEmpty(asText(body?['url_token']));
    return LoginStatus.valid;
  }

  @override
  Future<List<RemoteFolder>> listFolders() async {
    final String? token = await _ensureUrlToken();
    if (token == null) return const <RemoteFolder>[];
    final HttpTextResponse? response = await _get(
      Uri.parse(
        'https://www.zhihu.com/api/v4/members/$token/favlists?offset=0&limit=20',
      ),
    );
    if (response == null) return const <RemoteFolder>[];
    final Map<String, dynamic>? body = decodeObject(response.body);
    if (body == null) return const <RemoteFolder>[];
    final List<Object?> list = decodeList(body['data']);
    final List<RemoteFolder> folders = <RemoteFolder>[];
    for (final Object? raw in list) {
      if (raw is! Map<String, dynamic>) continue;
      final String id = asText(raw['id']);
      if (id.isEmpty) continue;
      folders.add(RemoteFolder(
        id: id,
        name: asText(raw['title']),
        count: (raw['item_count'] as int?) ?? 0,
        isPublic: raw['is_public'] as bool?,
      ));
    }
    return folders;
  }

  @override
  Future<FetchPage> fetchPage(RemoteFolder folder, int page) async {
    const int pageSize = 20;
    final int offset = (page - 1) * pageSize;
    final HttpTextResponse? response = await _get(
      Uri.parse(
        'https://www.zhihu.com/api/v4/collections/${folder.id}/items'
        '?offset=$offset&limit=$pageSize',
      ),
    );
    if (response == null) return const FetchPage(items: <PlatformItem>[]);
    final Map<String, dynamic>? body = decodeObject(response.body);
    if (body == null) return const FetchPage(items: <PlatformItem>[]);
    final List<Object?> list = decodeList(body['data']);
    final List<PlatformItem> items = <PlatformItem>[];
    for (final Object? raw in list) {
      if (raw is! Map<String, dynamic>) continue;
      items.add(_toItem(raw, folder));
    }
    final Map<String, dynamic>? paging =
        body['paging'] as Map<String, dynamic>?;
    return FetchPage(items: items, hasMore: paging?['is_end'] != true);
  }

  PlatformItem _toItem(Map<String, dynamic> raw, RemoteFolder folder) {
    // 真实响应里条目的字段都包在 `content` 对象里（实测：
    // data[].content.{type,id,url,created_time,author,excerpt,thumbnail,question}），
    // 顶层只有 `content` 与 `created` 两个键。
    final Map<String, dynamic> content =
        (raw['content'] as Map<String, dynamic>?) ?? raw;
    final Map<String, dynamic> object =
        (content['object'] as Map<String, dynamic>?) ??
            const <String, dynamic>{};
    final String nativeId = asText(content['id'] ?? object['id']);
    final String? questionId = _questionId(content, object);
    final String type = _firstNonEmpty(<Object?>[
      content['type'],
      object['type'],
    ]);
    // answer 需要 questionId 才能拼出可跳转链接；文章/想法优先取平台自带链接。
    String url = '';
    if (type == 'article') {
      url = _firstNonEmpty(<Object?>[content['url'], object['url']]);
      if (url.isEmpty) url = 'https://zhuanlan.zhihu.com/p/$nativeId';
    } else if (type == 'pin' || type == 'zvideo') {
      url = _firstNonEmpty(<Object?>[content['url'], object['url']]);
    } else if (questionId != null) {
      url = 'https://www.zhihu.com/question/$questionId/answer/$nativeId';
    }
    final Map<String, dynamic> author =
        (content['author'] as Map<String, dynamic>?) ??
            (object['author'] as Map<String, dynamic>?) ??
            const <String, dynamic>{};
    final String summary = nullIfEmpty(asText(content['excerpt'])) ??
        nullIfEmpty(asText(object['excerpt'])) ??
        '';
    final String resolvedTitle = resolveZhihuTitle(
      content: content,
      object: object,
      summary: summary,
    );
    return PlatformItem(
      platform: platform,
      nativeId: nativeId,
      sourceType: 'favorite',
      // answer 类没有顶层 title，标题取 question.title（如「如何看待……」）；
      // 文章类取 content.title；都没有时用摘要兜底，避免用户手动补标题。
      title: resolvedTitle.isEmpty ? summary : resolvedTitle,
      url: url,
      jumpUrl: buildJumpUrl(
        platform: platform,
        nativeId: nativeId,
        url: url,
        isAndroid: isAndroid,
      ),
      summary: nullIfEmpty(summary),
      coverUrl: nullIfEmpty(asText(content['thumbnail'])),
      authorName: nullIfEmpty(asText(author['name'])),
      authorUrl: nullIfEmpty(asText(author['url'])),
      collectedAt: formatPlatformTime(content['created_time']),
      timeConfidence: content['created_time'] == null ? 'unknown' : 'exact',
      sourceFolderId: folder.id,
      sourceFolderName: folder.name,
      status: 'available',
      favoriteState: 'on',
      likeState: 'unknown',
      extra: <String, Object?>{
        'type': type.isEmpty ? 'answer' : type,
        'questionId': questionId,
        // #142 §3.4：extra 存收藏夹对象字段（isPublic、itemCount 等）。
        'isPublic': folder.isPublic,
        'itemCount': folder.count,
      },
    );
  }

  static String _firstNonEmpty(List<Object?> values) {
    for (final Object? value in values) {
      final String text = asText(value).trim();
      if (text.isNotEmpty) return text;
    }
    return '';
  }

  String? _questionId(
      Map<String, dynamic> content, Map<String, dynamic> object) {
    final Map<String, dynamic>? question =
        (content['question'] as Map<String, dynamic>?) ??
            (object['question'] as Map<String, dynamic>?);
    final String fromObject = asText(question?['id']);
    if (fromObject.isNotEmpty) return fromObject;
    // 兜底：从条目自带链接里裁出 questionId。
    final String link = asText(content['url']);
    final RegExpMatch? match = RegExp(r'/question/(\d+)').firstMatch(link);
    if (match != null) return match.group(1);
    return null;
  }

  Future<String?> _ensureUrlToken() async {
    if (_urlToken != null) return _urlToken;
    final HttpTextResponse? response = await _get(
      Uri.parse('https://www.zhihu.com/api/v4/me'),
    );
    if (response == null || response.statusCode != 200) return null;
    final Map<String, dynamic>? body = decodeObject(response.body);
    final String token = asText(body?['url_token']);
    if (token.isEmpty) return null;
    _urlToken = token;
    return token;
  }

  Future<HttpTextResponse?> _get(Uri url) async {
    try {
      return await transport.get(url, headers: _headers);
    } catch (_) {
      return null;
    }
  }
}

// ── 小黑盒 ──────────────────────────────────────────────────────────

/// 小黑盒收藏没有分组，接口一次返回的列表对应唯一虚拟收藏夹。
const String xiaoheiheAllFolderId = 'all';
const String xiaoheiheAllFolderName = '全部收藏';

/// 小黑盒适配器：网页登录 Cookie + 每次请求现算 `hkey` → 收藏列表分页。
///
/// 端点口径对照 better-XiaoHeiHe：
/// - 收藏列表 `GET /bbs/web/profile/favours`，参数 `heybox_id`、`userid`、`limit`、`offset`；
/// - 签名参数 `hkey` / `_time` / `nonce` 随每次请求变化；
/// - 条目字段同参考扩展 `normalizeFavoriteItem`，`create_at` 按平台时间口径写入 collectedAt。
class XiaoheiheAdapter extends PlatformAdapter {
  XiaoheiheAdapter({
    required this.transport,
    required this.cookie,
    bool? isAndroid,
    DateTime Function()? clock,
    String Function()? nonceFactory,
  })  : isAndroid = isAndroid ?? Platform.isAndroid,
        _clock = clock ?? DateTime.now,
        _nonceFactory = nonceFactory ?? XiaoheiheSigner.randomNonce;

  final HttpTransport transport;
  final String cookie;
  final bool isAndroid;
  final DateTime Function() _clock;
  final String Function() _nonceFactory;

  static const String _host = 'api.xiaoheihe.cn';
  static const String _referer = 'https://www.xiaoheihe.cn/';
  static const String _ua =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/128.0.0.0 Safari/537.36';

  @override
  String get platform => platformXiaoheihe;

  @override
  String get label => '小黑盒';

  @override
  List<String> get requiredCookieKeys => const <String>['heybox_id'];

  /// 从 Cookie 头里取某个字段值；不存在返回空串。
  static String cookieValue(String cookieHeader, String name) {
    final String target = name.toLowerCase();
    for (final String part in cookieHeader.split(';')) {
      final String trimmed = part.trim();
      if (trimmed.isEmpty) continue;
      final int eq = trimmed.indexOf('=');
      if (eq <= 0) continue;
      if (trimmed.substring(0, eq).trim().toLowerCase() == target) {
        return trimmed.substring(eq + 1).trim();
      }
    }
    return '';
  }

  String get _heyboxId {
    for (final String key in const <String>[
      'heybox_id',
      'user_heybox_id',
      'userid',
    ]) {
      final String value = cookieValue(cookie, key);
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  Map<String, String> get _headers => <String, String>{
        'Accept': 'application/json',
        'Referer': _referer,
        'User-Agent': _ua,
        if (cookie.isNotEmpty) 'Cookie': cookie,
      };

  /// 组装带基础环境参数与现算签名的小黑盒接口 URL。
  Uri signedUri(String path, Map<String, String> extra) {
    final int timestamp = _clock().millisecondsSinceEpoch ~/ 1000;
    final String nonce = _nonceFactory();
    final String hkey = XiaoheiheSigner.hkey(
      path: path,
      timestamp: timestamp,
      nonce: nonce,
    );
    return Uri.https(_host, path, <String, String>{
      'os_type': 'web',
      'app': 'heybox',
      'client_type': 'web',
      'version': '999.0.4',
      'web_version': '2.5',
      'x_client_type': 'web',
      'x_app': 'heybox_website',
      'x_os_type': 'Windows',
      'device_info': 'Chrome',
      'heybox_id': _heyboxId,
      'hkey': hkey,
      '_time': '$timestamp',
      'nonce': nonce,
      ...extra,
    });
  }

  Future<HttpTextResponse?> _getSigned(
    String path,
    Map<String, String> extra,
  ) async {
    try {
      return await transport.get(signedUri(path, extra), headers: _headers);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<LoginStatus> checkLogin() async {
    final String heyboxId = _heyboxId;
    if (heyboxId.isEmpty) return LoginStatus.notLoggedIn;
    final HttpTextResponse? response = await _getSigned(
      '/bbs/web/profile/favours',
      <String, String>{
        'userid': heyboxId,
        'limit': '1',
        'offset': '0',
      },
    );
    if (response == null) return LoginStatus.networkError;
    if (response.statusCode == 401) return LoginStatus.notLoggedIn;
    if (response.statusCode == 403) return LoginStatus.riskControl;
    final Map<String, dynamic>? body = decodeObject(response.body);
    if (body == null) return LoginStatus.networkError;
    final String status = asText(body['status']).toLowerCase();
    final String message = asText(body['msg'] ?? body['message'] ?? body['error']);
    if (status == 'ok') return LoginStatus.valid;
    if (status == 'login') return LoginStatus.notLoggedIn;
    if (status == 'show_captcha' || status == 'captcha' ||
        message.contains('验证码') || message.contains('人机')) {
      return LoginStatus.riskControl;
    }
    if (message.contains('登录')) return LoginStatus.notLoggedIn;
    // 带 heybox_id 仍返回 failed/验证参数错误时优先按签名或接口技术失败处理，
    // 保留凭证，不误判成登录过期（五平台登录态口径 §4.1.4）。
    return LoginStatus.networkError;
  }

  @override
  Future<List<RemoteFolder>> listFolders() async {
    final String heyboxId = _heyboxId;
    if (heyboxId.isEmpty) return const <RemoteFolder>[];
    final HttpTextResponse? response = await _getSigned(
      '/bbs/web/profile/favours',
      <String, String>{
        'userid': heyboxId,
        'limit': '1',
        'offset': '0',
      },
    );
    if (response == null) return const <RemoteFolder>[];
    final Map<String, dynamic>? body = decodeObject(response.body);
    if (body == null || asText(body['status']).toLowerCase() != 'ok') {
      return const <RemoteFolder>[];
    }
    final int total = _readTotal(body['result']);
    return <RemoteFolder>[
      RemoteFolder(
        id: xiaoheiheAllFolderId,
        name: xiaoheiheAllFolderName,
        count: total,
      ),
    ];
  }

  @override
  Future<FetchPage> fetchPage(RemoteFolder folder, int page) async {
    // 线上接口单页返回条数会少于 limit（被过滤/不可见的条目），
    // 不能按「本页条数 < pageSize」判断结束；总页数在顶层 total_page。
    const int pageSize = 100;
    final String heyboxId = _heyboxId;
    if (heyboxId.isEmpty) return const FetchPage(items: <PlatformItem>[]);
    final int offset = (page - 1) * pageSize;
    final HttpTextResponse? response = await _getSigned(
      '/bbs/web/profile/favours',
      <String, String>{
        'userid': heyboxId,
        'limit': '$pageSize',
        'offset': '$offset',
      },
    );
    if (response == null) return const FetchPage(items: <PlatformItem>[]);
    final Map<String, dynamic>? body = decodeObject(response.body);
    if (body == null || asText(body['status']).toLowerCase() != 'ok') {
      return const FetchPage(items: <PlatformItem>[]);
    }
    final Object? rawResult = body['result'];
    final Map<String, dynamic> result =
        rawResult is Map<String, dynamic> ? rawResult : const <String, dynamic>{};
    final List<Object?> rawList = rawResult is List<Object?>
        ? rawResult
        : decodeList(
            result['links'] ?? result['list'] ?? result['items'] ?? result['moments'],
          );
    final List<PlatformItem> items = <PlatformItem>[];
    for (final Object? raw in rawList) {
      if (raw is! Map<String, dynamic>) continue;
      final PlatformItem? item = _toItem(raw, folder);
      if (item != null) items.add(item);
    }
    final int totalPage = _readTotalPage(body);
    final bool hasMore =
        totalPage > 0 ? page < totalPage : rawList.length >= pageSize;
    return FetchPage(items: items, hasMore: hasMore);
  }

  PlatformItem? _toItem(Map<String, dynamic> raw, RemoteFolder folder) {
    final Map<String, dynamic> link = raw['link'] is Map<String, dynamic>
        ? raw['link'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final String linkId = _firstText(<Object?>[
      raw['linkid'],
      raw['link_id'],
      raw['id'],
      link['linkid'],
      link['link_id'],
      link['id'],
    ]);
    if (linkId.isEmpty) return null;

    final String description = _plainText(_firstText(<Object?>[
      raw['description'],
      raw['desc'],
      link['description'],
      link['desc'],
      raw['text'],
      link['text'],
    ]));
    final String rawTitle = _firstText(<Object?>[raw['title'], link['title']]);
    final String title = _truncate(
      rawTitle.isNotEmpty ? rawTitle : description,
      80,
    );

    final Map<String, dynamic> author = _firstMap(<Object?>[
      raw['user'],
      raw['author'],
      link['user'],
      link['author'],
    ]);
    final String authorName = _firstText(<Object?>[
      raw['username'],
      raw['user_name'],
      raw['nickname'],
      raw['link_user'] is String ? raw['link_user'] : null,
      raw['author_name'],
      raw['link_user_name'],
      author['username'],
      author['user_name'],
      author['nickname'],
      author['name'],
    ]);
    final String authorId = _firstText(<Object?>[
      author['heybox_id'],
      author['userid'],
      author['user_id'],
      author['id'],
      raw['userid'],
      raw['user_id'],
      raw['author_id'],
      raw['link_user_id'],
    ]);

    final List<Object?> thumbs = decodeList(raw['thumbs'] ?? link['thumbs']);
    final List<Object?> imgs = decodeList(raw['imgs'] ?? link['imgs']);
    String cover = '';
    for (final Object? candidate in <Object?>[
      ...thumbs,
      ...imgs,
      raw['thumb'],
      raw['cover'],
      link['thumb'],
    ]) {
      final String url = _imageUrl(candidate);
      if (url.isNotEmpty) {
        cover = url;
        break;
      }
    }

    final Map<String, dynamic> topic = _firstMap(<Object?>[
      raw['topics'] is List && (raw['topics'] as List).isNotEmpty
          ? (raw['topics'] as List).first
          : null,
      raw['topic'],
      link['topic'],
    ]);
    final String topicName = _firstText(<Object?>[
      topic['name'],
      raw['topic_name'],
      link['topic_name'],
    ]);

    final String url = 'https://www.xiaoheihe.cn/app/bbs/link/$linkId';
    return PlatformItem(
      platform: platform,
      nativeId: linkId,
      sourceType: 'favorite',
      title: title,
      url: url,
      jumpUrl: buildJumpUrl(
        platform: platform,
        nativeId: linkId,
        url: url,
        isAndroid: isAndroid,
      ),
      summary: nullIfEmpty(description),
      coverUrl: nullIfEmpty(cover),
      authorName: nullIfEmpty(authorName),
      authorUrl: authorId.isEmpty
          ? null
          : 'https://www.xiaoheihe.cn/app/user/profile/$authorId',
      // 平台仅提供帖子时间 create_at，按平台时间口径写入 collectedAt，避免详情显示未提供。
      collectedAt: formatPlatformTime(
        raw['create_at'] ?? raw['created_at'] ?? raw['time'],
      ),
      timeConfidence: (raw['create_at'] ?? raw['created_at'] ?? raw['time']) == null
          ? 'unknown'
          : 'exact',
      sourceFolderId: folder.id,
      sourceFolderName: folder.name,
      status: 'available',
      favoriteState: 'on',
      likeState: 'unknown',
      extra: <String, Object?>{
        'type': 'link',
        'topic': nullIfEmpty(topicName),
        'publishTime': raw['create_at'] ?? raw['created_at'] ?? raw['time'],
        'awardCount': raw['link_award_num'] ?? raw['up'] ?? raw['support_num'],
        'commentCount': raw['comment_num'] ?? raw['reply_num'],
        'imageCount':
            thumbs.length > imgs.length ? thumbs.length : imgs.length,
      },
    );
  }

  static int _readTotalPage(Map<String, dynamic> body) {
    final Object? value = body['total_page'] ?? body['totalPage'];
    final int? parsed = value is int ? value : int.tryParse(asText(value));
    return parsed != null && parsed >= 0 ? parsed : 0;
  }

  static int _readTotal(Object? rawResult) {
    if (rawResult is! Map<String, dynamic>) return 0;
    for (final String key in const <String>[
      'total',
      'count',
      'link_num',
      'total_count',
    ]) {
      final Object? value = rawResult[key];
      if (value is int && value >= 0) return value;
      final int? parsed = int.tryParse(asText(value));
      if (parsed != null && parsed >= 0) return parsed;
    }
    return 0;
  }

  static String _firstText(List<Object?> values) {
    for (final Object? value in values) {
      if (value == null || value is Map || value is List) continue;
      final String text = asText(value).trim();
      if (text.isNotEmpty) return text;
    }
    return '';
  }

  static Map<String, dynamic> _firstMap(List<Object?> values) {
    for (final Object? value in values) {
      if (value is Map<String, dynamic>) return value;
    }
    return const <String, dynamic>{};
  }

  static String _imageUrl(Object? value) {
    if (value is String) return value.trim();
    if (value is Map<String, dynamic>) {
      return _firstText(<Object?>[
        value['url'],
        value['pic_url'],
        value['thumb'],
        value['src'],
      ]);
    }
    return '';
  }

  static String _plainText(String raw) {
    if (raw.isEmpty) return '';
    try {
      final String text = html_parser.parseFragment(raw).text ?? '';
      return text.replaceAll(RegExp(r'\s+'), ' ').trim();
    } catch (_) {
      return raw.replaceAll(RegExp(r'<[^>]+>'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    }
  }

  static String _truncate(String value, int maxLength) {
    if (value.length <= maxLength) return value;
    return '${value.substring(0, maxLength)}…';
  }
}

