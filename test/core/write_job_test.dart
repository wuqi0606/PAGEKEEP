/// 写任务状态机：pending → succeeded / failed / unknown。
library;

import 'package:bookmark_hub/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_fixtures.dart';

void main() {
  late CoreDatabase core;
  late SqliteItemRepository items;
  late SqliteWriteJobRepository jobs;

  setUp(() async {
    core = await CoreDatabase.openInMemory();
    items = SqliteItemRepository(core);
    jobs = SqliteWriteJobRepository(core);
    await items.upsert(buildItem());
  });

  tearDown(() async {
    await core.close();
  });

  WriteJob buildJob({
    String id = 'w-1',
    WriteJobStatus status = WriteJobStatus.pending,
  }) {
    return WriteJob(
      id: id,
      itemId: 'bilibili:BV1test:favorite',
      contentKey: 'bilibili:BV1test',
      action: WriteAction.favoriteOn,
      platform: Platform.bilibili,
      status: status,
      startedAt: DateTime.utc(2026, 12, 7, 4),
    );
  }

  test('创建后可按条目取到最近一条', () async {
    await jobs.create(buildJob());
    final WriteJob? latest = await jobs.latestForItem(
      'bilibili:BV1test:favorite',
    );
    expect(latest, isNotNull);
    expect(latest!.status, WriteJobStatus.pending);
    expect(latest.action, WriteAction.favoriteOn);
    expect(latest.platform, Platform.bilibili);
    expect(latest.attempt, 1);
  });

  test('finish 后状态与错误码落库', () async {
    await jobs.create(buildJob());
    await jobs.finish('w-1', WriteJobStatus.failed, errorCode: '-101');
    final WriteJob? latest = await jobs.latestForItem(
      'bilibili:BV1test:favorite',
    );
    expect(latest!.status, WriteJobStatus.failed);
    expect(latest.errorCode, '-101');
    expect(latest.finishedAt, isNotNull);
  });

  test('unknown 出现在待处理列表里，succeeded 不出现', () async {
    await jobs.create(buildJob(id: 'w-1'));
    await jobs.create(buildJob(id: 'w-2'));
    await jobs.finish('w-1', WriteJobStatus.unknown);
    await jobs.finish('w-2', WriteJobStatus.succeeded);

    final List<WriteJob> pending = await jobs.pendingOrUnknown();
    expect(pending.length, 1);
    expect(pending.single.id, 'w-1');
    expect(pending.single.status, WriteJobStatus.unknown);
  });

  test('latestForItem 取 started_at 最新的一条', () async {
    await jobs.create(buildJob(id: 'w-1'));
    await jobs.create(
      WriteJob(
        id: 'w-2',
        itemId: 'bilibili:BV1test:favorite',
        contentKey: 'bilibili:BV1test',
        action: WriteAction.likeOn,
        platform: Platform.bilibili,
        status: WriteJobStatus.pending,
        startedAt: DateTime.utc(2026, 12, 7, 5),
      ),
    );
    final WriteJob? latest = await jobs.latestForItem(
      'bilibili:BV1test:favorite',
    );
    expect(latest!.id, 'w-2');
    expect(latest.action, WriteAction.likeOn);
  });
}
