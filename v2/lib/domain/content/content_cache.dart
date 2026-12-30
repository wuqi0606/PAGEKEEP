/// 内容正文缓存：列表同步保持轻量，正文按需抓取后落到 `item_content` 表。
library;


import 'package:bookmarkhub_android/domain/content/content_document.dart';

abstract class ContentCache {
  Future<ContentDocument?> read(String itemId);

  Future<void> write(String itemId, ContentDocument document);

  Future<void> delete(String itemId);
}
