// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'content_document.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ContentSpan _$ContentSpanFromJson(Map<String, dynamic> json) => ContentSpan(
  text: json['text'] as String? ?? '',
  bold: json['bold'] == null ? false : _decodeBool(json['bold']),
  italic: json['italic'] == null ? false : _decodeBool(json['italic']),
  code: json['code'] == null ? false : _decodeBool(json['code']),
  href: json['href'] as String?,
);

Map<String, dynamic> _$ContentSpanToJson(ContentSpan instance) =>
    <String, dynamic>{
      'text': instance.text,
      'bold': instance.bold,
      'italic': instance.italic,
      'code': instance.code,
      'href': instance.href,
    };

ContentAuthor _$ContentAuthorFromJson(Map<String, dynamic> json) =>
    ContentAuthor(
      name: json['name'] as String? ?? '',
      headline: json['headline'] as String? ?? '',
      avatarUrl: json['avatarUrl'] as String?,
      url: json['url'] as String?,
    );

Map<String, dynamic> _$ContentAuthorToJson(ContentAuthor instance) =>
    <String, dynamic>{
      'name': instance.name,
      'headline': instance.headline,
      'avatarUrl': instance.avatarUrl,
      'url': instance.url,
    };

ContentMetrics _$ContentMetricsFromJson(Map<String, dynamic> json) =>
    ContentMetrics(
      voteCount: (json['voteCount'] as num?)?.toInt(),
      commentCount: (json['commentCount'] as num?)?.toInt(),
    );

Map<String, dynamic> _$ContentMetricsToJson(ContentMetrics instance) =>
    <String, dynamic>{
      'voteCount': instance.voteCount,
      'commentCount': instance.commentCount,
    };

ContentDocument _$ContentDocumentFromJson(Map<String, dynamic> json) =>
    ContentDocument(
      platform: json['platform'] as String? ?? '',
      contentType: json['contentType'] as String? ?? 'link',
      title: json['title'] as String? ?? '',
      author: json['author'] == null
          ? const ContentAuthor()
          : _decodeAuthor(json['author']),
      metrics: json['metrics'] == null
          ? const ContentMetrics()
          : _decodeMetrics(json['metrics']),
      blocks: json['blocks'] == null
          ? const <ContentBlock>[]
          : _decodeBlocks(json['blocks']),
      sourceUrl: json['sourceUrl'] as String? ?? '',
      publishedAt: json['publishedAt'] as String?,
      updatedAt: json['updatedAt'] as String?,
      contentStatus: json['contentStatus'] as String? ?? 'full',
      fetchedAt: json['fetchedAt'] as String?,
    );

Map<String, dynamic> _$ContentDocumentToJson(ContentDocument instance) =>
    <String, dynamic>{
      'platform': instance.platform,
      'contentType': instance.contentType,
      'title': instance.title,
      'author': instance.author.toJson(),
      'metrics': instance.metrics.toJson(),
      'blocks': _encodeBlocks(instance.blocks),
      'sourceUrl': instance.sourceUrl,
      'publishedAt': instance.publishedAt,
      'updatedAt': instance.updatedAt,
      'contentStatus': instance.contentStatus,
      'fetchedAt': instance.fetchedAt,
    };
