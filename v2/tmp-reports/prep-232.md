# #232 开工准备（认领当天直接照此写代码）

- 快照时间：2026-12-14 11:2x（本会话实读盘上，行号以 `#221` 第三轮改动后的现状为准）
- 前置：`#221` 验收通过后才能认领（一人同时只能持一张卡）
- 写域：`v2/lib`、`v2/test`

## 一、4 处回落（改引用 `itemPlaceholderTitle`）

当前行号（`#221` 改过 `ui.dart`，行号已从 641/732 位移到 672/763）：

| 文件 | 行 | 现状 |
| --- | --- | --- |
| `v2/lib/ui.dart` | 672 | `entry.title.isEmpty ? '未命名内容' : entry.title`（卡片视图） |
| `v2/lib/ui.dart` | 763 | 同上（表格视图） |
| `v2/lib/item_detail.dart` | 346 | 同上（详情页） |
| `v2/lib/db.dart` | 403 | `'title': entry.title.isEmpty ? '未命名内容' : entry.title`（写库那处） |

**不动**：`v2/lib/adapters.dart:15` 是解释历史分歧的注释，紧邻的 `:17` 已经是 `const String placeholderTitle = '（无标题）'`。

`itemPlaceholderTitle` 定义在 `v2/lib/link_add.dart:41`，值「（无标题）」，与 `copy/ui-strings.json` 的 `item.placeholder_title` 逐字相同。

## 二、模型布尔

- `FavEntry`（`models.dart:86`）：加 `this.titleMissing = false`。
- 数据来源：`db.dart:424` 已在写 `extra` 里的 `titleMissing: true`（写入路径），`:760` 手动添加也写。**不要新写一套判断**，从 `extra` 读出来。
- 读出的位置：`models.dart:56` 的 `favEntryFromRow`。`'extra'` 已在 `db.dart:53` 的列清单里，行里拿得到。
- `EntryDetail`（`item_detail.dart:45`）：加 `this.titleMissing = false`。
- 传下去的位置：`ui.dart:357` 的 `EntryDetail(...)` 构造处加一行 `titleMissing: entry.titleMissing`。

## 三、定位到库行（改标题要用，卡面没写、但绕不过去）

`FavEntry.id` 取的是 `row['nativeId']`（`models.dart:57`），**不是 `items.id`**；而 `items.id` 是 `'$platformKey:$nativeId:favorite'`（`db.dart:390-399` 附近的 `saveAll`），手动添加的 `items.id` 是 `draft.id`（`db.dart:766`）。**所以详情页拿不到能直接写库的主键。**

**三个候选，我核过了前两个，都不行：**
- **乙（拼字符串）**：`'$platformKey:$nativeId:favorite'` 只对同步来的收藏条成立；手动添加那条 id 规则不同，会漏。
- **丙（按 `contentKey`）**：**不行**。`items` 表里 `contentKey` 只有 `NOT NULL`（`db.dart:168`），**没有 UNIQUE**；主键只有 `id`（`:167`）。同一内容可能有多行（favorite / like / comment 共用同一个 `contentKey`），`where: 'contentKey = ?'` 会一次改掉多行。既有 `findByContentKey`（`:730`）带 `limit: 1` 只读，读没问题，**写有问题**。
- **甲（推荐）**：`FavEntry` 加一个 `rowId`，来自 `row['id']`；改标题时 `where: 'id = ?'`。**这是唯一精确到行的做法。**

**甲的注意事项**：`main.dart` 在 `library == null` 时从 API 造 `FavEntry`（没有库行），此时 `rowId` 为空字符串——**改标题入口要么不出现、要么返回明确的失败，不能拼一个假 id 去写库**。这条要写进交单。

## 四、改标题（走甲，墨渊 seq 4 已裁）

- 入口：详情页标题旁一个可点入口 → 输入框 → 保存。
- 写库：照 `db.dart:1049` 的 `renameUnit` 范式——
  ```dart
  await db.update('items', <String, Object?>{'title': title, 'extra': ...},
      where: 'id = ?', whereArgs: <Object?>[rowId]);   // 用行主键，不用 contentKey
  ```
  **`extra` 要同时把 `titleMissing` 清掉**（这是标记的出口），做法：读出现有 `extra` → 删掉 `titleMissing`（或置 false）→ 写回。
- 改完 UI 要刷新：**`_version` 那套用不上**——它在 `SqliteSyncUnitRepository`（`db.dart:916` 的类，`:930` 的字段）里，是同步单元的版本号；**条目仓库（`SqliteItemRepository`，`:371`）没有这个机制**。所以刷新得另想办法：详情页改名成功后把新标题回传给收藏箱（`Navigator.pop(结果)`）或给详情页一个回调，让 `CollectHomePage` 更新列表里那一条。**认领时定一种，写进交单。**

## 五、标记显示

- 文字按名引用 `linkAddPendingTitle`（`link_add.dart:38`，值「标题待补」）。
- 参考已有点：`link_add.dart:672-673` 已经拼过 `'$itemPlaceholderTitle · $linkAddPendingTitle'`（添加对话框的预览）——**样式可以照那个，但列表行要按 `#231 §2.2` 把标题段与标记段分开排**（标题段 `maxLines:1` 省略、标记段不参与省略）。
- muted、12/500、不用红、不置灰、不拦编辑、标记本身不可点。
- `link.add.retry_title` 本卡不出现、不留永远走不到的分支。
- 详情页：标题下方单独一行。

## 六、hint 那条（`ui.dart:438`）

**快照事实（2026-12-14 11:2x）**：`#243` 状态 = `pending_acceptance`（rev 3，青岚已交单待验收）。

按墨渊的规则：
- **若认领当天 `#243` 已 `done`** → 走规则 1，把 hint 改成按名引用七类那句；
- **若 `#243` 仍未 `done`** → 走规则 2，hint 挂起、绝不自己编文案。

**认领当天必须重查一次 `#243` 状态再定，不能照这份快照走**（这是会变的事实）。

## 七、断言 TM-01…TM-06

- TM-01 占位条目在卡片视图与表格视图**都**显示「标题待补」；
- TM-02 详情页**同时**显示；
- TM-03 有真标题的条目**两处都没有**；
- TM-04 占位显示「（无标题） · 标题待补」、猜的显示「<猜到的文字> · 标题待补」，两者完整文案不同；
- TM-05 标题被省略也不吃掉标记；
- TM-06 详情页把占位标题改成真标题后，标记消失、标题变成新标题——**期望的新标题写死具体值**。

## 八、开工三件事（墨渊要求）

1. 先记改前哈希与形态（从 git HEAD 取 blob）；
2. 交单时把本卡改动与别人的在途改动（青岚改 `copy/`、观澜改 `manual/`）分开列；
3. 门禁 FORMAT/ANALYZE/TEST 三绿，登记带时间戳那份日志。
