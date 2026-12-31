/// 小红书笔记正文抓取与缓存服务。
///
/// 笔记详情页在登录态下由无头 WebView 打开并回传标题、正文、图片与互动数据，
/// 再转为统一 [ContentDocument] 并按 itemId 缓存。
library;

import 'package:bookmarkhub_android/domain/auth/credential_store.dart';
import 'package:bookmarkhub_android/domain/content/content_cache.dart';
import 'package:bookmarkhub_android/domain/content/content_document.dart';
import 'package:bookmarkhub_android/domain/content/content_source.dart';
import 'package:bookmarkhub_android/domain/platform/platform.dart';
import 'package:bookmarkhub_android/domain/platform/xiaohongshu_web.dart';

class XiaohongshuContentService implements ContentSource {
  XiaohongshuContentService({
    required this.cache,
    required this.gateway,
    this.credentials,
    this.cookieOverride,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final ContentCache cache;
  final XiaohongshuWebGateway gateway;
  final CredentialStore? credentials;
  final String? cookieOverride;
  final DateTime Function() _clock;

  @override
  Future<ContentDocument?> cached(String itemId) => cache.read(itemId);

  @override
  Future<ContentDocument> fetch(ContentTarget target) async {
    String cookie = cookieOverride ?? '';
    if (cookie.isEmpty) {
      cookie = (await credentials?.loadCookie(platformXiaohongshu)) ?? '';
    }
    if (cookie.trim().isEmpty) {
      throw const ContentException(ContentFailureKind.authRequired);
    }
    XiaohongshuWebNoteResult result;
    try {
      result = await gateway.fetchNote(
        cookie: cookie,
        noteId: target.nativeId,
        url: target.sourceUrl,
      );
    } catch (error) {
      throw ContentException(ContentFailureKind.network, error);
    }
    switch (result.state) {
      case XiaohongshuWebState.notLoggedIn:
        throw const ContentException(ContentFailureKind.authRequired);
      case XiaohongshuWebState.riskControl:
        throw const ContentException(ContentFailureKind.riskControl);
      case XiaohongshuWebState.networkError:
        throw const ContentException(ContentFailureKind.network);
      case XiaohongshuWebState.ok:
        break;
    }
    final XiaohongshuWebNoteDetail? detail = result.detail;
    if (detail == null) {
      throw const ContentException(ContentFailureKind.empty);
    }
    final List<ContentBlock> blocks = buildXiaohongshuBlocks(detail);
    final ContentDocument doc = ContentDocument(
      platform: platformXiaohongshu,
      contentType: 'note',
      title: detail.title.trim().isEmpty
          ? target.fallbackTitle
          : detail.title.trim(),
      author: ContentAuthor(
        name: (detail.authorName ?? '').trim(),
        avatarUrl: detail.authorAvatarUrl,
      ),
      metrics: ContentMetrics(
        voteCount: parseCompactCount(detail.likes),
        commentCount: parseCompactCount(detail.comments),
      ),
      blocks: blocks,
      sourceUrl: detail.sourceUrl.trim().isNotEmpty
          ? detail.sourceUrl.trim()
          : target.sourceUrl,
      publishedAt: detail.publishedAt,
      contentStatus: 'full',
      fetchedAt: _clock().toUtc().toIso8601String(),
    );
    await cache.write(target.itemId, doc);
    return doc;
  }
}

List<ContentBlock> buildXiaohongshuBlocks(XiaohongshuWebNoteDetail detail) {
  final List<ContentBlock> blocks = <ContentBlock>[];
  final String desc = detail.desc.trim();
  if (desc.isNotEmpty) {
    for (final String line in desc.split(RegExp(r'\n+'))) {
      final String text = line.trim();
      if (text.isEmpty) continue;
      blocks.add(
        ParagraphBlock(<ContentSpan>[ContentSpan(text: text)]),
      );
    }
  }
  for (final String url in detail.images) {
    if (url.trim().isEmpty) continue;
    blocks.add(ImageBlock(url: url.trim()));
  }
  return blocks;
}

/// 互动数文本（如 `1.2万`、`3456`、`1.1w`）转整数；无法解析返回 null。
int? parseCompactCount(String? raw) {
  String text = (raw ?? '').trim();
  if (text.isEmpty) return null;
  text = text.replaceAll(RegExp(r'[,\s]'), '');
  double multiplier = 1;
  if (text.endsWith('万') || text.endsWith('w') || text.endsWith('W')) {
    multiplier = 10000;
    text = text.substring(0, text.length - 1);
  } else if (text.endsWith('千') || text.endsWith('k') || text.endsWith('K')) {
    multiplier = 1000;
    text = text.substring(0, text.length - 1);
  }
  final double? value = double.tryParse(text);
  if (value == null) return null;
  return (value * multiplier).round();
}
