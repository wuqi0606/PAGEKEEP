/// 知乎正文抓取与缓存服务。
///
/// 列表同步只保存标题/摘要/作者等轻量字段；用户打开详情时，这里按需请求
/// 单条回答/文章/想法正文，转成 [ContentDocument] 并写入 [ContentCache]。
library;

import 'dart:async';

import '../adapters.dart';
import '../http_transport.dart';
import '../sync_pipeline.dart';
import 'content_cache.dart';
import 'document.dart';
import 'html_blocks.dart';
import 'identity.dart';

/// 打开知乎详情所需的最小定位信息。
class ZhihuContentTarget {
  const ZhihuContentTarget({
    required this.itemId,
    required this.nativeId,
    this.contentType = 'answer',
    this.questionId,
    this.sourceUrl = '',
    this.fallbackTitle = '',
    this.fallbackAuthor = '',
    this.fallbackSummary = '',
  });

  final String itemId;
  final String nativeId;

  /// answer / article / pin
  final String contentType;
  final String? questionId;
  final String sourceUrl;
  final String fallbackTitle;
  final String fallbackAuthor;
  final String fallbackSummary;
}

class ZhihuContentException implements Exception {
  const ZhihuContentException(this.kind, [this.cause]);

  final ZhihuContentFailureKind kind;
  final Object? cause;

  @override
  String toString() => 'ZhihuContentException($kind, $cause)';
}

enum ZhihuContentFailureKind { authRequired, riskControl, network, empty }

/// 阅读页依赖的知乎内容源。测试可注入内存假实现。
abstract class ZhihuContentSource {
  Future<ContentDocument?> cached(String itemId);

  Future<ContentDocument> fetch(ZhihuContentTarget target);
}

/// 知乎正文客户端：只读 GET，带登录 Cookie。
class ZhihuContentClient {
  ZhihuContentClient({
    required this.transport,
    required this.cookie,
  });

  final HttpTransport transport;
  final String cookie;

  static const String _ua =
      'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) '
      'Chrome/128.0.0.0 Mobile Safari/537.36';

  Map<String, String> get _headers => <String, String>{
        'User-Agent': _ua,
        'Referer': 'https://www.zhihu.com/',
        'Accept': 'application/json, text/plain, */*',
        if (cookie.isNotEmpty) 'Cookie': cookie,
      };

  Future<ContentDocument> fetch(ZhihuContentTarget target) async {
    if (cookie.trim().isEmpty) {
      throw const ZhihuContentException(ZhihuContentFailureKind.authRequired);
    }
    final String type = target.contentType.trim().isEmpty
        ? 'answer'
        : target.contentType.trim();
    final Uri url;
    switch (type) {
      case 'article':
        url = Uri.parse(
          'https://www.zhihu.com/api/v4/articles/${target.nativeId}',
        );
        break;
      case 'pin':
        url = Uri.parse(
          'https://www.zhihu.com/api/v4/pins/${target.nativeId}',
        );
        break;
      case 'answer':
      default:
        url = Uri.parse(
          'https://www.zhihu.com/api/v4/answers/${target.nativeId}'
          '?include=content%2Cexcerpt%2Cauthor%2Cvoteup_count%2Ccomment_count'
          '%2Ccreated_time%2Cupdated_time%2Cquestion.title%2Cquestion.id',
        );
        break;
    }
    HttpTextResponse? response;
    try {
      response = await transport.get(url, headers: _headers);
    } catch (error) {
      throw ZhihuContentException(
        ZhihuContentFailureKind.network,
        error,
      );
    }
    if (response.statusCode == 401) {
      throw const ZhihuContentException(ZhihuContentFailureKind.authRequired);
    }
    if (response.statusCode == 403) {
      throw const ZhihuContentException(ZhihuContentFailureKind.riskControl);
    }
    if (response.statusCode != 200) {
      throw ZhihuContentException(
        ZhihuContentFailureKind.network,
        'HTTP ${response.statusCode}',
      );
    }
    final Map<String, dynamic>? body = decodeObject(response.body);
    if (body == null || body.isEmpty) {
      throw const ZhihuContentException(ZhihuContentFailureKind.empty);
    }
    return _parseBody(target, type, body);
  }

  ContentDocument _parseBody(
    ZhihuContentTarget target,
    String type,
    Map<String, dynamic> body,
  ) {
    final Map<String, dynamic>? questionMap = body['question'] is Map
        ? Map<String, dynamic>.from(body['question'] as Map)
        : null;
    final String title = resolveZhihuTitle(
      content: body,
      summary: target.fallbackTitle,
    );
    final String summary = nullIfEmpty(asText(body['excerpt'])) ??
        target.fallbackSummary;
    final String rawHtml = asText(body['content']);
    List<ContentBlock> blocks = rawHtml.trim().isEmpty
        ? const <ContentBlock>[]
        : ZhihuHtmlParser.parse(rawHtml);
    String status = 'full';
    if (blocks.isEmpty) {
      status = 'summary_only';
      if (summary.trim().isNotEmpty) {
        blocks = <ContentBlock>[
          ParagraphBlock(<ContentSpan>[ContentSpan(text: summary.trim())]),
        ];
      }
    }
    final ContentAuthor author = _parseAuthor(body);
    final ContentMetrics metrics = ContentMetrics(
      voteCount: _intValue(body['voteup_count'] ?? body['vote_up_count']),
      commentCount: _intValue(body['comment_count']),
    );
    final String? publishedAt = formatPlatformTime(
      body['created_time'] ?? body['created'],
    );
    final String? updatedAt = formatPlatformTime(
      body['updated_time'] ?? body['updated'],
    );
    String sourceUrl = target.sourceUrl;
    if (sourceUrl.isEmpty) {
      if (type == 'answer') {
        final String? qid = target.questionId ??
            (questionMap == null ? null : asText(questionMap['id']));
        if (qid != null && qid.isNotEmpty) {
          sourceUrl =
              'https://www.zhihu.com/question/$qid/answer/${target.nativeId}';
        }
      } else if (type == 'article') {
        sourceUrl = 'https://zhuanlan.zhihu.com/p/${target.nativeId}';
      }
    }
    return ContentDocument(
      platform: 'zhihu',
      contentType: type == 'pin' ? 'pin' : type,
      title: title.isEmpty ? target.fallbackTitle : title,
      author: author,
      metrics: metrics,
      blocks: blocks,
      sourceUrl: sourceUrl,
      publishedAt: publishedAt,
      updatedAt: updatedAt,
      contentStatus: status,
      fetchedAt: DateTime.now().toUtc().toIso8601String(),
    );
  }

  ContentAuthor _parseAuthor(Map<String, dynamic> body) {
    final Map<String, dynamic>? raw = body['author'] is Map
        ? Map<String, dynamic>.from(body['author'] as Map)
        : null;
    if (raw == null) return const ContentAuthor();
    String? avatar = nullIfEmpty(asText(raw['avatar_url']));
    if (avatar == null) {
      final String template = asText(raw['avatar_url_template']);
      if (template.isNotEmpty) {
        avatar = template.replaceAll('{size}', 'xl');
      }
    }
    String? url = nullIfEmpty(asText(raw['url']));
    if (url == null) {
      final String token = asText(raw['url_token']);
      if (token.isNotEmpty) url = 'https://www.zhihu.com/people/$token';
    }
    return ContentAuthor(
      name: asText(raw['name']).trim(),
      headline: (nullIfEmpty(asText(raw['headline'])) ??
              nullIfEmpty(asText(raw['description'])) ??
              '')
          .trim(),
      avatarUrl: avatar,
      url: url,
    );
  }

  int? _intValue(Object? raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw);
    return null;
  }
}

/// 生产环境内容源：凭证存储 + 正文客户端 + SQLite 缓存。
class ZhihuContentService implements ZhihuContentSource {
  ZhihuContentService({
    required this.cache,
    this.credentials,
    HttpTransport? transport,
    String? cookieOverride,
  })  : _transport = transport ?? const RealHttpTransport(),
        _cookieOverride = cookieOverride;

  final ContentCache cache;
  final CredentialStore? credentials;
  final HttpTransport _transport;
  final String? _cookieOverride;

  @override
  Future<ContentDocument?> cached(String itemId) => cache.read(itemId);

  @override
  Future<ContentDocument> fetch(ZhihuContentTarget target) async {
    String cookie = _cookieOverride ?? '';
    if (cookie.isEmpty) {
      cookie = (await credentials?.loadCookie('zhihu')) ?? '';
    }
    final ZhihuContentClient client = ZhihuContentClient(
      transport: _transport,
      cookie: cookie,
    );
    final ContentDocument doc = await client.fetch(target);
    await cache.write(target.itemId, doc);
    return doc;
  }
}

/// 从展示条目构造知乎详情定位信息。
ZhihuContentTarget zhihuTargetFromEntry({
  required String itemId,
  required String nativeId,
  required String contentType,
  String? questionId,
  required String sourceUrl,
  required String fallbackTitle,
  required String fallbackAuthor,
  required String fallbackSummary,
}) =>
    ZhihuContentTarget(
      itemId: itemId,
      nativeId: nativeId,
      contentType: contentType,
      questionId: questionId,
      sourceUrl: sourceUrl,
      fallbackTitle: fallbackTitle,
      fallbackAuthor: fallbackAuthor,
      fallbackSummary: fallbackSummary,
    );