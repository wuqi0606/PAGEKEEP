/// 集合仓储测试（#70）：建/改/删、加入/移出、顺序、级联清理、边界。
library;

import 'package:bookmark_hub/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_fixtures.dart';

void main() {
  late CoreDatabase core;
  late SqliteItemRepository items;
  late SqliteCollectionRepository collections;

  setUp(() async {
    core = await openTestDatabase();
    items = SqliteItemRepository(core);
    collections = SqliteCollectionRepository(core, items);
  });

  tearDown(() async {
    await core.close();
  });

  Future<Item> insertItem(String suffix, {String? title}) async {
    final Item item = buildItem(
      id: 'bilibili:BV$suffix:favorite',
      contentKey: 'bilibili:BV$suffix',
      title: title ?? '条目$suffix',
    );
    await items.upsert(item);
    return item;
  }

  Future<int> scalarCount(String sql, [List<Object?>? args]) async {
    final List<Map<String, Object?>> rows = await core.db.rawQuery(sql, args);
    return (rows.first.values.first as int?) ?? 0;
  }

  test('建集合：字段落库，默认 sort_order 依次追加', () async {
    final Collection first = await collections.create(
      name: '  露营装备  ',
      description: '装备与营地笔记',
      coverItemId: 'bilibili:BV1:favorite',
    );
    final Collection second = await collections.create(name: '菜谱');

    expect(first.name, '露营装备', reason: '名称应去掉首尾空白');
    expect(first.description, '装备与营地笔记');
    expect(first.coverItemId, 'bilibili:BV1:favorite');
    expect(first.sortOrder, 0);
    expect(second.sortOrder, 1, reason: '不传 sort_order 时追加到末尾');

    final List<Collection> listed = await collections.list();
    expect(listed.map((Collection c) => c.name), <String>['露营装备', '菜谱']);
    final Collection? loaded = await collections.getById(first.id);
    expect(loaded!.name, '露营装备');
  });

  test('集合名唯一且大小写不敏感：撞名抛冲突，自身同名幂等', () async {
    await collections.create(name: 'CAMP');
    await expectLater(
      collections.create(name: 'camp'),
      throwsA(isA<CollectionNameConflictException>()),
    );

    final Collection other = await collections.create(name: '菜谱');
    final Collection camp = (await collections.list()).first;
    await expectLater(
      collections.rename(other.id, 'camp'),
      throwsA(isA<CollectionNameConflictException>()),
    );
    // 用当前名改名：幂等成功，不抛错。
    final Collection same = await collections.rename(other.id, '菜谱');
    expect(same.name, '菜谱');
    // 只改大小写不被自己占用：允许改名成 CAMP 的大写形式。
    final Collection upper = await collections.rename(camp.id, 'Camp');
    expect(upper.name, 'Camp');
  });

  test('改名与改描述：名称/描述更新、updatedAt 前进，其他字段保持', () async {
    final Collection created = await collections.create(
      name: '旧名',
      description: '旧描述',
    );
    await Future<void>.delayed(const Duration(milliseconds: 10));
    final Collection renamed = await collections.rename(created.id, '新名');
    expect(renamed.name, '新名');
    expect(renamed.description, '旧描述');
    expect(renamed.updatedAt.isAfter(created.updatedAt), isTrue);

    final Collection cleared = await collections.updateDescription(
      created.id,
      '  ',
    );
    expect(cleared.description, isNull, reason: '空白描述按清空处理');

    await expectLater(
      collections.rename('不存在', '随便'),
      throwsA(isA<CollectionNotFoundException>()),
    );
  });

  test('加入条目：按加入顺序排列，重复加入幂等', () async {
    final Item a = await insertItem('A1');
    final Item b = await insertItem('B1');
    final Collection collection = await collections.create(name: '稍后再看');

    await collections.addItem(collection.id, a.id);
    await collections.addItem(collection.id, b.id);
    await collections.addItem(collection.id, a.id); // 重复加入：幂等

    final List<Item> listed = await collections.listItems(collection.id);
    expect(listed.map((Item i) => i.id), <String>[a.id, b.id]);
    expect(await collections.countItems(collection.id), 2);
    expect(
      await scalarCount(
        'SELECT COUNT(*) FROM item_collections WHERE collection_id = ?',
        <Object?>[collection.id],
      ),
      2,
    );
  });

  test('listItems 过滤已删除本地条目，limit/offset 生效', () async {
    final Item a = await insertItem('A2');
    final Item b = await insertItem('B2');
    final Item c = await insertItem('C2');
    final Collection collection = await collections.create(name: '合集');
    for (final Item item in <Item>[a, b, c]) {
      await collections.addItem(collection.id, item.id);
    }
    await items.deleteLocal(b.id);

    final List<Item> all = await collections.listItems(collection.id);
    expect(all.map((Item i) => i.id), <String>[a.id, c.id]);
    final List<Item> page = await collections.listItems(
      collection.id,
      limit: 1,
      offset: 1,
    );
    expect(page.map((Item i) => i.id), <String>[c.id]);
  });

  test('移出条目：只影响指定集合', () async {
    final Item item = await insertItem('A3');
    final Collection first = await collections.create(name: '集合一');
    final Collection second = await collections.create(name: '集合二');
    await collections.addItem(first.id, item.id);
    await collections.addItem(second.id, item.id);

    await collections.removeItem(first.id, item.id);
    expect(await collections.listItems(first.id), isEmpty);
    expect((await collections.listItems(second.id)).single.id, item.id);
    // 重复移出是幂等成功。
    await collections.removeItem(first.id, item.id);
  });

  test('删除集合：级联清理关联行，条目本身保留', () async {
    final Item a = await insertItem('A4');
    final Item b = await insertItem('B4');
    final Collection collection = await collections.create(name: '待删集合');
    await collections.addItem(collection.id, a.id);
    await collections.addItem(collection.id, b.id);

    await collections.delete(collection.id);

    expect(await collections.getById(collection.id), isNull);
    expect(
      await scalarCount(
        'SELECT COUNT(*) FROM item_collections WHERE collection_id = ?',
        <Object?>[collection.id],
      ),
      0,
    );
    expect((await items.getById(a.id))!.title, '条目A4');
    expect((await items.getById(b.id))!.title, '条目B4');
    // 删除不存在的集合：幂等成功。
    await collections.delete(collection.id);
  });

  test('不存在的集合/条目：加入抛对应异常', () async {
    final Item item = await insertItem('A5');
    await expectLater(
      collections.addItem('missing', item.id),
      throwsA(isA<CollectionNotFoundException>()),
    );
    final Collection collection = await collections.create(name: '集合');
    await expectLater(
      collections.addItem(collection.id, 'missing'),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('删除本地同时清理集合关联', () async {
    final Item item = await insertItem('A6');
    final Collection collection = await collections.create(name: '关联集合');
    await collections.addItem(collection.id, item.id);

    await items.deleteLocal(item.id);

    expect(await collections.listItems(collection.id), isEmpty);
    expect(
      await scalarCount(
        'SELECT COUNT(*) FROM item_collections WHERE item_id = ?',
        <Object?>[item.id],
      ),
      0,
    );
  });

  test('设置封面引用；不存在的集合改描述抛异常', () async {
    final Collection collection = await collections.create(name: '封面集');
    final Collection covered = await collections.setCoverItem(
      collection.id,
      'item-cover',
    );
    expect(covered.coverItemId, 'item-cover');
    await expectLater(
      collections.updateDescription('missing', '描述'),
      throwsA(isA<CollectionNotFoundException>()),
    );
  });
}
