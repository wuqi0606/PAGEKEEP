/// 内容正文缓存：列表同步保持轻量，正文按需抓取后落到 `item_content` 表。
library;

import 'dart:convert';

import 'package:drift/drift.dart';

import '../data/db/database.dart';
import 'document.dart';

abstract class ContentCache {
  Future<ContentDocument?> read(String itemId);

  Future<void> write(String itemId, ContentDocument document);

  Future<void> delete(String itemId);
}

class SqliteContentCache implements ContentCache {
  SqliteContentCache(this.db);

  final AppDatabase db;

  @override
  Future<ContentDocument?> read(String itemId) async {
    final ItemContentRow? row = await (db.select(db.itemContents)
          ..where((ItemContents t) => t.itemId.equals(itemId))
          ..limit(1))
        .getSingleOrNull();
    if (row == null) return null;
    final String raw = row.payloadJson;
    if (raw.isEmpty) return null;
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final ContentDocument doc = ContentDocument.fromJson(
        Map<String, dynamic>.from(decoded),
      );
      return doc.copyWith(fetchedAt: doc.fetchedAt ?? row.fetchedAt);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String itemId, ContentDocument document) async {
    final String fetchedAt =
        document.fetchedAt ?? DateTime.now().toUtc().toIso8601String();
    final ContentDocument stored = document.copyWith(fetchedAt: fetchedAt);
    await db.into(db.itemContents).insert(
          ItemContentsCompanion(
            itemId: Value<String>(itemId),
            platform: Value<String>(stored.platform),
            contentType: Value<String>(stored.contentType),
            title: Value<String?>(stored.title),
            payloadJson: Value<String>(jsonEncode(stored.toJson())),
            fetchedAt: Value<String>(fetchedAt),
            contentStatus: Value<String>(stored.contentStatus),
          ),
          mode: InsertMode.replace,
        );
  }

  @override
  Future<void> delete(String itemId) async {
    await (db.delete(db.itemContents)
          ..where((ItemContents t) => t.itemId.equals(itemId)))
        .go();
  }
}

/// 测试与无数据库场景用的内存缓存。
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
