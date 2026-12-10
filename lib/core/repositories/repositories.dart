/// 数据访问接口（定义与实现分离）：适配器与 UI 只依赖这里的抽象。
library;

import '../models/collection.dart';
import '../models/item.dart';
import '../models/write_job.dart';

/// 条目查询条件。
class ItemQuery {
  /// 创建查询条件；不传的维度不过滤。
  const ItemQuery({
    this.platforms,
    this.sourceTypes,
    this.keyword,
    this.tagNames,
    this.favoriteState,
    this.likeState,
    this.status,
    this.folderId,
    this.limit = 50,
    this.offset = 0,
    this.orderBy = ItemOrder.collectedAtDesc,
  });

  /// 平台多选（OR）。
  final List<Platform>? platforms;

  /// 来源类型多选（OR）。
  final List<SourceType>? sourceTypes;

  /// 关键词：标题 / 摘要 / 备注 / 标签名 子串匹配（OR）。
  final String? keyword;

  /// 标签多选（必须同时具备，AND）。
  final List<String>? tagNames;

  /// 收藏状态。
  final StateValue? favoriteState;

  /// 点赞状态。
  final StateValue? likeState;

  /// 条目状态。
  final ItemStatus? status;

  /// 来源收藏夹 / 书签文件夹 ID。
  final String? folderId;

  /// 每页条数。
  final int limit;

  /// 偏移。
  final int offset;

  /// 排序。
  final ItemOrder orderBy;
}

/// 排序方式。
enum ItemOrder {
  /// 收藏时间倒序（空值排最后）。
  collectedAtDesc,

  /// 入库时间倒序。
  importedAtDesc,

  /// 标题升序。
  titleAsc,
}

/// 分页结果。
class ItemPage {
  /// 创建分页结果。
  const ItemPage({required this.items, required this.total});

  /// 当前页条目。
  final List<Item> items;

  /// 满足条件的总条数。
  final int total;
}

/// upsert 结果。
class UpsertResult {
  /// 创建结果。
  const UpsertResult({required this.inserted, required this.updated});

  /// 是否新插入。
  final bool inserted;

  /// 是否更新了已有行。
  final bool updated;
}

/// 标签及条目计数。
class TagCount {
  /// 创建标签计数。
  const TagCount({required this.name, required this.count});

  /// 标签名。
  final String name;

  /// 关联条目数。
  final int count;
}

/// 备注长度上限（Dart 字符串长度计，一个中文按 1 计；上限内允许换行）。
///
/// 数据模型 `docs/item.schema.json` 的 note 只声明 string|null、未写死上限；
/// 本值按 UI 输入框常见上限取 2000，集中在此常量，调上限只改这一处。
const int kMaxNoteLength = 2000;

/// 备注更新结果分类。
enum NoteUpdateStatus {
  /// 已写入（含与原值相同）。
  updated,

  /// 条目不存在，或条目已删除本地（软删后不再接受备注修改）。
  itemNotFound,

  /// 备注超过 [kMaxNoteLength] 字符，拒绝写入。
  tooLong,
}

/// 备注更新结果。
class NoteUpdateResult {
  /// 创建结果。
  const NoteUpdateResult(this.status, {this.storedNote});

  /// 结果分类。
  final NoteUpdateStatus status;

  /// 实际写入的备注（清空时为 null）；仅 [NoteUpdateStatus.updated] 时有意义。
  final String? storedNote;

  /// 是否写入成功。
  bool get isUpdated => status == NoteUpdateStatus.updated;
}

/// 删除本地结果分类。
enum LocalDeleteStatus {
  /// 本次完成了删除（打标记并清理关系）。
  deleted,

  /// 条目此前已删除本地；重复删除按幂等成功处理。
  alreadyDeleted,

  /// 条目不存在。
  itemNotFound,
}

/// 删除本地结果。
class LocalDeleteResult {
  /// 创建结果。
  const LocalDeleteResult(this.status);

  /// 结果分类。
  final LocalDeleteStatus status;

  /// 是否成功（首次删除或重复删除都算成功）。
  bool get isSuccess =>
      status == LocalDeleteStatus.deleted ||
      status == LocalDeleteStatus.alreadyDeleted;
}

/// 条目仓储。
abstract class ItemRepository {
  /// 按主键取条目（含标签）。
  Future<Item?> getById(String id);

  /// 按内容键 + 来源类型取条目。
  Future<Item?> getByContentKey(String contentKey, SourceType sourceType);

  /// 同一内容的全部记录（收藏 + 点赞）。
  Future<List<Item>> getByContentKeyAll(String contentKey);

  /// 条件查询 + 分页。
  Future<ItemPage> query(ItemQuery query);

  /// 幂等写入：已存在则更新可变字段，保留 tags / note / importBatchId。
  Future<UpsertResult> upsert(Item item);

  /// 同 content_key 的所有记录一起更新状态（状态是内容级事实）。
  Future<int> updateStates(
    String contentKey, {
    StateValue? favoriteState,
    StateValue? likeState,
  });

  /// 本地删除只打标记，不物理删除。
  Future<void> markLocalDeleted(String id);

  /// 更新条目本地备注。
  ///
  /// [note] 为 null 或只含空白时清空备注（落库 null）；超过 [kMaxNoteLength]
  /// 字符返回 [NoteUpdateStatus.tooLong]。只写 items.note，不改 favoriteState /
  /// likeState / tags / importBatchId；条目不存在或已删除本地返回
  /// [NoteUpdateStatus.itemNotFound]。
  Future<NoteUpdateResult> updateNote(String itemId, String? note);

  /// 删除本地（清理本地数据，与平台无关）。
  ///
  /// 事务内：items.local_deleted_at 打软删标记、清空 tags_text 缓存、删除该条目的
  /// item_tags 关系、item_collections 集合关系与该条目的 write_jobs 记录。全程
  /// 不发起任何平台写请求，也不改 favoriteState / likeState——「删除本地」≠
  /// 「平台取消收藏」。
  /// 重复删除幂等返回 [LocalDeleteStatus.alreadyDeleted]；条目不存在返回
  /// [LocalDeleteStatus.itemNotFound]。
  Future<LocalDeleteResult> deleteLocal(String itemId);
}

/// 标签仓储。
abstract class TagRepository {
  /// 标签列表与计数。
  Future<List<TagCount>> listWithCounts();

  /// 给条目打标签（标签不存在则创建）。
  Future<void> attach(String itemId, String tagName);

  /// 移除条目标签。
  Future<void> detach(String itemId, String tagName);

  /// 按标签查条目。
  Future<List<Item>> findByTag(
    String tagName, {
    int limit = 50,
    int offset = 0,
  });
}

/// 集合仓储（v1：#70 数据层，页面 UI 不接）。
///
/// 本地集合与条目多对多；关联行带集合内顺序（position）。集合只存本地，
/// 不与任何平台交互。重名、重复加入等边界行为：
/// - 集合名唯一且大小写不敏感；创建/改名撞名抛
///   [CollectionNameConflictException]；用当前名改名是幂等成功。
/// - 重复把同一条目加入同一集合是幂等操作：保留首次加入的位置与时间，不报错。
/// - 对不存在的集合做加入/改名等操作抛 [CollectionNotFoundException]；
///   加入不存在的条目抛 [ArgumentError]。
abstract class CollectionRepository {
  /// 全部集合，按 sortOrder 升序、再按名称（忽略大小写）升序。
  Future<List<Collection>> list();

  /// 按 id 取集合；不存在返回 null。
  Future<Collection?> getById(String id);

  /// 新建集合。
  ///
  /// [name] 去掉首尾空白后不能为空；[description] / [coverItemId] 可空；
  /// [sortOrder] 不传时取「现有最大 sortOrder + 1」。
  Future<Collection> create({
    required String name,
    String? description,
    String? coverItemId,
    int? sortOrder,
  });

  /// 改名；[name] 为空抛 [ArgumentError]，撞名抛
  /// [CollectionNameConflictException]，集合不存在抛
  /// [CollectionNotFoundException]。
  Future<Collection> rename(String id, String name);

  /// 改描述（null / 空白表示清空）；集合不存在抛 [CollectionNotFoundException]。
  Future<Collection> updateDescription(String id, String? description);

  /// 设置封面条目引用（null 表示清除）；集合不存在抛 [CollectionNotFoundException]。
  Future<Collection> setCoverItem(String id, String? itemId);

  /// 删除集合：事务内先删该集合的 item_collections 关联行，再删集合行；
  /// 条目本身保留。集合不存在时按幂等成功处理（不报错）。
  Future<void> delete(String id);

  /// 把条目加入集合，追加到集合末尾。
  ///
  /// 重复加入同一集合是幂等操作（不改变原有位置）；集合不存在抛
  /// [CollectionNotFoundException]，条目不存在（或已删除本地）抛 [ArgumentError]。
  Future<void> addItem(String collectionId, String itemId);

  /// 从集合移出条目；条目不在集合里也是幂等成功。
  Future<void> removeItem(String collectionId, String itemId);

  /// 按集合内顺序列出条目（position 升序，其次加入时间、item id），
  /// 已删除本地的条目不出现。
  Future<List<Item>> listItems(
    String collectionId, {
    int limit = 100,
    int offset = 0,
  });

  /// 集合内条目数（不含已删除本地的条目）。
  Future<int> countItems(String collectionId);
}

/// 同步游标仓储。
abstract class SyncCursorRepository {
  /// 读游标值；没有返回 null。
  Future<String?> read(String accountId, String scope, String cursorKey);

  /// 写游标值（upsert）。
  Future<void> write(
    String accountId,
    String scope,
    String cursorKey,
    String? value,
  );

  /// 清空某账号某范围的全部游标。
  Future<void> clear(String accountId, String scope);
}

/// 写任务仓储。
abstract class WriteJobRepository {
  /// 创建（pending）。
  Future<WriteJob> create(WriteJob job);

  /// 某条目最近一条写任务。
  Future<WriteJob?> latestForItem(String itemId);

  /// 结束写任务（succeeded / failed / unknown）。
  Future<void> finish(
    String jobId,
    WriteJobStatus status, {
    String? errorCode,
    DateTime? readbackAt,
  });

  /// 待处理或结果未知的任务（unknown 只能回读）。
  Future<List<WriteJob>> pendingOrUnknown({int limit = 100});
}
