/// 小红书无头 WebView 网关契约。
///
/// 小红书网页接口依赖页面现算的 `x-s` / `x-t` 签名（缺失统一 406），
/// 因此同步不直接走纯 HTTP，而是由应用内 WebView 打开官方页面，复用页面
/// 自身的登录态与签名能力，再把渲染后的笔记/详情数据回传给适配器。
///
/// 本文件只描述领域契约与数据结构，不依赖 Flutter 或 WebView 实现。
library;

enum XiaohongshuWebState { ok, notLoggedIn, riskControl, networkError }

class XiaohongshuWebAccount {
  const XiaohongshuWebAccount({
    required this.state,
    this.userId,
    this.displayName,
    this.avatarUrl,
  });

  const XiaohongshuWebAccount.failed(this.state)
    : userId = null,
      displayName = null,
      avatarUrl = null;

  final XiaohongshuWebState state;
  final String? userId;
  final String? displayName;
  final String? avatarUrl;

  bool get isOk => state == XiaohongshuWebState.ok;
}

class XiaohongshuWebNote {
  const XiaohongshuWebNote({
    required this.noteId,
    required this.title,
    this.coverUrl,
    this.authorName,
    this.authorId,
    this.summary,
    this.collectedAtMs,
    this.xsecToken,
  });

  final String noteId;
  final String title;
  final String? coverUrl;
  final String? authorName;
  final String? authorId;
  final String? summary;
  final int? collectedAtMs;

  /// 小红书详情页访问令牌；缺少它时网页容易跳到安全验证页。
  final String? xsecToken;
}

class XiaohongshuWebFavorites {
  const XiaohongshuWebFavorites({
    required this.state,
    this.notes = const <XiaohongshuWebNote>[],
    this.truncated = false,
  });

  final XiaohongshuWebState state;
  final List<XiaohongshuWebNote> notes;
  final bool truncated;
}

class XiaohongshuWebNoteDetail {
  const XiaohongshuWebNoteDetail({
    required this.noteId,
    required this.title,
    this.authorName,
    this.authorAvatarUrl,
    this.desc = '',
    this.images = const <String>[],
    this.likes,
    this.collects,
    this.comments,
    this.publishedAt,
    this.sourceUrl = '',
  });

  final String noteId;
  final String title;
  final String? authorName;
  final String? authorAvatarUrl;
  final String desc;
  final List<String> images;
  final String? likes;
  final String? collects;
  final String? comments;
  final String? publishedAt;
  final String sourceUrl;
}

class XiaohongshuWebNoteResult {
  const XiaohongshuWebNoteResult({required this.state, this.detail});

  final XiaohongshuWebState state;
  final XiaohongshuWebNoteDetail? detail;
}

/// 网关：真实实现基于无头 WebView，测试可注入替身。
abstract class XiaohongshuWebGateway {
  /// 打开官方页面，确认登录态并读取当前账号的 userId / 昵称 / 头像。
  Future<XiaohongshuWebAccount> inspect(String cookie);

  /// 打开「我的收藏 → 笔记」页面并滚动采集笔记列表。
  Future<XiaohongshuWebFavorites> fetchFavorites({
    required String cookie,
    required String userId,
    String folderId = xiaohongshuFavFolderId,
    int maxItems = 1000,
  });

  /// 打开笔记详情页并采集标题、正文、图片与互动数据。
  Future<XiaohongshuWebNoteResult> fetchNote({
    required String cookie,
    required String noteId,
    required String url,
  });
}

/// 小红书收藏没有分组，笔记收藏对应唯一虚拟收藏夹。
const String xiaohongshuFavFolderId = 'notes';
const String xiaohongshuFavFolderName = '收藏笔记';
