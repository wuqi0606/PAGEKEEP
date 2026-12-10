# 核心数据层 v0.1

本目录是收藏聚合工具的核心数据层，**只做 SQLite 表结构与数据访问**，不含 UI 与平台适配器逻辑。

## 目录

```text
lib/core/
├── core.dart                        # 导出入口
├── db/
│   ├── schema.dart                  # 建表语句（契约来源 arch/schema.sql；v2 加集合表）
│   └── core_database.dart           # 打开/建表/迁移，FTS5 可选探测
├── models/
│   ├── item.dart                    # Item 与六类枚举（Platform / SourceType / 时间可信度 / 状态 / 收藏点赞状态）
│   ├── collection.dart              # Collection 与集合仓储异常（重名 / 不存在）
│   └── write_job.dart               # WriteJob / WriteAction / WriteJobStatus / SyncCursor
└── repositories/
    ├── repositories.dart            # 抽象接口（Item / Tag / Collection / SyncCursor / WriteJob）+ 查询模型
    ├── sqlite_item_repository.dart  # 条目 CRUD、条件查询、状态一致性更新
    ├── sqlite_tag_repository.dart   # 标签多对多、计数、按标签查条目
    ├── sqlite_collection_repository.dart # 本地集合：建/改/删、加入移出、集合内顺序
    └── sqlite_sync_cursor_repository.dart # 同步游标 + 写任务状态机
```

## 与上游契约的关系

- 字段来源：`docs/item.schema.json`；落库列名映射：`arch/schema-field-map.json`。
- `test/core/schema_alignment_test.dart` 会读取这两个文件，逐字段断言「表里存在对应列」，字段漏一个就红。
- 与 `arch/` 的差异：v0.1 **不依赖 FTS5**（PMO 定边界：搜索用基础 SQL）。`CoreDatabase` 启动时尝试建 FTS5 表与触发器，失败即跳过并置 `ftsAvailable=false`；本机测试环境实测 `ftsAvailable=true`，但搜索实现走 `LIKE`，不依赖它。

## 怎么跑

在 `app/` 目录下：

```powershell
# 静态检查（不得有 error）
flutter analyze

# 数据层单测
flutter test test/core

# 全量测试（含骨架冒烟）
flutter test
```

> 注意：本机 Flutter 通过 `C:\Users\Lolit\devtools\flutter-gitee\bin\flutter.bat` 调用；
> 直接 `&` 调用可能报 EXIT=-1，用 `cmd /c "<flutter.bat 路径>" analyze` 这种形状。

## 设计要点

- **接口与实现分离**：`repositories.dart` 只放抽象接口与查询模型，`sqlite_*_repository.dart` 是唯一实现；后续适配器（B站/知乎/贴吧/小红书/小黑盒/书签）只依赖接口。
- **状态是内容级事实**：同一 `content_key` 的收藏与点赞两条记录，`updateStates` 一次事务更新全部，避免一条已收藏一条未收藏。
- **upsert 语义**：同 `content_key + source_type` 已存在时只更新可变字段，保留 `tags`、`note`、`import_batch_id`（本地数据不被同步覆盖）。
- **本地删除只打标记**：`local_deleted_at`，查询默认过滤；重新同步会再次出现。
- **集合是本地容器**（v2，`collections` + `item_collections`）：条目与集合多对多、带集合内顺序；集合名唯一且大小写不敏感；只存本地、不回写平台；删除集合级联清关联行，条目本身保留。
- **迁移只增量建表**：`kSchemaVersion = 2`；v1 旧库打开时由 `onUpgrade` 只补集合两张表，不重建、不删数据（见 `test/core/migration_test.dart`）。
- **写任务 unknown 只回读**：`write_jobs.status` 允许 `unknown`，`pendingOrUnknown()` 供回读路由使用，不做自动重试。
