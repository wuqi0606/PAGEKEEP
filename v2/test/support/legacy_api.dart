import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:bookmarkhub_android/domain/entries/entry.dart';

/// 登录态探活的结果分类（对应业务口径 #138 §6 的四档失败分类）。
enum ProbeKind { valid, notLoggedIn, riskControl, networkError }

/// 一次登录态探活的结果。
class ProbeResult {
  const ProbeResult(this.kind);

  final ProbeKind kind;
}

/// 把 JSON 里的任意值收窄成非空 Map，供后续按键取值，避免对 dynamic 取值。
Map<String, dynamic> _mapOf(Object? value) =>
    value is Map<String, dynamic> ? value : const <String, dynamic>{};

/// B 站只读 API 客户端：Cookie 登录态 + WBI 签名。
///
/// 只读（GET），没有任何写接口。UA 对齐桌面端。
class ApiClient {
  ApiClient();

  static const String _referer = 'https://www.bilibili.com/';
  static const String _ua =
      'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) '
      'Chrome/128.0.0.0 Mobile Safari/537.36';
  static const String _navUrl = 'https://api.bilibili.com/x/web-interface/nav';

  String _cookie = '';

  /// 登录用户的 mid：收藏夹列表端点要 `up_mid={mid}`，传 0 平台会回 code=-400。
  int? _mid;

  void setCookie(String cookie) => _cookie = cookie.trim();

  /// 登录态探活（成功即返回 true）。
  Future<bool> ping() async => (await probe()).kind == ProbeKind.valid;

  /// 登录态探活并分类：成功 / 未登录 / 被风控 / 网络失败。
  Future<ProbeResult> probe() async {
    final http.Response response;
    try {
      response = await _get(_navUrl);
    } catch (_) {
      return const ProbeResult(ProbeKind.networkError);
    }
    Map<String, dynamic>? body;
    try {
      final Object? decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) body = decoded;
    } catch (_) {
      body = null;
    }
    final Object? code = body?['code'];
    if (code is int) {
      if (code == 0) {
        _mid = _midFrom(body);
        return const ProbeResult(ProbeKind.valid);
      }
      if (code == -101) return const ProbeResult(ProbeKind.notLoggedIn);
      if (code == -412 || code == -509) {
        return const ProbeResult(ProbeKind.riskControl);
      }
    }
    if (response.statusCode == 401) {
      return const ProbeResult(ProbeKind.notLoggedIn);
    }
    if (response.statusCode == 403) {
      return const ProbeResult(ProbeKind.riskControl);
    }
    return const ProbeResult(ProbeKind.networkError);
  }

  /// 我的收藏夹（含分组）。
  Future<List<Folder>> folders() async {
    final int? mid = _mid ?? await _fetchMid();
    if (mid == null) return const <Folder>[];
    final http.Response r = await _get(
      'https://api.bilibili.com/x/v3/fav/folder/created/list-all?up_mid=$mid',
    );
    final Map<String, dynamic> j = jsonDecode(r.body) as Map<String, dynamic>;
    final List<Map<String, dynamic>> list =
        ((_mapOf(j['data'])['list'] as List<dynamic>?) ?? const <dynamic>[])
            .cast<Map<String, dynamic>>();
    return list
        .map(
          (Map<String, dynamic> e) => Folder(
            id: e['id'] as int,
            title: e['title'] as String,
            mediaCount: e['media_count'] as int,
          ),
        )
        .toList();
  }

  /// nav 响应里的登录用户 mid。
  static int? _midFrom(Map<String, dynamic>? body) {
    final Object? data = body?['data'];
    if (data is! Map<String, dynamic>) return null;
    final Object? mid = data['mid'];
    if (mid is int) return mid;
    return int.tryParse('$mid');
  }

  /// 没探过活就先调一次 nav，把 mid 拿回来。
  Future<int?> _fetchMid() async {
    try {
      final http.Response response = await _get(_navUrl);
      final Object? decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return null;
      final int? mid = _midFrom(decoded);
      _mid = mid;
      return mid;
    } catch (_) {
      return null;
    }
  }

  /// 收藏夹内容（分页）。
  Future<List<UnitVideo>> videos({required int folderId, int page = 1}) async {
    final http.Response r = await _get(
      'https://api.bilibili.com/x/v3/fav/resource/list?media_id=$folderId&pn=$page&ps=20',
    );
    final Map<String, dynamic> j = jsonDecode(r.body) as Map<String, dynamic>;
    final List<Map<String, dynamic>> medias =
        ((_mapOf(j['data'])['medias'] as List<dynamic>?) ?? const <dynamic>[])
            .cast<Map<String, dynamic>>();
    return medias
        .map(
          (Map<String, dynamic> e) => UnitVideo(
            bvid: e['bvid'] as String,
            title: (e['title'] as String)
                .replaceAll('<em class="keyword">', '')
                .replaceAll('</em>', ''),
            cover: e['cover'] as String,
            upName: (_mapOf(e['upper'])['name'] as String?) ?? '',
            durationSeconds: e['duration'] as int,
            summary: (e['intro'] as String?) ?? '',
            favTime: e['fav_time'] as int?,
          ),
        )
        .toList();
  }

  /// 收藏箱的统一条目：拉全部收藏夹，再逐夹拉条目并按 #142 映射表降级。
  Future<List<FavEntry>> favoriteEntries() async {
    final List<Folder> folderList = await folders();
    final List<FavEntry> entries = <FavEntry>[];
    for (final Folder folder in folderList) {
      final List<UnitVideo> videoList = await videos(folderId: folder.id);
      for (final UnitVideo video in videoList) {
        entries.add(
          FavEntry(
            id: video.bvid,
            title: video.title,
            platform: 'B站',
            summary: video.summary,
            authorName: video.upName,
            sourceFolderName: folder.title,
            collectedAt: video.favTime == null
                ? null
                : DateTime.fromMillisecondsSinceEpoch(video.favTime! * 1000),
            coverUrl: video.cover.isEmpty ? null : video.cover,
          ),
        );
      }
    }
    return entries;
  }

  /// playurl（fnval=4048：MP4 + DASH 二选一）。
  Future<PlayUrl?> playUrl(String bvid) async {
    final http.Response r = await _get(
      'https://api.bilibili.com/x/player/playurl?bvid=$bvid&cid=0&fnval=4048&qn=80',
    );
    final Map<String, dynamic> j = jsonDecode(r.body) as Map<String, dynamic>;
    if (j['code'] != 0) return null;
    final Map<String, dynamic> dash =
        (_mapOf(j['data'])['dash'] as Map<String, dynamic>?) ??
        const <String, dynamic>{};
    final List<Map<String, dynamic>> videos =
        (dash['video'] as List<dynamic>? ?? const <dynamic>[])
            .cast<Map<String, dynamic>>();
    if (videos.isEmpty) return null;
    final Map<String, dynamic> v = videos.first;
    final List<Map<String, dynamic>> audios =
        (dash['audio'] as List<dynamic>? ?? const <dynamic>[])
            .cast<Map<String, dynamic>>();
    final Map<String, dynamic>? a = audios.isEmpty ? null : audios.first;
    return PlayUrl(
      videoUrl: v['baseUrl'] as String?,
      audioUrl: a?['baseUrl'] as String?,
      backupUrls: ((v['backupUrl'] as List<dynamic>?) ?? const <dynamic>[])
          .cast<String>(),
    );
  }

  Future<http.Response> _get(String url) async {
    return http
        .get(
          Uri.parse(url),
          headers: <String, String>{
            'Referer': _referer,
            'User-Agent': _ua,
            if (_cookie.isNotEmpty) 'Cookie': _cookie,
          },
        )
        .timeout(const Duration(seconds: 20));
  }
}
