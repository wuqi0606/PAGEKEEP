/// 内容正文缓存：列表同步保持轻量，正文按需抓取后落到 `item_content` 表。
library;

import 'dart:convert';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'document.dart';

/// 创建正文缓存表（schema v8）。
Future<void> createItemContentTable(Database db) async {
  await db.execute('''
    CREATE TABLE IF NOT EXISTS item_content (
      item_id TEXT PRIMARY KEY,
      platform TEXT NOT NULL,
      content_type TEXT NOT NULL,
      title TEXT,
      payload_json TEXT NOT NULL,
      fetched_at TEXT NOT NULL,
      content_status TEXT NOT NULL
    )
  ''');
}

abstract class ContentCache {
  Future<ContentDocument?> read(String itemId);

  Future<void> write(String itemId, ContentDocument document);

  Future<void> delete(String itemId);
}

class SqliteContentCache implements ContentCache {
  SqliteContentCache(this.db);

  final Database db;

  @override
  Future<ContentDocument?> read(String itemId) async {
    final List<Map<String, Object?>> rows = await db.query(
      'item_content',
      where: 'item_id = ?',
      whereArgs: <Object?>[itemId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final Object? raw = rows.first['payload_json'];
    if (raw is! String || raw.isEmpty) return null;
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final ContentDocument doc = ContentDocument.fromJson(
        Map<String, dynamic>.from(decoded),
      );
      return doc.copyWith(
        fetchedAt: doc.fetchedAt ?? rows.first['fetched_at'] as String?,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String itemId, ContentDocument document) async {
    final String fetchedAt =
        document.fetchedAt ?? DateTime.now().toUtc().toIso8601String();
    final ContentDocument stored = document.copyWith(fetchedAt: fetchedAt);
    await db.insert(
      'item_content',
      <String, Object?>{
        'item_id': itemId,
        'platform': stored.platform,
        'content_type': stored.contentType,
        'title': stored.title,
        'payload_json': jsonEncode(stored.toJson()),
        'fetched_at': fetchedAt,
        'content_status': stored.contentStatus,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> delete(String itemId) async {
    await db.delete('item_content', where: 'item_id = ?', whereArgs: <Object?>[itemId]);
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