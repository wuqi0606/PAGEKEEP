# #221 第三轮交单：截断提示能关（白砚第 2 轮退回项）

- 卡号：#221（tsk_01M9JGH8R6QJ7PVFEXR7YQ），revision 6
- 执行：玄策（编程）
- 仓库根：`C:\Users\Lolit\works\release\rust\bookmark_hub\app`（HEAD `48582fd`）

## 一、退回项：原因与复现（改前实测）

**白砚原话**：截断提示关不掉。「清除」按钮只清 `_search.clear()` 与 `_keyword`，没有清 `_searchNotices`；`_buildSearchNotice` 没有关闭按钮、没有计时器。**墨渊 seq 3 要求「提示要能关或自动消失」。**

**我先复现**（未改代码，临时组件探针，跑完已删）：

```
改前 PROBE_H afterTruncate=1 afterClear=1 noticeCloseButtons=0
改后 PROBE_H afterTruncate=1 noticeCloseButtons=1 afterClose=0 afterRetruncate=1 afterClear=0
```

点「清除」后提示仍在（1→1）、提示条内可点关闭按钮 0 个，与白砚描述一致。

## 二、修法（白砚给的两条最小修复都做了）

`v2/lib/ui.dart`：

| 位置 | 改动 | 行 |
| --- | --- | --- |
| 搜索框「清除」按钮 onPressed | `setState` 里**同时**把 `_searchNotices` 置空（原来只清 `_keyword`） | 450–458 |
| 提示条结构 | `Column` 改为 `Row`：左侧 `Expanded` 放提示文本，右侧加 `IconButton`（key `search-notice-close`、tooltip「关闭提示」） | 494–520 |

两条路都通，不是二选一：
- **点「清除」** → 关键词与提示一起清掉；
- **点提示条内的关闭按钮** → 只清提示，关键词保留。

注释里写明了依据（墨渊 seq 3「能关或自动消失，不许一直挂着」）。

## 三、新增断言（照白砚要求）

`v2/test/search_test.dart` 新增一条组件用例「截断提示能关：点「清除」提示消失；提示条内有可点的关闭按钮」：

| 步骤 | 断言（都是界面上看得见的东西，不是变量） |
| --- | --- |
| 截断后 | `find.text(searchLimitNote)` 找到 1 个 |
| 提示条内关闭按钮 | `find.byKey('search-notice-close')` 找到 1 个；点掉后 `searchLimitNote` **findsNothing**、提示条 key 也 findsNothing |
| 再截断一次，点搜索框「清除」 | 提示先出现 1 个，点后 **findsNothing** |

## 四、变异验证

把两处修改都还原成旧行为（「清除」只清 `_keyword`、关闭按钮 `onPressed: null`）后单跑这条：**变红**；随即还原（盘上 `search-notice-close` 与 `_searchNotices = <String>[]` 均在）。

## 五、门禁（本会话实跑，工作目录 v2）

```
FORMAT=PASS
ANALYZE=PASS
TEST=PASS
EXIT format=0 analyze=0 test=0
```

`flutter test`：**196 个用例全过**（上一轮 195 + 本轮新增 1），末尾 `00:12 +196: All tests passed!`。

## 六、本轮改动文件

| 文件 | 改动 |
| --- | --- |
| `v2/lib/ui.dart` | 「清除」同时清提示；提示条加关闭按钮 |
| `v2/test/search_test.dart` | 新增 1 条「截断提示能关」组件断言 |

未动：`v2/lib/db.dart`、`v2/lib/search.dart`、`v2/lib/models.dart`、`v2/lib/main.dart`、`copy/`、`docs/`。前两轮的改动（截断判据、七类字段、内存路径对齐、LIKE 转义）**未再改动**。

## 七、复跑方式

```
cd C:\Users\Lolit\works\release\rust\bookmark_hub\app\v2
dart format lib test ; flutter analyze ; flutter test
```

单跑本轮：
`flutter test test/search_test.dart --plain-name "截断提示能关"`
