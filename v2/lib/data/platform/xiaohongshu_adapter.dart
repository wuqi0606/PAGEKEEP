import 'dart:io';

import 'package:bookmarkhub_android/domain/platform/platform.dart';
import 'package:bookmarkhub_android/domain/platform/xiaohongshu_web.dart';

/// 小红书适配器：通过无头 WebView 网关复用官方页面的登录态与签名能力。
///
/// 小红书接口要求 `x-s` / `x-t` 签名，纯 HTTP 适配器无法稳定工作；
/// 领域层仍保持「登录态 → 收藏夹列表 → 夹内条目」的统一契约，
/// 具体页面打开、滚动采集与解析交给 [XiaohongshuWebGateway]。
class XiaohongshuAdapter extends PlatformAdapter {
  XiaohongshuAdapter({
    required this.cookie,
    required this.gateway,
    bool? isAndroid,
  }) : isAndroid = isAndroid ?? Platform.isAndroid;

  final String cookie;
  final XiaohongshuWebGateway gateway;
  final bool isAndroid;

  XiaohongshuWebAccount? _account;

  @override
  String get platform => platformXiaohongshu;

  @override
  String get label => '小红书';

  @override
  List<String> get requiredCookieKeys => const <String>['web_session'];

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

  Future<XiaohongshuWebAccount> _inspect() async {
    final XiaohongshuWebAccount? cached = _account;
    if (cached != null) return cached;
    if (cookieValue(cookie, 'web_session').isEmpty) {
      return const XiaohongshuWebAccount.failed(
        XiaohongshuWebState.notLoggedIn,
      );
    }
    XiaohongshuWebAccount account;
    try {
      account = await gateway.inspect(cookie);
    } catch (_) {
      account = const XiaohongshuWebAccount.failed(
        XiaohongshuWebState.networkError,
      );
    }
    _account = account;
    return account;
  }

  @override
  Future<LoginStatus> checkLogin() async {
    final XiaohongshuWebAccount account = await _inspect();
    switch (account.state) {
      case XiaohongshuWebState.ok:
        return LoginStatus.valid;
      case XiaohongshuWebState.notLoggedIn:
        return LoginStatus.notLoggedIn;
      case XiaohongshuWebState.riskControl:
        return LoginStatus.riskControl;
      case XiaohongshuWebState.networkError:
        return LoginStatus.networkError;
    }
  }

  @override
  Future<PlatformProfile?> fetchProfile() async {
    final XiaohongshuWebAccount account = await _inspect();
    final String? userId = account.userId;
    if (!account.isOk || userId == null || userId.isEmpty) return null;
    return PlatformProfile(
      platform: platform,
      displayName: _nullIfEmpty(account.displayName),
      avatarUrl: _nullIfEmpty(account.avatarUrl),
      profileUrl: 'https://www.xiaohongshu.com/user/profile/$userId',
    );
  }

  @override
  Future<List<RemoteFolder>> listFolders() async {
    final XiaohongshuWebAccount account = await _inspect();
    if (!account.isOk) return const <RemoteFolder>[];
    return const <RemoteFolder>[
      RemoteFolder(
        id: xiaohongshuFavFolderId,
        name: xiaohongshuFavFolderName,
        count: 0,
      ),
    ];
  }

  @override
  Future<FetchPage> fetchPage(RemoteFolder folder, int page) async {
    if (page > 1) return const FetchPage(items: <PlatformItem>[]);
    final XiaohongshuWebAccount account = await _inspect();
    final String? userId = account.userId;
    if (!account.isOk || userId == null || userId.isEmpty) {
      return const FetchPage(items: <PlatformItem>[]);
    }
    XiaohongshuWebFavorites result;
    try {
      result = await gateway.fetchFavorites(
        cookie: cookie,
        userId: userId,
        folderId: folder.id,
        maxItems: maxItemsPerSync,
      );
    } catch (_) {
      return const FetchPage(items: <PlatformItem>[]);
    }
    if (result.state != XiaohongshuWebState.ok) {
      return const FetchPage(items: <PlatformItem>[]);
    }
    final List<PlatformItem> items = <PlatformItem>[];
    for (final XiaohongshuWebNote note in result.notes) {
      final PlatformItem? item = _toItem(note, folder);
      if (item != null) items.add(item);
    }
    return FetchPage(items: items);
  }

  PlatformItem? _toItem(XiaohongshuWebNote note, RemoteFolder folder) {
    final String noteId = note.noteId.trim();
    if (noteId.isEmpty) return null;
    final String rawTitle = note.title.trim();
    final String summary = (note.summary ?? '').trim();
    final String title = rawTitle.isNotEmpty
        ? rawTitle
        : (summary.isNotEmpty
              ? _truncate(summary, 80)
              : placeholderTitle);
    final String? authorName = _nullIfEmpty(note.authorName);
    final String? authorId = _nullIfEmpty(note.authorId);
    final String? xsecToken = _nullIfEmpty(note.xsecToken);
    final String baseUrl = 'https://www.xiaohongshu.com/explore/$noteId';
    final String url = xsecToken == null
        ? baseUrl
        : '$baseUrl?xsec_token=${Uri.encodeQueryComponent(xsecToken)}'
              '&xsec_source=pc_collect';
    final int? ms = note.collectedAtMs;
    final String? collectedAt = ms == null || ms <= 0
        ? null
        : DateTime.fromMillisecondsSinceEpoch(
            ms,
            isUtc: true,
          ).toIso8601String();
    return PlatformItem(
      platform: platform,
      nativeId: noteId,
      sourceType: 'favorite',
      title: title,
      url: url,
      jumpUrl: buildJumpUrl(
        platform: platform,
        nativeId: noteId,
        url: url,
        isAndroid: isAndroid,
      ),
      summary: _nullIfEmpty(summary),
      coverUrl: _nullIfEmpty(note.coverUrl),
      authorName: authorName,
      authorUrl: authorId == null
          ? null
          : 'https://www.xiaohongshu.com/user/profile/$authorId',
      collectedAt: collectedAt,
      timeConfidence: collectedAt == null ? 'unknown' : 'exact',
      sourceFolderId: folder.id,
      sourceFolderName: folder.name,
      status: 'available',
      favoriteState: 'on',
      likeState: 'unknown',
      extra: <String, Object?>{
        'type': 'note',
        if (rawTitle.isEmpty) 'titleMissing': true,
        if (xsecToken != null) 'xsecToken': xsecToken,
      },
    );
  }

  static String? _nullIfEmpty(String? value) {
    final String text = (value ?? '').trim();
    return text.isEmpty ? null : text;
  }

  static String _truncate(String value, int max) {
    final String text = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text.length <= max) return text;
    return '${text.substring(0, max)}…';
  }
}
