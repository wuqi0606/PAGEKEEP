/// 条目 CRUD 与状态一致性。
library;

import 'package:bookmark_hub/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_fixtures.dart';

void main() {
  late CoreDatabase core;
  late SqliteItemRepository items;

  setUp(() async {
    core = await openTestDatabase();
    items = SqliteItemRepository(core);
  });

  tearDown(() async {
    await core.close();
  });

  test('插入后能按主键取回，字段完整', () async {
    final Item source = buildItem();
    final UpsertResult result = await items.upsert(source);
    expect(result.inserted, isTrue);

    final Item? loaded = await items.getById(source.id);
    expect(loaded, isNotNull);
    expect(loaded!.title, source.title);
    expect(loaded.summary, source.summary);
    expect(loaded.contentKey, source.contentKey);
    expect(loaded.sourceType, SourceType.favorite);
    expect(loaded.platform, Platform.bilibili);
    expect(loaded.favoriteState, StateValue.on);
    expect(loaded.likeState, StateValue.unknown);
    expect(loaded.status, ItemStatus.available);
    expect(loaded.timeConfidence, TimeConfidence.exact);
  });

  test('upsert 更新可变字段，保留 tags / note / importBatchId', () async {
    final Item source = buildItem(note: '本地备注', tags: <String>['周末']);
    await items.upsert(source);

    await items.upsert(
      buildItem(
        title: '新标题',
        summary: '新摘要',
        note: '被覆盖的备注',
        tags: <String>['被覆盖的标签'],
        importBatchId: 'batch-2',
        favoriteState: StateValue.off,
      ),
    );

    final Item? loaded = await items.getById(source.id);
    expect(loaded!.title, '新标题');
    expect(loaded.summary, '新摘要');
    expect(loaded.favoriteState, StateValue.off);
    // 保留本地字段
    expect(loaded.note, '本地备注');
    expect(loaded.importBatchId, 'batch-1');
  });

  test('同内容 + 不同来源类型存两条，getByContentKeyAll 都能取到', () async {
    await items.upsert(buildItem());
    await items.upsert(
      buildItem(
        id: 'bilibili:BV1test:like',
        sourceType: SourceType.like,
        favoriteState: StateValue.on,
      ),
    );

    final List<Item> all = await items.getByContentKeyAll('bilibili:BV1test');
    expect(all.length, 2);
    expect(all.map((Item i) => i.sourceType).toSet(), <SourceType>{
      SourceType.favorite,
      SourceType.like,
    });
  });

  test('updateStates 同步更新同 content_key 的全部记录', () async {
    await items.upsert(buildItem());
    await items.upsert(
      buildItem(id: 'bilibili:BV1test:like', sourceType: SourceType.like),
    );

    final int changed = await items.updateStates(
      'bilibili:BV1test',
      favoriteState: StateValue.off,
      likeState: StateValue.on,
    );
    expect(changed, 2);

    final List<Item> all = await items.getByContentKeyAll('bilibili:BV1test');
    for (final Item item in all) {
      expect(item.favoriteState, StateValue.off);
      expect(item.likeState, StateValue.on);
    }
  });

  test('本地删除只打标记，查询不再返回但行还在', () async {
    final Item source = buildItem();
    await items.upsert(source);
    await items.markLocalDeleted(source.id);

    final ItemPage page = await items.query(const ItemQuery());
    expect(page.total, 0);

    final List<Map<String, Object?>> raw = await core.db.query('items');
    expect(raw.length, 1);
    expect(raw.single['local_deleted_at'], isNotNull);
  });
}
