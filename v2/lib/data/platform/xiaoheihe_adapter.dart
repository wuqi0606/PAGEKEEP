import 'dart:io';

import 'package:html/parser.dart' as html_parser;

import 'package:bookmarkhub_android/core/http_transport.dart';
import 'package:bookmarkhub_android/data/platform/xiaoheihe_signer.dart';
import 'package:bookmarkhub_android/domain/platform/platform.dart';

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
  }) : isAndroid = isAndroid ?? Platform.isAndroid,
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
  Future<PlatformProfile?> fetchProfile() async {
    final String heyboxId = _heyboxId;
    if (heyboxId.isEmpty) return null;
    String? displayName;
    String? avatarUrl;

    Map<String, dynamic>? detail;
    final HttpTextResponse? profileResponse = await _getSigned(
      '/bbs/app/profile/user/profile',
      <String, String>{'userid': heyboxId},
    );
    if (profileResponse != null) {
      final Map<String, dynamic>? body = decodeObject(profileResponse.body);
      final Object? result = body?['result'];
      if (result is Map<String, dynamic>) {
        final Object? detailRaw = result['account_detail'];
        if (detailRaw is Map<String, dynamic>) detail = detailRaw;
      }
    }
    if (detail == null) {
      final HttpTextResponse? accountResponse = await _getSigned(
        '/account/info/',
        const <String, String>{},
      );
      if (accountResponse != null) {
        final Map<String, dynamic>? body = decodeObject(accountResponse.body);
        final Object? result = body?['result'];
        if (result is Map<String, dynamic>) {
          final Object? detailRaw = result['account_detail'];
          detail = detailRaw is Map<String, dynamic> ? detailRaw : result;
        }
      }
    }
    if (detail != null) {
      displayName =
          nullIfEmpty(asText(detail['username'])) ??
          nullIfEmpty(asText(detail['name']));
      avatarUrl =
          nullIfEmpty(asText(detail['avatar'])) ??
          nullIfEmpty(asText(detail['avartar']));
    }
    return PlatformProfile(
      platform: platform,
      displayName: displayName,
      avatarUrl: avatarUrl,
      profileUrl:
          'https://www.xiaoheihe.cn/bbs/user_profile_share?user_id=$heyboxId',
    );
  }

  @override
  Future<LoginStatus> checkLogin() async {
    final String heyboxId = _heyboxId;
    if (heyboxId.isEmpty) return LoginStatus.notLoggedIn;
    final HttpTextResponse? response = await _getSigned(
      '/bbs/web/profile/favours',
      <String, String>{'userid': heyboxId, 'limit': '1', 'offset': '0'},
    );
    if (response == null) return LoginStatus.networkError;
    if (response.statusCode == 401) return LoginStatus.notLoggedIn;
    if (response.statusCode == 403) return LoginStatus.riskControl;
    final Map<String, dynamic>? body = decodeObject(response.body);
    if (body == null) return LoginStatus.networkError;
    final String status = asText(body['status']).toLowerCase();
    final String message = asText(
      body['msg'] ?? body['message'] ?? body['error'],
    );
    if (status == 'ok') return LoginStatus.valid;
    if (status == 'login') return LoginStatus.notLoggedIn;
    if (status == 'show_captcha' ||
        status == 'captcha' ||
        message.contains('验证码') ||
        message.contains('人机')) {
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
      <String, String>{'userid': heyboxId, 'limit': '1', 'offset': '0'},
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
    final Map<String, dynamic> result = rawResult is Map<String, dynamic>
        ? rawResult
        : const <String, dynamic>{};
    final List<Object?> rawList = rawResult is List<Object?>
        ? rawResult
        : decodeList(
            result['links'] ??
                result['list'] ??
                result['items'] ??
                result['moments'],
          );
    final List<PlatformItem> items = <PlatformItem>[];
    for (final Object? raw in rawList) {
      if (raw is! Map<String, dynamic>) continue;
      final PlatformItem? item = _toItem(raw, folder);
      if (item != null) items.add(item);
    }
    final int totalPage = _readTotalPage(body);
    final bool hasMore = totalPage > 0
        ? page < totalPage
        : rawList.length >= pageSize;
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

    final String description = _plainText(
      _firstText(<Object?>[
        raw['description'],
        raw['desc'],
        link['description'],
        link['desc'],
        raw['text'],
        link['text'],
      ]),
    );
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
      timeConfidence:
          (raw['create_at'] ?? raw['created_at'] ?? raw['time']) == null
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
        'imageCount': thumbs.length > imgs.length ? thumbs.length : imgs.length,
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
      return raw
          .replaceAll(RegExp(r'<[^>]+>'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
    }
  }

  static String _truncate(String value, int maxLength) {
    if (value.length <= maxLength) return value;
    return '${value.substring(0, maxLength)}…';
  }
}
