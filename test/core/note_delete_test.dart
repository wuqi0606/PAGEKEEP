/// #61 数据层补齐：条目备注更新与删除本地接口的测试。
library;

import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/write/write.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_fixtures.dart';

/// 计数假写执行器：证明删除本地不触发任何平台写请求。
class _CountingWriteExecutor implements WriteExecutor {
  int calls = 0;

  @override
  Future<WriteExecutionResult> execute(WriteAction action, Item item) async {
    calls++;
    return const WriteExecutionResult.succeeded();
  }
}

void main() {
  late CoreDatabase core;
  late SqliteItemRepository items;
  late SqliteTagRepository tags;
  late SqliteWriteJobRepository jobs;

  setUp(() async {
    core = await openTestDatabase();
    items = SqliteItemRepository(core);
    tags = SqliteTagRepository(core, items);
    jobs = SqliteWriteJobRepository(core);
  });

  tearDown(() async {
    await core.close();
  });

  Future<Item> seed() async {
    final Item item = buildItem();
    await items.upsert(item);
    return item;
  }

  WriteJob buildJob(String id, Item item) {
    return WriteJob(
      id: id,
      itemId: item.id,
      contentKey: item.contentKey,
      action: WriteAction.favoriteOff,
      platform: item.platform,
      status: WriteJobStatus.pending,
      startedAt: DateTime.utc(2026, 12, 7, 4),
    );
  }

  test('updateNote 写入备注，不动收藏/点赞状态与标签', () async {
    final Item item = await seed();
    await tags.attach(item.id, '露营');

    final NoteUpdateResult result = await items.updateNote(item.id, '周末去露营');
    expect(result.status, NoteUpdateStatus.updated);
    expect(result.storedNote, '周末去露营');

    final Item? loaded = await items.getById(item.id);
    expect(loaded!.note, '周末去露营');
    expect(loaded.favoriteState, StateValue.on);
    expect(loaded.likeState, StateValue.unknown);
    expect(loaded.tags, <String>['露营']);
  });

  test('updateNote 空串 / 全空白 / null 都清空备注', () async {
    final Item item = await seed();

    await items.updateNote(item.id, '先写一段');
    await items.updateNote(item.id, '   ');
    expect((await items.getById(item.id))!.note, isNull);

    await items.updateNote(item.id, '再写一段');
    await items.updateNote(item.id, '');
    expect((await items.getById(item.id))!.note, isNull);

    await items.updateNote(item.id, '又写一段');
    await items.updateNote(item.id, null);
    expect((await items.getById(item.id))!.note, isNull);
  });

  test('updateNote 上限 2000：2000 成功、2001 拒绝且不改原值', () async {
    final Item item = await seed();
    await items.updateNote(item.id, '原有备注');

    final String maxNote = 'a' * kMaxNoteLength;
    expect(
      (await items.updateNote(item.id, maxNote)).status,
      NoteUpdateStatus.updated,
    );
    expect(
      (await items.updateNote(item.id, 'a' * (kMaxNoteLength + 1))).status,
      NoteUpdateStatus.tooLong,
    );
    expect((await items.getById(item.id))!.note, maxNote);
  });

  test('updateNote 条目不存在返回 itemNotFound', () async {
    final NoteUpdateResult result = await items.updateNote('no-such-item', 'x');
    expect(result.status, NoteUpdateStatus.itemNotFound);
    expect(result.isUpdated, isFalse);
  });

  test('updateNote 已删除本地后返回 itemNotFound', () async {
    final Item item = await seed();
    await items.deleteLocal(item.id);

    final NoteUpdateResult result = await items.updateNote(item.id, '晚到的备注');
    expect(result.status, NoteUpdateStatus.itemNotFound);
  });

  test('deleteLocal 软删并清理标签关系、写任务与 tags_text', () async {
    final Item item = await seed();
    await tags.attach(item.id, '待清理');
    await jobs.create(buildJob('job-1', item));

    final LocalDeleteResult result = await items.deleteLocal(item.id);
    expect(result.status, LocalDeleteStatus.deleted);
    expect(result.isSuccess, isTrue);

    final List<Map<String, Object?>> rows = await core.db.query('items');
    expect(rows.single['local_deleted_at'], isNotNull);
    expect(rows.single['tags_text'], '');
    expect((await core.db.query('item_tags')).length, 0);
    expect((await core.db.query('write_jobs')).length, 0);

    final ItemPage page = await items.query(const ItemQuery());
    expect(page.total, 0);
  });

  test('deleteLocal 重复删除幂等返回 alreadyDeleted', () async {
    final Item item = await seed();
    await items.deleteLocal(item.id);

    final LocalDeleteResult second = await items.deleteLocal(item.id);
    expect(second.status, LocalDeleteStatus.alreadyDeleted);
    expect(second.isSuccess, isTrue);
  });

  test('deleteLocal 不存在返回 itemNotFound', () async {
    final LocalDeleteResult result = await items.deleteLocal('no-such-item');
    expect(result.status, LocalDeleteStatus.itemNotFound);
    expect(result.isSuccess, isFalse);
  });

  test('deleteLocal 只删指定条目，不影响其他条目', () async {
    final Item a = await seed();
    final Item b = buildItem(
      id: 'bilibili:BV2b:favorite',
      contentKey: 'bilibili:BV2b',
    );
    await items.upsert(b);
    await tags.attach(a.id, 'A的标签');
    await tags.attach(b.id, 'B的标签');
    await jobs.create(buildJob('job-a', a));
    await jobs.create(buildJob('job-b', b));

    await items.deleteLocal(a.id);

    final ItemPage page = await items.query(const ItemQuery());
    expect(page.items.map((Item i) => i.id), <String>[b.id]);
    expect((await items.getById(b.id))!.tags, <String>['B的标签']);
    expect((await core.db.query('write_jobs')).length, 1);
    expect((await core.db.query('item_tags')).length, 1);
  });

  test('deleteLocal 不触发平台写请求（假写器新增调用为 0）', () async {
    final Item item = await seed();
    final _CountingWriteExecutor counter = _CountingWriteExecutor();
    final WriteRouter router = WriteRouter(
      items: items,
      jobs: jobs,
      policyGate: const AllWritePolicyGate(),
      executors: <Platform, WriteExecutor>{Platform.bilibili: counter},
    );

    // 对照组：经写路由执行一次收藏关闭，确认假写器确实会被调用。
    final WriteRouteResult routed = await router.route(
      WriteAction.favoriteOff,
      item,
    );
    expect(routed.status, WriteRouteStatus.succeeded);
    expect(counter.calls, 1);

    final LocalDeleteResult result = await items.deleteLocal(item.id);
    expect(result.status, LocalDeleteStatus.deleted);
    expect(counter.calls, 1, reason: '删除本地不得新增任何平台写调用');
    expect((await core.db.query('write_jobs')).length, 0);
  });
}
