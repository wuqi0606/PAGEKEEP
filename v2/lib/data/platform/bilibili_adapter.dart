import 'dart:io';

import 'package:bookmarkhub_android/core/http_transport.dart';
import 'package:bookmarkhub_android/domain/platform/platform.dart';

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
  String? _uname;
  String? _face;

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
        final Object? data = body?['data'];
        if (data is Map<String, dynamic>) {
          _uname = nullIfEmpty(asText(data['uname']));
          _face = nullIfEmpty(asText(data['face']));
        }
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

  @override
  Future<PlatformProfile?> fetchProfile() async {
    if (_mid == null || _uname == null) {
      await checkLogin();
    }
    final int? mid = _mid;
    if (mid == null) return null;
    return PlatformProfile(
      platform: platform,
      displayName: _uname,
      avatarUrl: _face,
      profileUrl: 'https://space.bilibili.com/$mid',
    );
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
      folders.add(
        RemoteFolder(
          id: id,
          name: asText(raw['title']),
          count: (raw['media_count'] as int?) ?? 0,
        ),
      );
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
      authorUrl: mid == null
          ? null
          : 'https://space.bilibili.com/${asText(mid)}',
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
