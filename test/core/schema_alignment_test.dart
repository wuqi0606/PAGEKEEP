/// schema 对齐：建表字段与 docs/item.schema.json + arch/schema-field-map.json 逐项比对。
library;

import 'dart:convert';
import 'dart:io';

import 'package:bookmark_hub/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_fixtures.dart';

void main() {
  late CoreDatabase core;

  setUp(() async {
    core = await CoreDatabase.openInMemory();
  });

  tearDown(() async {
    await core.close();
  });

  Future<Set<String>> columnsOf(String table) async {
    final List<Map<String, Object?>> rows = await core.db.rawQuery(
      'PRAGMA table_info($table)',
    );
    return rows.map((Map<String, Object?> r) => r['name']! as String).toSet();
  }

  test('docs/item.schema.json 的每个字段都能在库里找到落点', () async {
    final Map<String, Object?> schema = jsonDecode(
      File('../docs/item.schema.json').readAsStringSync(),
    ) as Map<String, Object?>;
    final Map<String, Object?> map = jsonDecode(
      File('../arch/schema-field-map.json').readAsStringSync(),
    ) as Map<String, Object?>;
    final Map<String, Object?> mapping =
        map['mapping']! as Map<String, Object?>;
    final Map<String, Object?> properties =
        schema['properties']! as Map<String, Object?>;

    expect(properties.isNotEmpty, isTrue, reason: 'schema 里应有字段');

    final Map<String, Set<String>> tableColumns = <String, Set<String>>{};
    for (final String table in <String>['items', 'item_tags', 'tags']) {
      tableColumns[table] = await columnsOf(table);
    }

    final List<String> missing = <String>[];
    for (final String field in properties.keys) {
      final Map<String, Object?>? entry =
          mapping[field] as Map<String, Object?>?;
      if (entry == null) {
        missing.add('$field（无映射）');
        continue;
      }
      final String table = entry['table']! as String;
      final String column = entry['column']! as String;
      final Set<String>? columns = tableColumns[table];
      if (columns == null || !columns.contains(column)) {
        missing.add('$field→$table.$column');
      }
    }
    expect(missing, isEmpty, reason: '未落库的字段：${missing.join('、')}');
  });

  test('items 表与 arch/schema.sql 的列一一对应', () async {
    final Set<String> actual = await columnsOf('items');
    final Set<String> expected = <String>{
      'id',
      'content_key',
      'source_type',
      'platform',
      'native_id',
      'title',
      'summary',
      'url',
      'jump_url',
      'cover_url',
      'author_name',
      'author_url',
      'collected_at',
      'time_confidence',
      'source_folder_id',
      'source_folder_name',
      'note',
      'status',
      'favorite_state',
      'like_state',
      'imported_at',
      'last_seen_at',
      'import_batch_id',
      'extra_json',
      'tags_text',
      'local_deleted_at',
    };
    expect(actual, expected);
  });

  test('FTS5 可用性（v0.1 不依赖，仅记录）', () async {
    // ignore: avoid_print
    print('ftsAvailable=${core.ftsAvailable}');
    expect(core.ftsAvailable, isA<bool>());
  });

  test('约束：同 content_key + source_type 唯一', () async {
    final SqliteItemRepository items = SqliteItemRepository(core);
    await items.upsert(buildSample());
    await items.upsert(buildSample(title: '更新后的标题'));
    final ItemPage page = await items.query(const ItemQuery());
    expect(page.total, 1);
    expect(page.items.single.title, '更新后的标题');
  });

  test('约束：非法 source_type 被 CHECK 拒绝', () async {
    expect(
      () => core.db.rawInsert(
        'INSERT INTO items (id, content_key, source_type, platform, native_id, title, '
        'url, jump_url, time_confidence, status, favorite_state, like_state, '
        'imported_at, last_seen_at, import_batch_id) VALUES '
        "('x', 'x', 'xhs', 'bilibili', 'n', 't', 'u', 'j', 'exact', 'available', "
        "'on', 'unknown', '2026-01-01T00:00:00Z', '2026-01-01T00:00:00Z', 'b')",
      ),
      throwsA(isA<Object>()),
    );
  });
}

Item buildSample({String title = '露营装备清单'}) {
  return buildItem(title: title);
}
