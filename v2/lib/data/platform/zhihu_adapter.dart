import 'dart:io';

import 'package:bookmarkhub_android/core/http_transport.dart';
import 'package:bookmarkhub_android/domain/platform/platform.dart';
import 'package:bookmarkhub_android/domain/platform/identity.dart';

// ── 知乎 ────────────────────────────────────────────────────────────

/// 知乎适配器：登录态（/api/v4/me）→ 收藏夹列表（favlists）→ 夹内条目。
///
/// 端点与字段口径来自 #189 实测与 #142 §3.4：
/// - `favlists` 端点**只要 Cookie 就通，不需要 `x-zse-96`**（#189 §3.1 实测）；
/// - 夹内条目 `answer` 类的 `title` 来自 `question.title`，文章类取 `title`，
///   两者都缺失时退回摘要，避免把平台正常条目当「无标题」。
class ZhihuAdapter extends PlatformAdapter {
  ZhihuAdapter({required this.transport, required this.cookie, bool? isAndroid})
    : isAndroid = isAndroid ?? Platform.isAndroid;

  final HttpTransport transport;
  final String cookie;
  final bool isAndroid;

  String? _urlToken;
  String? _displayName;
  String? _avatarUrl;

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
    _displayName = nullIfEmpty(asText(body?['name']));
    _avatarUrl = _readAvatar(body);
    if (_urlToken == null) {
      final String id = asText(body?['id']);
      if (id.isNotEmpty && id != '0') _urlToken = id;
    }
    return LoginStatus.valid;
  }

  static String? _readAvatar(Map<String, dynamic>? body) {
    if (body == null) return null;
    final Object? rawAvatar = body['avatar'];
    String? value;
    if (rawAvatar is Map<String, dynamic>) {
      value =
          nullIfEmpty(asText(rawAvatar['url'])) ??
          nullIfEmpty(asText(rawAvatar['avatar_url'])) ??
          nullIfEmpty(asText(rawAvatar['template']));
    } else if (rawAvatar is String) {
      value = nullIfEmpty(rawAvatar);
    }
    value ??= nullIfEmpty(asText(body['avatar_url']));
    if (value == null) return null;
    if (value.contains('{size}')) {
      return value.replaceAll('{size}', 'l');
    }
    return value;
  }

  @override
  Future<PlatformProfile?> fetchProfile() async {
    if (_urlToken == null && _displayName == null) {
      await checkLogin();
    }
    if (_urlToken == null && _displayName == null) return null;
    final String profileUrl = _urlToken == null
        ? 'https://www.zhihu.com/'
        : 'https://www.zhihu.com/people/$_urlToken';
    return PlatformProfile(
      platform: platform,
      displayName: _displayName,
      avatarUrl: _avatarUrl,
      profileUrl: profileUrl,
    );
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
      folders.add(
        RemoteFolder(
          id: id,
          name: asText(raw['title']),
          count: (raw['item_count'] as int?) ?? 0,
          isPublic: raw['is_public'] as bool?,
        ),
      );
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
    final String summary =
        nullIfEmpty(asText(content['excerpt'])) ??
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
    Map<String, dynamic> content,
    Map<String, dynamic> object,
  ) {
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
