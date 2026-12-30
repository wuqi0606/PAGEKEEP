/// 平台正文的统一内容模型。
///
/// 各平台适配器只负责把平台 API/HTML 转成 [ContentDocument] 与 [ContentBlock]，
/// 阅读页只认这一套模型，不直接解析平台 HTML。这样新增平台时只需要补
/// 「采集 + 解析」，不需要改动阅读器外壳。
library;

/// 正文中的一段内联样式片段。
class ContentSpan {
  const ContentSpan({
    required this.text,
    this.bold = false,
    this.italic = false,
    this.code = false,
    this.href,
  });

  final String text;
  final bool bold;
  final bool italic;
  final bool code;
  final String? href;

  Map<String, Object?> toJson() => <String, Object?>{
        'text': text,
        if (bold) 'bold': true,
        if (italic) 'italic': true,
        if (code) 'code': true,
        if (href != null && href!.isNotEmpty) 'href': href,
      };

  static ContentSpan fromJson(Map<String, dynamic> json) => ContentSpan(
        text: (json['text'] as String?) ?? '',
        bold: json['bold'] == true,
        italic: json['italic'] == true,
        code: json['code'] == true,
        href: json['href'] as String?,
      );
}

/// 正文内容块基类。
abstract class ContentBlock {
  const ContentBlock();

  String get type;

  Map<String, Object?> toJson();

  static ContentBlock fromJson(Map<String, dynamic> json) {
    switch (json['type']) {
      case 'heading':
        return HeadingBlock(
          level: (json['level'] as int?) ?? 2,
          text: (json['text'] as String?) ?? '',
        );
      case 'quote':
        return QuoteBlock(
          spans: _decodeSpans(json['spans']),
        );
      case 'image':
        return ImageBlock(
          url: (json['url'] as String?) ?? '',
          width: (json['width'] as num?)?.toDouble(),
          height: (json['height'] as num?)?.toDouble(),
          caption: json['caption'] as String?,
        );
      case 'code':
        return CodeBlock(
          text: (json['text'] as String?) ?? '',
          language: json['language'] as String?,
        );
      case 'list':
        return ListBlock(
          ordered: json['ordered'] == true,
          items: (json['items'] as List<Object?>? ?? const <Object?>[])
              .map((Object? item) => '$item')
              .toList(),
        );
      case 'divider':
        return const DividerBlock();
      case 'paragraph':
      default:
        return ParagraphBlock(_decodeSpans(json['spans']));
    }
  }

  static List<ContentSpan> _decodeSpans(Object? raw) {
    if (raw is! List<Object?>) return const <ContentSpan>[];
    return raw
        .whereType<Map<dynamic, dynamic>>()
        .map((Map<dynamic, dynamic> item) =>
            ContentSpan.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }
}

class ParagraphBlock extends ContentBlock {
  const ParagraphBlock(this.spans);

  final List<ContentSpan> spans;

  @override
  String get type => 'paragraph';

  @override
  Map<String, Object?> toJson() => <String, Object?>{
        'type': type,
        'spans': spans.map((ContentSpan span) => span.toJson()).toList(),
      };
}

class HeadingBlock extends ContentBlock {
  const HeadingBlock({required this.text, this.level = 2});

  final String text;
  final int level;

  @override
  String get type => 'heading';

  @override
  Map<String, Object?> toJson() => <String, Object?>{
        'type': type,
        'level': level,
        'text': text,
      };
}

class QuoteBlock extends ContentBlock {
  const QuoteBlock({required this.spans});

  final List<ContentSpan> spans;

  @override
  String get type => 'quote';

  @override
  Map<String, Object?> toJson() => <String, Object?>{
        'type': type,
        'spans': spans.map((ContentSpan span) => span.toJson()).toList(),
      };
}

class ImageBlock extends ContentBlock {
  const ImageBlock({
    required this.url,
    this.width,
    this.height,
    this.caption,
  });

  final String url;
  final double? width;
  final double? height;
  final String? caption;

  @override
  String get type => 'image';

  @override
  Map<String, Object?> toJson() => <String, Object?>{
        'type': type,
        'url': url,
        if (width != null) 'width': width,
        if (height != null) 'height': height,
        if (caption != null && caption!.isNotEmpty) 'caption': caption,
      };
}

class CodeBlock extends ContentBlock {
  const CodeBlock({required this.text, this.language});

  final String text;
  final String? language;

  @override
  String get type => 'code';

  @override
  Map<String, Object?> toJson() => <String, Object?>{
        'type': type,
        'text': text,
        if (language != null && language!.isNotEmpty) 'language': language,
      };
}

class ListBlock extends ContentBlock {
  const ListBlock({required this.items, this.ordered = false});

  final List<String> items;
  final bool ordered;

  @override
  String get type => 'list';

  @override
  Map<String, Object?> toJson() => <String, Object?>{
        'type': type,
        'ordered': ordered,
        'items': items,
      };
}

class DividerBlock extends ContentBlock {
  const DividerBlock();

  @override
  String get type => 'divider';

  @override
  Map<String, Object?> toJson() => <String, Object?>{'type': type};
}

/// 作者信息。
class ContentAuthor {
  const ContentAuthor({
    this.name = '',
    this.headline = '',
    this.avatarUrl,
    this.url,
  });

  final String name;
  final String headline;
  final String? avatarUrl;
  final String? url;

  bool get isEmpty => name.isEmpty && headline.isEmpty;

  Map<String, Object?> toJson() => <String, Object?>{
        'name': name,
        'headline': headline,
        if (avatarUrl != null && avatarUrl!.isNotEmpty) 'avatarUrl': avatarUrl,
        if (url != null && url!.isNotEmpty) 'url': url,
      };

  static ContentAuthor fromJson(Map<String, dynamic>? json) {
    if (json == null) return const ContentAuthor();
    return ContentAuthor(
      name: (json['name'] as String?) ?? '',
      headline: (json['headline'] as String?) ?? '',
      avatarUrl: json['avatarUrl'] as String?,
      url: json['url'] as String?,
    );
  }
}

/// 内容互动数据。
class ContentMetrics {
  const ContentMetrics({this.voteCount, this.commentCount});

  final int? voteCount;
  final int? commentCount;

  bool get isEmpty => voteCount == null && commentCount == null;

  Map<String, Object?> toJson() => <String, Object?>{
        if (voteCount != null) 'voteCount': voteCount,
        if (commentCount != null) 'commentCount': commentCount,
      };

  static ContentMetrics fromJson(Map<String, dynamic>? json) {
    if (json == null) return const ContentMetrics();
    return ContentMetrics(
      voteCount: (json['voteCount'] as num?)?.toInt(),
      commentCount: (json['commentCount'] as num?)?.toInt(),
    );
  }
}

/// 一条平台内容的完整阅读文档。
class ContentDocument {
  const ContentDocument({
    required this.platform,
    required this.contentType,
    required this.title,
    this.author = const ContentAuthor(),
    this.metrics = const ContentMetrics(),
    this.blocks = const <ContentBlock>[],
    this.sourceUrl = '',
    this.publishedAt,
    this.updatedAt,
    this.contentStatus = 'full',
    this.fetchedAt,
  });

  final String platform;

  /// answer / article / pin / link
  final String contentType;
  final String title;
  final ContentAuthor author;
  final ContentMetrics metrics;
  final List<ContentBlock> blocks;
  final String sourceUrl;
  final String? publishedAt;
  final String? updatedAt;

  /// full = 已抓取正文；summary_only = 只有摘要兜底。
  final String contentStatus;

  /// 缓存写入时间（ISO 8601）。
  final String? fetchedAt;

  bool get isSummaryOnly => contentStatus == 'summary_only';

  int get readMinutes {
    final int chars = blocks.fold<int>(0, (int sum, ContentBlock block) {
      if (block is ParagraphBlock) {
        return sum +
            block.spans.fold<int>(
                0, (int s, ContentSpan span) => s + span.text.length);
      }
      if (block is QuoteBlock) {
        return sum +
            block.spans.fold<int>(
                0, (int s, ContentSpan span) => s + span.text.length);
      }
      if (block is HeadingBlock) return sum + block.text.length;
      if (block is CodeBlock) return sum + block.text.length;
      if (block is ListBlock) {
        return sum + block.items.fold<int>(0, (int s, String item) => s + item.length);
      }
      return sum;
    });
    return chars <= 0 ? 1 : (chars / 400).ceil();
  }

  ContentDocument copyWith({
    String? fetchedAt,
    String? contentStatus,
  }) =>
      ContentDocument(
        platform: platform,
        contentType: contentType,
        title: title,
        author: author,
        metrics: metrics,
        blocks: blocks,
        sourceUrl: sourceUrl,
        publishedAt: publishedAt,
        updatedAt: updatedAt,
        contentStatus: contentStatus ?? this.contentStatus,
        fetchedAt: fetchedAt ?? this.fetchedAt,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'platform': platform,
        'contentType': contentType,
        'title': title,
        'author': author.toJson(),
        'metrics': metrics.toJson(),
        'blocks': blocks.map((ContentBlock block) => block.toJson()).toList(),
        'sourceUrl': sourceUrl,
        if (publishedAt != null) 'publishedAt': publishedAt,
        if (updatedAt != null) 'updatedAt': updatedAt,
        'contentStatus': contentStatus,
        if (fetchedAt != null) 'fetchedAt': fetchedAt,
      };

  static ContentDocument fromJson(Map<String, dynamic> json) {
    final List<ContentBlock> blocks = <ContentBlock>[];
    final Object? rawBlocks = json['blocks'];
    if (rawBlocks is List<Object?>) {
      for (final Object? raw in rawBlocks) {
        if (raw is Map) {
          blocks.add(
            ContentBlock.fromJson(Map<String, dynamic>.from(raw)),
          );
        }
      }
    }
    return ContentDocument(
      platform: (json['platform'] as String?) ?? '',
      contentType: (json['contentType'] as String?) ?? 'link',
      title: (json['title'] as String?) ?? '',
      author: ContentAuthor.fromJson(
        json['author'] is Map
            ? Map<String, dynamic>.from(json['author'] as Map)
            : null,
      ),
      metrics: ContentMetrics.fromJson(
        json['metrics'] is Map
            ? Map<String, dynamic>.from(json['metrics'] as Map)
            : null,
      ),
      blocks: blocks,
      sourceUrl: (json['sourceUrl'] as String?) ?? '',
      publishedAt: json['publishedAt'] as String?,
      updatedAt: json['updatedAt'] as String?,
      contentStatus: (json['contentStatus'] as String?) ?? 'full',
      fetchedAt: json['fetchedAt'] as String?,
    );
  }
}
