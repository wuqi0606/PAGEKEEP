# 数据层备注与删除本地接口（#61）

本目录是条目仓储层。v0.1 起提供两个「只动本地、不动平台」的接口，
供 P-09 条目详情的「加备注」（#51 登记缺口）与「删除本地」入口使用。

## 接口语义（定义在 repositories.dart，实现在 sqlite_item_repository.dart）

### `updateNote(itemId, note)`

- 写入 `items.note`；`note` 为 null 或只含空白时清空（落库 null）。
- 上限 `kMaxNoteLength = 2000` 字符（按 Dart 字符串长度，中文按 1 计）。
  数据模型 `docs/item.schema.json` 的 note 未写死上限，此值按 UI 输入框
  常见上限取，调上限只改 `repositories.dart` 中这一个常量。
- 只写 note：不改 `favorite_state` / `like_state` / `tags` / `import_batch_id`。
- 返回 `NoteUpdateResult`：`updated`（含与原值相同）、`tooLong`、`itemNotFound`
  （条目不存在，或已删除本地——软删后不再接受备注修改）。

### `deleteLocal(itemId)`

- 事务内完成：`items.local_deleted_at` 打软删标记、`tags_text` 清空、
  删除该条目的 `item_tags` 关系、删除该条目的 `write_jobs` 写任务记录。
- **不发起任何平台写请求**：不调用写路由/执行器，不改平台侧收藏/点赞。
  「删除本地」≠「平台取消收藏」，平台侧数据保持原样。
- 返回值 `LocalDeleteResult`：
  - `deleted`：本次成功删除；重复删除返回 `alreadyDeleted`（幂等成功）；
  - `itemNotFound`：条目不存在。
- 行为与旧接口 `markLocalDeleted(id)` 的区别：后者只打软删标记（行保留、
  查询过滤），`deleteLocal` 额外清关系与写任务；`markLocalDeleted` 保留以
  兼容既有调用。

## 本地集合关系说明（#70）

v2 起建表包含 `collections` 与 `item_collections`（多对多，带集合内顺序），
`CollectionRepository`（`sqlite_collection_repository.dart`）提供：

- `create` / `rename` / `updateDescription` / `setCoverItem` / `delete`：建、改名、
  改描述、改封面、删集合；集合名唯一且大小写不敏感，撞名抛
  `CollectionNameConflictException`，用当前名改名是幂等成功。
- `addItem` / `removeItem`：加入追加到集合末尾；重复加入同一集合幂等，保留
  首次加入的位置；集合不存在抛 `CollectionNotFoundException`，条目不存在或已
  删除本地抛 `ArgumentError`。
- `listItems` / `countItems`：按集合内 `position` 升序（同位置按加入时间、条目 id），
  已删除本地的条目不出现；`delete` 事务内先清关联行再删集合行，条目本身保留。
- `deleteLocal(itemId)` 现在会在同一事务里一并删除该条目的 `item_collections`
  关联行（与 `item_tags` 同口径），集合里的条目不会留下悬空关系。

关联表命名：`arch/schema.sql` 写作 `collection_items`，本实现按 #70 卡面用
`item_collections`（与 `item_tags` 同风格），列与语义一致。

## 测试

`app/test/core/note_delete_test.dart`：正常更新、空/空白/null 清空、
2000 成功与 2001 拒绝、条目不存在、已删除本地后拒绝、软删清理、
重复删除幂等、只删指定条目、假写器零调用（`WriteRouter` 注入计数执行器，
断言删除过程新增调用为 0）。

`app/test/core/collection_repository_test.dart`：建集合（字段/默认排序）、
重名冲突与自身同名幂等、改名改描述与更新时间、加入顺序与重复加入幂等、
listItems 过滤本地删除与分页、移出条目、删集合级联清理、异常边界、
删除本地清理集合关联。

命令：`cd app && flutter test test/core/collection_repository_test.dart`
