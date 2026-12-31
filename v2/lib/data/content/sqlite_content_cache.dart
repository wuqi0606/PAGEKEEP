import 'dart:convert';

import 'package:drift/drift.dart';

import 'package:bookmarkhub_android/data/db/database.dart';
import 'package:bookmarkhub_android/domain/content/content_cache.dart';
import 'package:bookmarkhub_android/domain/content/content_document.dart';

class SqliteContentCache implements ContentCache {
  SqliteContentCache(this.db);

  final AppDatabase db;

  @override
  Future<ContentDocument?> read(String itemId) async {
    final ItemContentRow? row =
        await (db.select(db.itemContents)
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
    await db
        .into(db.itemContents)
        .insert(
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
    await (db.delete(
      db.itemContents,
    )..where((ItemContents t) => t.itemId.equals(itemId))).go();
  }
}
