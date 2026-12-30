# #232 交单：占位标题与「标题待补」标记落到界面

- 卡号：#232（tsk_01M9JMA17YMN2P4731EGFC），revision 2
- 执行：玄策（编程）
- 仓库根：`C:\Users\Lolit\works\release\rust\bookmark_hub\app`（HEAD `48582fd`）

## 一、改前基线（开工时记录）

```
v2/lib/models.dart      worktree=4aecae90…  HEAD=33f0c3cc…
v2/lib/ui.dart          worktree=f7e27fed…  HEAD=113adc47…
v2/lib/item_detail.dart worktree=9bec2161…  HEAD=9bec2161…   ← 本卡首次改动
v2/lib/db.dart          worktree=c30a0ffc…  HEAD=f23064db…
```

前三处 worktree 与 HEAD 不同，是 #221/#208 等在途未提交的成果，不是本卡改的。

## 二、五件事的落点

### ① 4 处回落改引用 `itemPlaceholderTitle`（「未命名内容」归零）

| 文件 | 位置 | 改后 |
| --- | --- | --- |
| `v2/lib/ui.dart` | 卡片视图 | `entry.title.isEmpty ? itemPlaceholderTitle : entry.title` |
| `v2/lib/ui.dart` | 表格视图 | 同上 |
| `v2/lib/item_detail.dart` | 详情页标题 | `_title.isEmpty ? itemPlaceholderTitle : _title` |
| `v2/lib/db.dart` | 写库填 title | `entry.title.isEmpty ? itemPlaceholderTitle : entry.title` |

`adapters.dart:15` 那句历史注释**保留未动**（它是解释 #142 与 #179 分歧的注释，紧邻的 `:17` 早已是 `placeholderTitle = '（无标题）'`）。

**改后全仓「未命名内容」只剩 1 处**，就是那句注释。

### ② 模型布尔

- `FavEntry`（`models.dart`）：加 `titleMissing`（默认 false）与 `rowId`（默认 `''`）。
  - `titleMissing` 由 `favEntryFromRow` 从行的 `extra` 读出——**写入侧本来就在写**（`db.dart` 的 `saveAll` 与手动添加两处），展示侧只读、不重判。
  - `rowId` 取自 `row['id']`，**供改标题定位到行**（理由见第四节）。
- `EntryDetail`（`item_detail.dart`）：加同名 `titleMissing` 与 `rowId`。
- 传递通道：`ui.dart` 的 `_openExistingEntry` 构造 `EntryDetail` 时传入这两个字段。

**新增的公共接口**（#236 的 §1 要照这个写）：`Map<String, Object?> decodeExtraMap(Object? raw)`（`models.dart`）——解析 `items.extra` 列的 JSON 对象，坏数据返回空 map。`_decodeTitleMissing` 复用它，`db.dart` 的 `updateItemTitle` 也用它。

### ③ 标记显示

- **列表两套版式都加标记段**：标题段 `maxLines:1` 省略、**标记段不参与省略**（`#231 §2.2`）——卡片视图是标题 `Text` 后跟标记 `Text`，表格视图是 `Row` 里「Expanded 标题 + 标记」。
- **详情页**：标题下方单独一行。
- 文字按名引用 `linkAddPendingTitle`（`link_add.dart:38`），**没有内联写死「标题待补」**。
- 样式：`fontSize: 12`、`fontWeight: FontWeight.w500`、颜色 `scheme.onSurfaceVariant`（muted）；**不用红色、不置灰、不拦编辑**；标记是 `Text` 不是按钮，**不可点**。

### ④ 详情页改标题（走甲）

- **入口**：标题右侧的 `TextButton`（key `detail-rename-title`），文案常量 `renameTitleAction`。
- **对话框**：独立的 `_RenameTitleDialog`（StatefulWidget，自己持有并释放 `TextEditingController`——见第五节踩到的坑）。
- **写库**：`ItemRepository.updateItemTitle(rowId, newTitle)`（`db.dart`），一条 `update items set title`，同时**清掉该行的 `extra.titleMissing`**，`extra` 里其余字段原样保留（如手动添加的 `manual: true`），清空了就写 `null`。
- **成败判定**：返回受影响行数；**`affected != 1` 一律算失败**。失败时**不改内存、标记保留**，只弹失败提示 `renameTitleFailed`。
- **刷新**：成功后收藏箱 `_reload()`——**重新从库里读**，不在内存对象上改。

### ⑤ `link.add.retry_title` 不出现

全仓 0 处，也没有留永远走不到的分支。

## 三、`main.dart` 的 1 处改动（它不在五项范围里，这里说明）

`main.dart` 加了一个方法 `_renameItemTitle`（`library == null` 时返回 0，否则转给 `library.items.updateItemTitle`），并在构造 `HomePage` 时注入 `renameItemTitle`。

**为什么要改**：改标题的写库能力必须从应用入口接到收藏箱；`ui.dart` 的 `CollectHomePage` / `HomePage` 都只是转发参数，真正的实现只能落在 `main.dart`（它持有 `Library`）。**这是接线，不是新功能**。

## 四、两个卡面没写、但绕不过去的技术点

**1. 定位到库行：用行主键 `id`，不用 `contentKey`。**

`FavEntry.id` 取的是 `row['nativeId']`，`items.id` 是另一套规则（同步来的 `'$platformKey:$nativeId:favorite'`、手动添加的是 `draft.id`）。而 **`contentKey` 没有 UNIQUE**（`db.dart` 表定义里只有 `id` 是 PRIMARY KEY），同一内容可能有多行，按它更新会一次改多行。所以加 `rowId`，按 `id = ?` 更新。

**`library == null`（从 API 直读、没有库行）时 `rowId` 为空 → 改标题入口不出现**，不拼假 id 去写库。

> 给 #238 的提醒：核对项「详情页有改标题入口」应写成「**有库行时出现**」，否则在没有库的环境里会核出假红。

**2. 刷新不做「只改内存」**：成功后 `_reload()` 从库里重读，所以标记的去留天然以库为准。TM-06 的库里断言直接读 `items` 表验证。

## 五、踩到并修掉的一个真缺陷（写进交单，因为它本来会崩用户）

对话框原来在**调用方**建 `TextEditingController`、`showDialog` 返回后 `dispose()`。**关闭动画还没跑完就释放了**，抛 `A TextEditingController was used after being disposed`。

改成独立的 `_RenameTitleDialog`（StatefulWidget）自己持有并在 `dispose()` 里释放。**这是测试跑出来的**，不是推断。

## 六、断言（TM-01…TM-06）

新文件 `v2/test/title_missing_test.dart`（12 条）。期望值一律独立算出来：文案引用常量、标题写死具体值、命中数从库里现读。

| 编号 | 断言 |
| --- | --- |
| TM-01 | 占位条目在**卡片视图与表格视图都**显示「标题待补」 |
| TM-03 | 有真标题的条目，**两套版式都没有**标记 |
| TM-02 | 详情页标题下方也显示标记，与列表同时存在 |
| TM-04 | 占位与猜的两条都带标记、但**标题文字不同**（`（无标题）` vs `从分享文本猜的标题`，写死） |
| TM-05 | 超长标题被省略时，**标记仍然显示**（两套版式各验一次） |
| TM-06-a | **真库**：`updateItemTitle` 后**从库里读回**，标题是新值、`titleMissing` 为 false、`extra` 里的 `titleMissing` 为 null |
| TM-06-b | **真库**：命中 0 行返回 0，原行没被动过 |
| TM-06-c | **真库**：`extra` 里其余字段（`manual`）原样保留 |
| TM-06-d | 界面：改成功后**界面上找不到「标题待补」**、标题变成 `用户改过的标题`（写死） |
| TM-06-e | 界面：写库失败时**标记保留、标题仍是占位**、给了失败提示、没变成新标题 |
| TM-06-f | **没有库行时不出现改标题入口** |
| — | 改标题入口的文案是已定义常量 |

**TM-06 拆成数据层与界面层两部分**：真实数据库 I/O 在组件测试的假时钟里不会完成，`pumpAndSettle` 会挂到超时（实测 10 分钟）——与 #221 那次同一个教训。所以「库里真的改了」用纯数据层测，「界面上真的变了」用假回调测。

### 关于「真库」那 3 条断言证明的是「库变了」还是「界面变量变了」

**明确一句：那 3 条的期望值全部是从库里 `SELECT` 回来读的，不是从内存对象读的。**

具体到每一处（`v2/test/title_missing_test.dart`）：

| 行 | 写法 | 读的是什么 |
| --- | --- | --- |
| 237–238 | `db.query('items')` → `favEntryFromRow(before.single).titleMissing` | 改前从库里读，确认造数确实是「标题待补」 |
| 246–254 | `db.query('items', where: 'id = ?')` → `after.single['title']`、`favEntryFromRow(after.single).titleMissing`、`decodeExtraMap(after.single['extra'])['titleMissing']` | **改后重新查一次库**，标题、标记、`extra` 三样都从行里读 |
| 265–267 | `db.query('items')` → `rows.single['title']`、`favEntryFromRow(rows.single).titleMissing` | 命中 0 行后原行没被动过 |
| 283–284 | `db.query('items')` → `decodeExtraMap(after.single['extra'])` | `extra` 其余字段保留、`titleMissing` 去掉 |

**没有一处用内存里的 `FavEntry` 对象或界面状态拼期望**。界面那 3 条只断言「用户看得见什么」（找不到「标题待补」、看到新标题文字），不冒充「库里改对了」。

## 七、改动的既有测试（1 处，说明原因）

`v2/test/collect_home_test.dart` 第 94 行：

```dart
- expect(find.text('未命名内容'), findsOneWidget);
+ expect(find.text(itemPlaceholderTitle), findsOneWidget);
```

**原因**：这条断言原本断的就是本卡要改掉的旧文案。**这是「断言跟着口径走」，不是「为了让测试变绿而改断言」**——新的期望值引用的是登记过的常量（值与 `copy/ui-strings.json` 的 `item.placeholder_title` 逐字相同），比原来写死字面量更严。同时加了 `import link_add.dart`。

## 八、变异验证

| 变异 | 结果 |
| --- | --- |
| 详情页 `_titleMissing` 恒为 false + 列表 `if (entry.titleMissing)` 改成 `if (false)` | **7 条变红** |
| 写库失败也照样改界面（去掉 `if (!ok)` 的保护） | **「写库没命中」变红**（实际表现：标记消失了） |

两处都已还原。

## 九、门禁（本会话实跑，工作目录 v2）

```
FORMAT=PASS
ANALYZE=PASS
TEST=PASS
EXIT format=0 analyze=0 test=0
```

`flutter test`：**208 个用例全过**（上一轮 196 + 本卡新增 12）。

## 十、新增的代码常量（#241 的对照表要用）

| 常量 | 文件 | 值 | 登记的键 |
| --- | --- | --- | --- |
| `searchPlaceholder` | `v2/lib/ui.dart` 顶部 | `搜索标题、正文、作者、备注、标签、来源收藏夹或平台` | `search.placeholder`（#243 登记，**逐字相同**） |
| `renameTitleAction` | `v2/lib/item_detail.dart` | `改标题` | 未登记（本卡新增，需 #245/#241 定键） |
| `renameTitleDialogTitle` | 同上 | `改标题` | 同上 |
| `renameTitleFieldLabel` | 同上 | `标题` | 同上 |
| `renameTitleCancel` | 同上 | `取消` | 与既有 `btn.cancel` 同文，见下 |
| `renameTitleSave` | 同上 | `保存` | 与既有 `btn.save` 同文，见下 |
| `renameTitleFailed` | 同上 | `标题没存上，请重试` | 未登记（本卡新增） |

**`searchPlaceholder` 的判据**（墨渊 seq 18）：`ui.dart` 的 `hintText` 里引用的是**标识符** `searchPlaceholder`，且该标识符的值与 `copy/ui-strings.json` 的 `search.placeholder` **逐字相同**（含顿号与「来源收藏夹」五字）。两个条件都满足。

**关于 `renameTitleCancel`/`renameTitleSave`**：卡面明写 26 处已登记字面量归 #241、本卡不要动。但本卡新增的对话框**需要**取消/保存两个按钮，我用了本模块自己的常量（不是去改别处的字面量）。**如果 #241 要把它们并到 `btn.cancel`/`btn.save`，属于那卡的收口范围**，我这里只保证本模块内不内联字面量。

## 十一、没做的

1. **hint 那条**：已按规则 1 做（`#243` 已 done），见第十节。
2. **详情页改标题后列表行的即时刷新**：走的是 `_reload()` 全量重读，没有针对单条的局部更新。功能正确、实现朴素。
3. 26 处已登记字面量、49 处无归属文本：**都属 #241**，本卡未动。

## 十二、复跑

```
cd C:\Users\Lolit\works\release\rust\bookmark_hub\app\v2
dart format lib test ; flutter analyze ; flutter test
```

单跑本卡：`flutter test test/title_missing_test.dart`
