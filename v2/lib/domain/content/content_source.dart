/// 正文内容源抽象：平台内容抓取与离线缓存共用一套接口。
library;

import 'package:bookmarkhub_android/domain/content/content_document.dart';

/// 正文抓取失败的统一分类，供阅读页按类别给出提示与重试入口。
enum ContentFailureKind { authRequired, riskControl, network, empty }

class ContentException implements Exception {
  const ContentException(this.kind, [this.cause]);

  final ContentFailureKind kind;
  final Object? cause;

  @override
  String toString() => 'ContentException($kind, $cause)';
}

/// 打开详情页所需的最小定位信息。
class ContentTarget {
  const ContentTarget({
    required this.itemId,
    required this.nativeId,
    this.contentType = '',
    this.questionId,
    this.sourceUrl = '',
    this.fallbackTitle = '',
    this.fallbackAuthor = '',
    this.fallbackSummary = '',
  });

  final String itemId;
  final String nativeId;
  final String contentType;
  final String? questionId;
  final String sourceUrl;
  final String fallbackTitle;
  final String fallbackAuthor;
  final String fallbackSummary;
}

/// 阅读页依赖的内容源：按 itemId 读缓存，按 target 抓取最新正文。
abstract class ContentSource {
  Future<ContentDocument?> cached(String itemId);

  Future<ContentDocument> fetch(ContentTarget target);
}
