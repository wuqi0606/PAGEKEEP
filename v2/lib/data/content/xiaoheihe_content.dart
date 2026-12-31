/// 小黑盒帖子正文抓取与缓存服务。
///
/// 列表同步只保存标题/摘要/作者等轻量字段；打开详情时按需请求
/// `/bbs/app/link/tree` 取回帖子正文，转成 [ContentDocument] 并按 itemId 缓存。
library;

import 'dart:async';
import 'dart:convert';

import 'package:bookmarkhub_android/data/platform/adapters.dart';
import 'package:bookmarkhub_android/core/http_transport.dart';
import 'package:bookmarkhub_android/data/platform/xiaoheihe_signer.dart';
import 'package:bookmarkhub_android/domain/content/content_cache.dart';
import 'package:bookmarkhub_android/domain/content/content_source.dart';
import 'package:bookmarkhub_android/domain/content/content_document.dart';
import 'package:bookmarkhub_android/domain/auth/credential_store.dart';
import 'package:bookmarkhub_android/data/content/html_blocks.dart';
import 'package:bookmarkhub_android/domain/platform/identity.dart';

/// 小黑盒正文客户端：带登录 Cookie 与 `hkey` 签名的只读 GET。
class XiaoheiheContentClient {
  XiaoheiheContentClient({
    required this.transport,
    required this.cookie,
    DateTime Function()? clock,
    String Function()? nonceFactory,
  }) : _clock = clock ?? DateTime.now,
       _nonceFactory = nonceFactory ?? XiaoheiheSigner.randomNonce;

  final HttpTransport transport;
  final String cookie;
  final DateTime Function() _clock;
  final String Function() _nonceFactory;

  static const String _host = 'api.xiaoheihe.cn';
  static const String _referer = 'https://www.xiaoheihe.cn/';
  static const String _ua =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/128.0.0.0 Safari/537.36';

  String get _heyboxId {
    for (final String key in const <String>[
      'heybox_id',
      'user_heybox_id',
      'userid',
    ]) {
      final String value = XiaoheiheAdapter.cookieValue(cookie, key);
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

  Uri _signedUri(String path, Map<String, String> extra) {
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

  Future<ContentDocument> fetch(ContentTarget target) async {
    if (cookie.trim().isEmpty) {
      throw const ContentException(ContentFailureKind.authRequired);
    }
    final Uri url = _signedUri('/bbs/app/link/tree', <String, String>{
      'link_id': target.nativeId,
    });
    HttpTextResponse response;
    try {
      response = await transport.get(url, headers: _headers);
    } catch (error) {
      throw ContentException(ContentFailureKind.network, error);
    }
    if (response.statusCode == 401) {
      throw const ContentException(ContentFailureKind.authRequired);
    }
    if (response.statusCode == 403) {
      throw const ContentException(ContentFailureKind.riskControl);
    }
    if (response.statusCode != 200) {
      throw ContentException(
        ContentFailureKind.network,
        'HTTP ${response.statusCode}',
      );
    }
    final Map<String, dynamic>? body = decodeObject(response.body);
    if (body == null || body.isEmpty) {
      throw const ContentException(ContentFailureKind.empty);
    }
    final String status = asText(body['status']).toLowerCase();
    final String message = asText(
      body['msg'] ?? body['message'] ?? body['error'],
    );
    if (status == 'login') {
      throw const ContentException(ContentFailureKind.authRequired);
    }
    if (status == 'show_captcha' ||
        status == 'captcha' ||
        message.contains('验证码') ||
        message.contains('人机')) {
      throw const ContentException(ContentFailureKind.riskControl);
    }
    if (status != 'ok') {
      if (message.contains('不存在') ||
          message.contains('已删除') ||
          message.contains('找不到')) {
        throw const ContentException(ContentFailureKind.empty);
      }
      throw ContentException(
        ContentFailureKind.network,
        message.isEmpty ? status : message,
      );
    }
    final Object? rawResult = body['result'];
    final Map<String, dynamic> result = rawResult is Map
        ? Map<String, dynamic>.from(rawResult)
        : const <String, dynamic>{};
    final Object? rawLink = result['link'];
    if (rawLink is! Map) {
      throw const ContentException(ContentFailureKind.empty);
    }
    final Map<String, dynamic> link = Map<String, dynamic>.from(rawLink);
    return _parseLink(target, link);
  }

  ContentDocument _parseLink(ContentTarget target, Map<String, dynamic> link) {
    final String title =
        firstNonEmptyText(<Object?>[link['title'], target.fallbackTitle]) ?? '';
    final String description = asText(link['description']).trim();
    final List<ContentBlock> blocks = _parseBlocks(link['text']);
    final String summary = description.isEmpty
        ? target.fallbackSummary.trim()
        : description;
    final String status = blocks.isEmpty ? 'summary_only' : 'full';
    final List<ContentBlock> finalBlocks = blocks.isNotEmpty
        ? blocks
        : <ContentBlock>[
            if (summary.isNotEmpty)
              ParagraphBlock(<ContentSpan>[ContentSpan(text: summary)]),
          ];
    final ContentAuthor author = _parseAuthor(link, target.fallbackAuthor);
    final ContentMetrics metrics = ContentMetrics(
      voteCount: _intValue(link['link_award_num'] ?? link['award_num']),
      commentCount: _intValue(link['comment_num'] ?? link['reply_num']),
    );
    final String sourceUrl = target.sourceUrl.trim().isNotEmpty
        ? target.sourceUrl
        : 'https://www.xiaoheihe.cn/app/bbs/link/${target.nativeId}';
    return ContentDocument(
      platform: platformXiaoheihe,
      contentType: 'link',
      title: title.trim().isEmpty ? target.fallbackTitle : title,
      author: author,
      metrics: metrics,
      blocks: finalBlocks,
      sourceUrl: sourceUrl,
      publishedAt: formatPlatformTime(
        link['create_at'] ?? link['created_at'] ?? link['time'],
      ),
      updatedAt: formatPlatformTime(link['modify_at'] ?? link['updated_at']),
      contentStatus: status,
      fetchedAt: DateTime.now().toUtc().toIso8601String(),
    );
  }

  List<ContentBlock> _parseBlocks(Object? rawText) {
    final List<Map<String, dynamic>> rawBlocks = <Map<String, dynamic>>[];
    if (rawText is String) {
      final String trimmed = rawText.trim();
      if (trimmed.isNotEmpty) {
        Object? decoded;
        try {
          decoded = jsonDecode(trimmed);
        } catch (_) {
          decoded = trimmed;
        }
        if (decoded is String) {
          if (decoded.trim().isNotEmpty) {
            rawBlocks.add(<String, dynamic>{'type': 'html', 'text': decoded});
          }
        } else if (decoded is List) {
          for (final Object? item in decoded) {
            if (item is Map) {
              rawBlocks.add(Map<String, dynamic>.from(item));
            }
          }
        }
      }
    } else if (rawText is List) {
      for (final Object? item in rawText) {
        if (item is Map) rawBlocks.add(Map<String, dynamic>.from(item));
      }
    } else if (rawText is Map) {
      rawBlocks.add(Map<String, dynamic>.from(rawText));
    }

    final List<ContentBlock> htmlBlocks = <ContentBlock>[];
    final List<ContentBlock> imageBlocks = <ContentBlock>[];
    for (final Map<String, dynamic> block in rawBlocks) {
      final String type = asText(block['type']).toLowerCase();
      if (type == 'html' || type == 'p' || type == 'paragraph') {
        final String html = asText(block['text']);
        if (html.trim().isNotEmpty) {
          htmlBlocks.addAll(ZhihuHtmlParser.parse(html));
        }
      } else if (type == 'text') {
        final String text = asText(block['text']).trim();
        if (text.isNotEmpty) {
          htmlBlocks.add(
            ParagraphBlock(<ContentSpan>[ContentSpan(text: text)]),
          );
        }
      } else if (type == 'img') {
        final String url = asText(block['url'] ?? block['src']).trim();
        if (url.isEmpty) continue;
        imageBlocks.add(
          ImageBlock(
            url: url,
            width: _intValue(block['width'])?.toDouble(),
            height: _intValue(block['height'])?.toDouble(),
          ),
        );
      }
    }
    final bool htmlHasImages = htmlBlocks.any(
      (ContentBlock b) => b is ImageBlock,
    );
    if (htmlHasImages) return htmlBlocks;
    return <ContentBlock>[...htmlBlocks, ...imageBlocks];
  }

  ContentAuthor _parseAuthor(Map<String, dynamic> link, String fallback) {
    final Object? rawUser = link['user'];
    final Map<String, dynamic> user = rawUser is Map
        ? Map<String, dynamic>.from(rawUser)
        : const <String, dynamic>{};
    final String name =
        firstNonEmptyText(<Object?>[
          user['username'],
          user['nickname'],
          user['name'],
          link['link_user'],
          fallback,
        ]) ??
        '';
    final String? avatar = firstNonEmptyText(<Object?>[
      user['avatar_url'],
      user['avatar'],
      user['avatar_url_256'],
      user['avatar_url_template'],
    ]);
    final String headline =
        firstNonEmptyText(<Object?>[
          user['description'],
          user['bio'],
          user['sign'],
        ]) ??
        '';
    final String userId =
        firstNonEmptyText(<Object?>[
          user['heybox_id'],
          user['userid'],
          link['link_user_id'],
        ]) ??
        '';
    return ContentAuthor(
      name: name.trim(),
      headline: headline.trim(),
      avatarUrl: avatar,
      url: userId.isEmpty
          ? null
          : 'https://www.xiaoheihe.cn/app/user/profile/$userId',
    );
  }

  int? _intValue(Object? raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw);
    return null;
  }
}

/// 生产环境小黑盒内容源：凭证存储 + 正文客户端 + SQLite 缓存。
class XiaoheiheContentService implements ContentSource {
  XiaoheiheContentService({
    required this.cache,
    this.credentials,
    HttpTransport? transport,
    String? cookieOverride,
    DateTime Function()? clock,
    String Function()? nonceFactory,
  }) : _transport = transport ?? const RealHttpTransport(),
       _cookieOverride = cookieOverride,
       _clock = clock,
       _nonceFactory = nonceFactory;

  final ContentCache cache;
  final CredentialStore? credentials;
  final HttpTransport _transport;
  final String? _cookieOverride;
  final DateTime Function()? _clock;
  final String Function()? _nonceFactory;

  @override
  Future<ContentDocument?> cached(String itemId) => cache.read(itemId);

  @override
  Future<ContentDocument> fetch(ContentTarget target) async {
    String cookie = _cookieOverride ?? '';
    if (cookie.isEmpty) {
      cookie = (await credentials?.loadCookie(platformXiaoheihe)) ?? '';
    }
    final XiaoheiheContentClient client = XiaoheiheContentClient(
      transport: _transport,
      cookie: cookie,
      clock: _clock,
      nonceFactory: _nonceFactory,
    );
    final ContentDocument doc = await client.fetch(target);
    await cache.write(target.itemId, doc);
    return doc;
  }
}
