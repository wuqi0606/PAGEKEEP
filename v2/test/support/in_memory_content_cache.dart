import 'package:bookmarkhub_android/domain/content/content_cache.dart';
import 'package:bookmarkhub_android/domain/content/content_document.dart';

class InMemoryContentCache implements ContentCache {
  final Map<String, ContentDocument> _store = <String, ContentDocument>{};

  @override
  Future<ContentDocument?> read(String itemId) async => _store[itemId];

  @override
  Future<void> write(String itemId, ContentDocument document) async {
    _store[itemId] = document;
  }

  @override
  Future<void> delete(String itemId) async {
    _store.remove(itemId);
  }
}
