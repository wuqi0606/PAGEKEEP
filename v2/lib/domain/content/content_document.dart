/// 平台正文的统一内容模型。
///
/// 各平台适配器只负责把平台 API/HTML 转成 [ContentDocument] 与 [ContentBlock]，
/// 阅读页只认这一套模型，不直接解析平台 HTML。这样新增平台时只需要补
/// 「采集 + 解析」，不需要改动阅读器外壳。
library;

import 'package:json_annotation/json_annotation.dart';

part 'content_document.g.dart';

/// 正文中的一段内联样式片段。
@JsonSerializable()
class ContentSpan {
  const ContentSpan({
    required this.text,
    this.bold = false,
    this.italic = false,
    this.code = false,
    this.href,
  });

  factory ContentSpan.fromJson(Map<String, dynamic> json) =>
      _$ContentSpanFromJson(json);

  @JsonKey(defaultValue: '')
  final String text;

  @JsonKey(fromJson: _decodeBool)
  final bool bold;

  @JsonKey(fromJson: _decodeBool)
  final bool italic;

  @JsonKey(fromJson: _decodeBool)
  final bool code;

  final String? href;

  Map<String, Object?> toJson() {
    final Map<String, Object?> json = _$ContentSpanToJson(this);
    if (!bold) json.remove('bold');
    if (!italic) json.remove('italic');
    if (!code) json.remove('code');
    if (href == null || href!.isEmpty) json.remove('href');
    return json;
  }
}

/// 正文内容块基类。
///
/// 使用 `sealed` 约束全部变体都在本文件内定义，新增内容块时所有
/// `switch (block)` 都会在编译期要求补齐分支，避免漏掉渲染或统计。
sealed class ContentBlock {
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

final class ParagraphBlock extends ContentBlock {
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

final class HeadingBlock extends ContentBlock {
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

final class QuoteBlock extends ContentBlock {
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

final class ImageBlock extends ContentBlock {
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

final class CodeBlock extends ContentBlock {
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

final class ListBlock extends ContentBlock {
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

final class DividerBlock extends ContentBlock {
  const DividerBlock();

  @override
  String get type => 'divider';

  @override
  Map<String, Object?> toJson() => <String, Object?>{'type': type};
}

/// 作者信息。
@JsonSerializable()
class ContentAuthor {
  const ContentAuthor({
    this.name = '',
    this.headline = '',
    this.avatarUrl,
    this.url,
  });

  @JsonKey(defaultValue: '')
  final String name;

  @JsonKey(defaultValue: '')
  final String headline;

  final String? avatarUrl;

  final String? url;

  bool get isEmpty => name.isEmpty && headline.isEmpty;

  Map<String, Object?> toJson() {
    final Map<String, Object?> json = _$ContentAuthorToJson(this);
    if (avatarUrl == null || avatarUrl!.isEmpty) json.remove('avatarUrl');
    if (url == null || url!.isEmpty) json.remove('url');
    return json;
  }

  static ContentAuthor fromJson(Map<String, dynamic>? json) {
    if (json == null) return const ContentAuthor();
    return _$ContentAuthorFromJson(json);
  }
}

/// 内容互动数据。
@JsonSerializable()
class ContentMetrics {
  const ContentMetrics({this.voteCount, this.commentCount});

  final int? voteCount;

  final int? commentCount;

  bool get isEmpty => voteCount == null && commentCount == null;

  Map<String, Object?> toJson() {
    final Map<String, Object?> json = _$ContentMetricsToJson(this);
    if (voteCount == null) json.remove('voteCount');
    if (commentCount == null) json.remove('commentCount');
    return json;
  }

  static ContentMetrics fromJson(Map<String, dynamic>? json) {
    if (json == null) return const ContentMetrics();
    return _$ContentMetricsFromJson(json);
  }
}

/// 一条平台内容的完整阅读文档。
@JsonSerializable(explicitToJson: true)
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

  static ContentDocument fromJson(Map<String, dynamic> json) =>
      _$ContentDocumentFromJson(json);

  @JsonKey(defaultValue: '')
  final String platform;

  /// answer / article / pin / link
  @JsonKey(defaultValue: 'link')
  final String contentType;

  @JsonKey(defaultValue: '')
  final String title;

  @JsonKey(fromJson: _decodeAuthor)
  final ContentAuthor author;

  @JsonKey(fromJson: _decodeMetrics)
  final ContentMetrics metrics;

  @JsonKey(fromJson: _decodeBlocks, toJson: _encodeBlocks)
  final List<ContentBlock> blocks;

  @JsonKey(defaultValue: '')
  final String sourceUrl;

  final String? publishedAt;

  final String? updatedAt;

  /// full = 已抓取正文；summary_only = 只有摘要兜底。
  @JsonKey(defaultValue: 'full')
  final String contentStatus;

  /// 缓存写入时间（ISO 8601）。
  final String? fetchedAt;

  bool get isSummaryOnly => contentStatus == 'summary_only';

  int get readMinutes {
    final int chars = blocks.fold<int>(0, (int sum, ContentBlock block) {
      return switch (block) {
        ParagraphBlock(spans: final List<ContentSpan> spans) =>
          sum +
              spans.fold<int>(
                  0, (int s, ContentSpan span) => s + span.text.length),
        QuoteBlock(spans: final List<ContentSpan> spans) =>
          sum +
              spans.fold<int>(
                  0, (int s, ContentSpan span) => s + span.text.length),
        HeadingBlock(text: final String text) => sum + text.length,
        ImageBlock() => sum,
        CodeBlock(text: final String text) => sum + text.length,
        ListBlock(items: final List<String> items) =>
          sum + items.fold<int>(0, (int s, String item) => s + item.length),
        DividerBlock() => sum,
      };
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

  Map<String, Object?> toJson() {
    final Map<String, Object?> json = _$ContentDocumentToJson(this);
    if (publishedAt == null) json.remove('publishedAt');
    if (updatedAt == null) json.remove('updatedAt');
    if (fetchedAt == null) json.remove('fetchedAt');
    return json;
  }
}

bool _decodeBool(Object? raw) => raw == true;

ContentAuthor _decodeAuthor(Object? raw) => ContentAuthor.fromJson(
      raw is Map ? Map<String, dynamic>.from(raw) : null,
    );

ContentMetrics _decodeMetrics(Object? raw) => ContentMetrics.fromJson(
      raw is Map ? Map<String, dynamic>.from(raw) : null,
    );

List<ContentBlock> _decodeBlocks(Object? raw) {
  if (raw is! List<Object?>) return const <ContentBlock>[];
  final List<ContentBlock> blocks = <ContentBlock>[];
  for (final Object? item in raw) {
    if (item is Map) {
      blocks.add(ContentBlock.fromJson(Map<String, dynamic>.from(item)));
    }
  }
  return blocks;
}

List<Map<String, Object?>> _encodeBlocks(List<ContentBlock> blocks) =>
    blocks.map((ContentBlock block) => block.toJson()).toList();
