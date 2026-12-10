# 接入与同步域页面（P-01 / P-02 / P-05 / P-06 / P-07 / P-20）

本目录是 #35 实现规格里「接入与同步」六页的页面层实现，只依赖 `ui/`（CMP 组件）
和 `sync/`、`bootstrap/` 的接口，不直接访问网络、数据库或凭证原文。

## 文件

| 文件 | 内容 |
| --- | --- |
| `copy.dart` | 文案注入层：页面只按 key 取文案，key 全部来自仓库根目录 `copy/ui-strings.json`；缺 key 时直接抛错，避免页面出现空白文案。 |
| `models.dart` | 页面视图模型：账号状态、书签卡状态、同步勾选、同步快照、同步结果汇总（由 `SyncRunResult` 转换）。 |
| `sync_controller.dart` | 把 P-05 勾选范围接到真实 `SyncEngine`；用包装 `SyncSourcePort` 的方式按页累计已读条数。 |
| `accounts.dart` | 账号目录：把页面上声明的账号状态与 `AppGraph.credentials`（只回答有无凭证）合并。 |
| `p01_guide_page.dart` … `p20_accounts_page.dart` | 六页正文。 |

## 口径说明

- **同步进度不做百分比**：平台侧总数常不可预估，P-06 一律用不定进度条，
  标签里的「已读 N 条」来自每拉取一页的真实计数（`_CountingSource`），不编造。
- **结果四数字来自引擎**：新增、更新、失败直接取 `SyncRunResult` 的
  `itemsInserted` / `itemsUpdated` / `failures.length`。
- **「跳过重复」显示 0 的原因**：引擎 v0.1 的 `SyncRunResult` 没有 skipped 计数，
  同内容条目按 key 更新计入 `updated`。本版本 P-07 的「跳过重复」固定显示 0，
  不假造数字；等数据层补 `skipped` 计数后回填。
- **凭证只读有无**：账号页不展示、不落盘凭证原文，仅通过 `CredentialPort`
  确认是否已接入。
- **平台卡点击**：`CmpSourceCard` 组件只实现了键盘激活（Enter/Space），鼠标点击
  由本域页面在外层补 `GestureDetector`（回调为 null 时不包，保持不可点语义）。
  #46 组件库后续若补上点击，可删掉这层包装。

## 测试

- `test/pages/onboard/copy_fixture.dart`：从 `copy/ui-strings.json` 真实载入文案。
- `test/pages/onboard/onboard_pages_test.dart`：六页的状态覆盖、关键交互，以及
  两条流程测试（引导→平台总览→选范围→进度→结果；设置里凭证过期→重新登录）；
  同步进度/结果用真实 `SyncEngine` + 假端口回放，数字来自引擎。
  注意：同步相关用例必须在 `tester.runAsync` 里驱动真实 SQLite，否则
  `testWidgets` 的 FakeAsync 会让真实 IO 永不完成（表现为测试挂住）。
