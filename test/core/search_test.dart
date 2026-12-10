/// 搜索查询：标题 / 摘要 / 备注 / 标签过滤，以及分页与排序。
library;

import 'package:bookmark_hub/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_fixtures.dart';

void main() {
  late CoreDatabase core;
  late SqliteItemRepository items;
  late SqliteTagRepository tags;

  setUp(() async {
    core = await openTestDatabase();
    items = SqliteItemRepository(core);
    tags = SqliteTagRepository(core, items);

    await items.upsert(buildItem(title: '露营装备清单', summary: '帐篷与睡袋'));
    await items.upsert(
      buildItem(
        id: 'bilibili:BV2test:favorite',
        contentKey: 'bilibili:BV2test',
        title: '周末徒步路线',
        note: '这条路线适合看日出',
      ),
    );
    await items.upsert(
      buildItem(
        id: 'zhihu:answer-1:favorite',
        contentKey: 'zhihu:answer-1',
        title: '如何挑选登山鞋',
        platform: Platform.zhihu,
      ),
    );
  });

  tearDown(() async {
    await core.close();
  });

  test('按标题关键词搜索', () async {
    final ItemPage page = await items.query(const ItemQuery(keyword: '露营'));
    expect(page.total, 1);
    expect(page.items.single.title, '露营装备清单');
  });

  test('按备注关键词搜索', () async {
    final ItemPage page = await items.query(const ItemQuery(keyword: '日出'));
    expect(page.total, 1);
    expect(page.items.single.contentKey, 'bilibili:BV2test');
  });

  test('按标签过滤（多标签 AND）', () async {
    await tags.attach('bilibili:BV1test:favorite', '户外');
    await tags.attach('bilibili:BV1test:favorite', '露营');
    await tags.attach('bilibili:BV2test:favorite', '户外');

    final ItemPage byOne = await items.query(
      const ItemQuery(tagNames: <String>['户外']),
    );
    expect(byOne.total, 2);

    final ItemPage byTwo = await items.query(
      const ItemQuery(tagNames: <String>['户外', '露营']),
    );
    expect(byTwo.total, 1);
    expect(byTwo.items.single.contentKey, 'bilibili:BV1test');
  });

  test('关键词也能命中标签名（tags_text 聚合）', () async {
    await tags.attach('bilibili:BV1test:favorite', '露营');
    final ItemPage page = await items.query(const ItemQuery(keyword: '露营'));
    expect(page.total, 1);
  });

  test('按平台 / 来源 / 状态过滤', () async {
    final ItemPage zhihu = await items.query(
      const ItemQuery(platforms: <Platform>[Platform.zhihu]),
    );
    expect(zhihu.total, 1);
    expect(zhihu.items.single.contentKey, 'zhihu:answer-1');

    final ItemPage onlyFavorites = await items.query(
      const ItemQuery(sourceTypes: <SourceType>[SourceType.favorite]),
    );
    expect(onlyFavorites.total, 3);

    final ItemPage gone = await items.query(
      const ItemQuery(status: ItemStatus.gone),
    );
    expect(gone.total, 0);
  });

  test('分页返回 total 与当前页条数', () async {
    final ItemPage firstPage = await items.query(
      const ItemQuery(limit: 2, offset: 0),
    );
    expect(firstPage.total, 3);
    expect(firstPage.items.length, 2);

    final ItemPage secondPage = await items.query(
      const ItemQuery(limit: 2, offset: 2),
    );
    expect(secondPage.total, 3);
    expect(secondPage.items.length, 1);
  });

  test('按标题升序排序', () async {
    final ItemPage page = await items.query(
      const ItemQuery(orderBy: ItemOrder.titleAsc),
    );
    final List<String> titles = page.items.map((Item i) => i.title).toList();
    final List<String> sorted = List<String>.of(titles)
      ..sort((String a, String b) => a.compareTo(b));
    expect(titles, sorted);
  });
}
