/// 写路由测试夹具：假执行器 + 内存数据层。
///
/// 数据层用 #9 的 SQLite 内存库（CoreDatabase.openInMemory），与真实仓储
/// 实现同一套表结构（write_jobs 与 arch/schema.sql 一致）——不复制 schema。
library;

import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/write/write.dart';

/// 打开干净的内存库并装配仓储。
class TestStore {
  /// 创建（每个用例独立一个库）。
  static Future<TestStore> open() async {
    final CoreDatabase db = await CoreDatabase.openInMemory();
    final TestStore store = TestStore._(
      db,
      SqliteItemRepository(db),
      SqliteWriteJobRepository(db),
    );
    return store;
  }

  TestStore._(this.database, this.items, this.jobs);

  /// 内存库句柄。
  final CoreDatabase database;

  /// 条目仓储（真实 SQLite 实现）。
  final ItemRepository items;

  /// 写任务仓储（真实 SQLite 实现）。
  final WriteJobRepository jobs;

  /// 关闭库。
  Future<void> close() => database.close();
}

/// 可编程的假执行器：按脚本依次返回结果，并记录收到的动作与条目。
class ScriptedExecutor implements WriteExecutor {
  /// 创建执行器。[script] 为空时默认返回成功。
  ScriptedExecutor({List<WriteExecutionResult>? script})
    : _script = script ?? <WriteExecutionResult>[];

  final List<WriteExecutionResult> _script;
  int _cursor = 0;

  /// 收到的 (action, itemId) 请求记录。
  final List<(WriteAction, String)> requests = <(WriteAction, String)>[];

  @override
  Future<WriteExecutionResult> execute(WriteAction action, Item item) async {
    requests.add((action, item.id));
    if (_cursor >= _script.length) {
      return const WriteExecutionResult.succeeded();
    }
    return _script[_cursor++];
  }

  /// 收到的请求次数。
  int get requestCount => requests.length;
}

/// 造一条 B站收藏条目（同 content_key 双来源：收藏 + 点赞各一条，验证全行更新）。
Future<(Item favorite, Item like)> seedFavoriteLikePair(TestStore store) async {
  final DateTime now = DateTime.utc(2026, 12, 7, 8);
  final Item favorite = Item(
    id: 'bilibili:BV1wtest:favorite',
    contentKey: 'bilibili:BV1wtest',
    sourceType: SourceType.favorite,
    platform: Platform.bilibili,
    nativeId: 'BV1wtest',
    title: '测试视频',
    url: 'https://www.bilibili.com/video/BV1wtest',
    jumpUrl: 'bilibili://video/BV1wtest',
    collectedAt: now,
    timeConfidence: TimeConfidence.exact,
    status: ItemStatus.available,
    favoriteState: StateValue.on,
    likeState: StateValue.unknown,
    importedAt: now,
    lastSeenAt: now,
    importBatchId: 'batch-w',
  );
  final Item like = Item(
    id: 'bilibili:BV1wtest:like',
    contentKey: 'bilibili:BV1wtest',
    sourceType: SourceType.like,
    platform: Platform.bilibili,
    nativeId: 'BV1wtest',
    title: '测试视频',
    url: 'https://www.bilibili.com/video/BV1wtest',
    jumpUrl: 'bilibili://video/BV1wtest',
    collectedAt: now,
    timeConfidence: TimeConfidence.exact,
    status: ItemStatus.available,
    favoriteState: StateValue.on,
    likeState: StateValue.unknown,
    importedAt: now,
    lastSeenAt: now,
    importBatchId: 'batch-w',
  );
  await store.items.upsert(favorite);
  await store.items.upsert(like);
  return (favorite, like);
}

/// 造一条知乎收藏条目（未注册执行器的平台）。
Future<Item> seedZhihuItem(TestStore store) async {
  final DateTime now = DateTime.utc(2026, 12, 7, 8);
  final Item item = Item(
    id: 'zhihu:q-1:favorite',
    contentKey: 'zhihu:q-1',
    sourceType: SourceType.favorite,
    platform: Platform.zhihu,
    nativeId: 'q-1',
    title: '测试回答',
    url: 'https://www.zhihu.com/question/1/answer/1',
    jumpUrl: 'https://www.zhihu.com/question/1/answer/1',
    collectedAt: now,
    timeConfidence: TimeConfidence.exact,
    status: ItemStatus.available,
    favoriteState: StateValue.on,
    likeState: StateValue.unknown,
    importedAt: now,
    lastSeenAt: now,
    importBatchId: 'batch-w',
  );
  await store.items.upsert(item);
  return item;
}
