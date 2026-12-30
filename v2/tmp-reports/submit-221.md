# #221 交单：V2 检索数据层（截断判据 + 七类字段 + 内存路径对齐）

- 卡号：#221（tsk_01M9JGH8R6QJ7PVFEXR7YQ）
- 执行：玄策（编程）
- 门禁时间：2026-12-14 10:58:51（日志 `C:\Users\Lolit\works\.tmp\gate-221-20261214-105851.log`，带时间戳副本 `gate-221-20261214-105851.evidence.log`）
- 仓库根：`C:\Users\Lolit\works\release\rust\bookmark_hub\app`（HEAD `48582fd`）

## 一、先复现再改（改前实测）

写临时探针在**未改动的代码**上跑，三个问题全部复现：

| 探针 | 现象（改前） | 应有 |
| --- | --- | --- |
| A：库里 2,100 行、命中 10 条全在前 2,000 行内 | `truncatedByScanLimit = true` | false |
| B：命中 50 条全落在第 2,000 行之外 | `true`（这条改前也是对的，作为对照） | true |
| C：作者 / 来源夹 / 平台显示名各搜一次 | `author=0 folder=0 platform=0` | 各 ≥1 |

改后同一组探针：A=false、B=true、C `author=1 folder=1`。另加两条标签探针：跨引号边界的词不再误命中（改前靠整串 JSON 比对会命中），平台显示名能命中、标识串 `bilibili` 命中 0 条。

## 二、墨渊 seq 9~12 的四条落点

### ① 截断判据改准（全表命中数 > 前 N 行内命中数）

`v2/lib/db.dart` 检索层现在跑两次计数：

- `totalCount`：`(SELECT *, rowid AS _seq FROM items ORDER BY rowid LIMIT ?) AS s` 上带扫描上限的命中数；
- `fullCount`：`(SELECT *, rowid AS _seq FROM items) AS s` 上**不带上限**的全表命中数；
- 判据：`truncatedByScanLimit = fullCount > totalCount`。旧的 `SELECT COUNT(*) FROM items` 与 `allRows > searchScanLimit` 已删除。

**顺带修出的一处**（改判据后暴露）：结果条数截断的标志原先改用 `fullCount > entries.length`。那样会出现「显式截断提示说『只显示前 500 条』，但实际返回 0 条」的矛盾。现在改回 `totalCount > entries.length`——**条数上限是对扫描范围内那批命中说的**，扫描漏掉的部分由 `truncatedByScanLimit` 单独表达。

### ② 库层补齐到七类：七类各对应哪一列

`#181 §2.1` 七类 → `items` 表列，代码里落成具名常量 `searchFieldSources`（`db.dart`），顺序照文档：

| #181 §2.1 | items 表 | 说明 |
| --- | --- | --- |
| 标题 | `title` | |
| 正文/简介 | `summary` | 文档原文「平台的简介或摘要，模型里没有独立 body 字段」，**不是** `note` |
| 作者 | `authorName` | 本次新增 |
| 备注 | `note` | 原有 |
| 标签名 | `tags` | 本次改为**按元素比**（`json_each`），不再比整串 JSON |
| 来源收藏夹 | `sourceFolderName` | 本次新增 |
| 平台 | `platform` 经 `platformLabels` 还原的**显示名** | 本次新增；按 §2.2「内部标识串不参与匹配」，搜 `bilibili` 命中 0 条 |

平台那条的点在于：显示名只存在 Dart 侧的 `platformLabels`。SQL 里用由该常量**生成**的 `CASE platform WHEN 'bilibili' THEN 'B站' …` 还原成显示名再比，映射没有第二份。

标签原来比的是 `tags LIKE '%词%'`，`["甲","乙"]` 这串 JSON 会让 `甲","乙` 这种不存在的词误命中；改为 `EXISTS (SELECT 1 FROM json_each(s.tags) AS t WHERE t.value LIKE ? COLLATE NOCASE)`。

**保持不变的**：每处仍是显式 `COLLATE NOCASE`、`%词%` 子串（正文中间命中可查）、多词 AND、两个上限常量带来源标注（`search.dart` 原样未动）、schema 版本仍为 7（本次不加索引、不升版本——LIKE 用不上普通索引，升版本还要动备份逻辑，取舍与上版一致）。

### ③ 界面 hint 七类文案：等 #243，本卡未动

`v2/lib/ui.dart` 第 438 行仍是「搜索标题、正文、作者或来源夹」（四类、且该句未登记文案库）。墨渊 seq 12 已裁：等 #243 登记完再改，**本卡不动 copy/**。这一条**未完成，按你指定顺序挂在 #243 之后**。

### ④ 内存过滤路径：还在，且仍在走（第三次问的那条）

**答：还在，而且是活的。** 证据：

- `ui.dart` 第 250 行 `_searchBy`：`widget.searchEntries == null` 时只设 `_keyword`，不查库；`main.dart` 第 267 行有真实库时注入 `_searchEntries`，所以**正式运行走库层**；
- 但 `ui.dart` 第 386 行 `_visibleEntries`（第 600 行渲染处用它）**始终**对 `_entries` 再过一遍 `FavEntry.matches`。注入库层时 `_entries` 已是库层结果，属二次过滤、幂等；**未注入时它就是唯一的检索路径**；
- 未注入是真会发生的情况：`collect_home_test.dart`、`link_add_test.dart`、`sync_pipeline_test.dart` 构造 `CollectHomePage` 时都**没有**传 `searchEntries`；`main.dart` 第 157 到 167 行 `library == null` 时也退回内存过滤。

所以本卡把 `FavEntry.matches`（`v2/lib/models.dart`）一并改成与库层同口径：七类字段、**多词 AND**、大小写不敏感。为此给 `FavEntry` 补了 `note` 与 `tags` 两个字段，由 `favEntryFromRow` 填充。另有一条测试断言：未截断时库层与内存路径口径一致。

## 三、新增/修改的文件

| 文件 | 改动 |
| --- | --- |
| `v2/lib/db.dart` | 检索层：七类字段常量 `searchFieldSources`、平台显示名 CASE、标签 `json_each` 逐元素、两次计数判扫描截断、外层 `ORDER BY _seq` 取前 500 |
| `v2/lib/models.dart` | `FavEntry` 补 `note`/`tags`；`favEntryFromRow` 填充二者；`matches` 改为七类 + 多词 AND |
| `v2/test/search_test.dart` | 造数工具补 `authorName`/`sourceFolderName`/`platform`；新增扫描判据两条、七类四条、内存路径两条断言；原「扫描上限」用例（库里 2,100 行、命中在前 1,000 行内却断言 `true`）换成上面两条 |

未改：`v2/lib/ui.dart`、`v2/lib/search.dart`、`v2/lib/main.dart`、`copy/`、`docs/`。

## 四、门禁（一条命令，先 format 再 analyze 再 test）

```
GATE FORMAT=PASS
GATE ANALYZE=PASS
GATE TEST=PASS
GATE EXIT format=0 analyze=0 test=0
```

- `flutter test`：**191 个用例全通过**（末尾 `00:14 +191: All tests passed!`）
- 日志里有一行 `error Bad state: 模拟迁移失败 during open, closing...`——这是既有迁移失败用例**故意打出**的异常信息，该用例本身通过，不是失败。
- 日志里**没有** `skip`、`TODO`、占位测试。

### 断言能不能抓到缺陷（变异验证）

把判据临时改回恒真（`fullCount >= 0`）再跑新用例：`库里 2,100 条但命中都在前 2,000 行内` **变红**；随即还原（现盘上第 664 行为 `fullCount > totalCount`）。即这条断言不是摆设。

期望值来源：每条都是写死的具体值（命中条数、返回条数、命中的是哪一条 id），或测试自己另发一条 SQL 数出来的数，**不用实现的返回字段拼期望**。

## 五、没做 / 超出范围，如实标注

1. **界面 hint 七类文案**（落点 ③）：未做，等 #243 登记文案键，按墨渊裁法本卡不碰 `copy/`。
2. **`_pickBackupFile` 的「取最新备份」注释与文件名断言**（墨渊 seq 6 第二条）：本卡写域 `v2/lib` 内、文件在 `v2/lib/db.dart`，但它是备份导入路径、与检索无关，**未做**，建议单独一张小卡，避免把两件事混在一次交付里。
3. **索引与 schema 版本**：经权衡**不加**索引、**不升**版本，理由同上一版注释。
4. **`#181 §8.2` 提到的 FTS 补两列**：本卡走的是 LIKE 兜底路径，不涉及 FTS 建表，未做。
5. **动态事实**：`searchResultLimit = 500`、`searchScanLimit = 2000` 的注释已写明「来自 #181 文档自定、尚未实测校准」，本卡未改这两个值。

## 六、复跑方式

```powershell
pwsh -NoProfile -File C:\Users\Lolit\works\.tmp\gate-221.ps1
```

（脚本每次生成新时间戳日志，不覆盖已登记的 `gate-221-20261214-105851.log` 与其 evidence 副本。）
