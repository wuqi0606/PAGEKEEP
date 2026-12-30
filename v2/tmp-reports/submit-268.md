# #268 交单：按 #266 结论处置标记几何

- 卡号：#268（`tsk_01M9VZ0KTTPDZYJV34HS25`），revision 2
- 执行：玄策（编程）
- 仓库根：`C:\Users\Lolit\works\release\rust\bookmark_hub\app`，HEAD `48582fda87f89353502f59b855b9e419c0a87bfe`
- 依据：#266 判定文档 `release/design/v2/V2.0.10-标记几何分歧对照-三处判断与规格行号订正.md`（25,666 字节 / sha256 `a8422134c74952a8a78a79bde32ece6f565ed7d6d48b79773585efd36f2212a5`）

---

## 一、#266 的三处判定（逐条对齐）

| # | 分歧 | #266 判定 | 本卡做什么 |
|---|---|---|---|
| 1 | 卡片视图标记在标题下一行 | **规格该改** | **不动代码** |
| 2 | 表格视图 `left: 8`（s2）vs 规格 `s1`(4) | **实现该改** | **改**（L972） |
| 3 | 两处标记前都没有 `·` | **实现该改**（两处都加） | **改**（L864 / L974） |

**卡片视图换行那处按 #266 判「规格该改」，本卡不动代码**（卡面第 2 条要求写明）。

---

## 二、逐处「#266 判什么 → 我做什么 → 改前 → 改后」

### 改动 ①：新增 import（`ui.dart:19`）

**#266 依据**：4.2 第 1 条「`padding: const EdgeInsets.only(left: AppSpacing.s1)`（**需先 `import 'ui/theme/tokens.dart';`**）」

```dart
// 改前（L18-19，无 theme import）
import 'trash.dart';
// 带前缀导入：本文件只要 `unit_content.dart` 里 `unit.my_folders` 那一条登记值，

// 改后
import 'trash.dart';
import 'ui/theme/tokens.dart';
// 带前缀导入：本文件只要 `unit_content.dart` 里 `unit.my_folders` 那一条登记值，
```

**改前 import 数 17，改后 18。**

### 改动 ②：表格视图间距（`ui.dart:972`）

**#266 依据**：4.2 第 1 条「`ui.dart:971`（表格视图标记的 `Padding`）`padding: const EdgeInsets.only(left: 8),` → `padding: const EdgeInsets.only(left: AppSpacing.s1),`」

```dart
// 改前
padding: const EdgeInsets.only(left: 8),
// 改后
padding: const EdgeInsets.only(left: AppSpacing.s1),
```

**值：`8`（s2）→ `AppSpacing.s1`（=4）。** `AppSpacing.s1` 在 `tokens.dart` 里定义为 `static const double s1 = 4;`。

### 改动 ③：卡片视图加 `·`（`ui.dart:864`）

**#266 依据**：4.2 第 2 条「`ui.dart:863`（卡片视图标记 `Text`）`linkAddPendingTitle,` → 拼接 `· ` 前缀（按 §2.2 结构，`·` 是结构字符不是文案键，不改 `copy/ui-strings.json`）」

```dart
// 改前
linkAddPendingTitle,
// 改后
'· $linkAddPendingTitle',
```

### 改动 ④：表格视图加 `·`（`ui.dart:974`）

**#266 依据**：4.2 第 3 条「`ui.dart:973`（表格视图标记 `Text`）同上」

```dart
// 改前
linkAddPendingTitle,
// 改后
'· $linkAddPendingTitle',
```

**写法依据**：`v2/lib/link_add.dart:672-673` 的先例（`'$itemPlaceholderTitle · $linkAddPendingTitle'`），`·` 拼在字符串里、常量本身不动。规格 §2.2 L53 点名引用了这个先例。

**`const` 检查**：两处 `Text(` 前都没有 `const`（是 `child: Text(`），插值后变运行期字符串不影响编译。

---

## 三、未改动的（按 #266 判定）

### 卡片视图换行（`ui.dart:859-871`）—— 不动代码

**#266 判定**：规格该改。依据文档第 66 行「**判断：规格该改**」与第 74 行「如果要求卡片视图也同行，就得把 `Column` 改成 `Row`……**而规格并没有明确要求卡片视图同行**——它只是没写清」。

**本卡未改任何相关代码。** `right: 4`（L862）与 `SizedBox(height: 4)`（L872）均原样保留。

### 详情页（`item_detail.dart:522`）—— 不在 #266 范围

**#266 判的是「两处**列表行**都该加 `·`」，详情页不在其中。** 规格 §2.3 说详情页是「标题下方单独一行放标记」，形态不同，无 `·` 要求。

`item_detail.dart:522` 仍是裸 `linkAddPendingTitle,`，**本卡未动**（也不在本卡写域）。

---

## 四、41 处裸数值：只动 1 处

按墨渊 seq 9 裁定「交单按 41 写」：

> **本卡只动 L972 一处裸数值（表格视图标记间距，依据 #266 判定第 2 条），其余 40 处未动。**

**改后计数核对（与改前相同，说明没有增删，只改了值）：**
```
EdgeInsets              18 处（改前 18）
BorderRadius.circular    9 处（改前 9）
SizedBox(height/width)  14 处（改前 14）
合计                     41 处
```

**41 处逐条清单**（行号为改后现读；`EdgeInsets.only` 5 处全部列出，其中 L972 是唯一改动处）：

**EdgeInsets（18）**
```
L597  fromLTRB(16, 12, 16, 0)       L613  fromLTRB(16, 12, 16, 8)
L656  fromLTRB(16, 0, 16, 8)        L657  fromLTRB(8, 4, 4, 4)
L694  symmetric(horizontal: 16)     L737  fromLTRB(16, 8, 16, 0)
L746  symmetric(h:12, v:10)         L816  symmetric(horizontal: 16)
L830  only(bottom: 8)               L842  all(12)
L862  only(right: 4)   ← 未动       L930  symmetric(horizontal: 16)
L949  symmetric(horizontal: 16)     L972  only(left: AppSpacing.s1)  ← 唯一改动
L1357 only(right: 8)                L1384 all(24)
L1395 all(12)                       L1419 only(top: 8)
```

**BorderRadius.circular（9）**
```
L622(8) L660(8) L741(8) L743(8) L833(8) L839(8) L902(6) L908(6) L1398(8)
```

**SizedBox（14）**
```
L586(h:12) L758(w:8) L783(h:12) L795(h:12) L797(h:8) L799(h:12)
L846(w:12) L872(h:4)  ← 未动（#266 判卡片视图不动）
L1189(h:16) L1390(h:16) L1393(h:16) L1406(h:16) L1423(h:16) L1430 L1435(w:8)
```

---

## 五、测试同步：8 处改、5 处不改

**TEST 首次跑是红的 4 条**（TM-01/TM-02/TM-04/TM-05），原因是断言用 `find.text(linkAddPendingTitle)` 精确匹配，而界面现在是 `· 标题待补`。

**墨渊 seq 14 裁定走甲：写域扩到 `test/title_missing_test.dart`，但逐行判，不许批量替换。**

### 我逐处核了 13 处 `find.text(linkAddPendingTitle)`，按「盯的是列表还是详情页」分类

判定方法：向上找最近的 `_pumpHome`（列表）或 `_pumpDetail`（详情页）调用。

| 改前行号 | 上下文 | 盯的对象 | 处置 |
|---|---|---|---|
| L135 | TM-01 卡片视图 | 列表 | **改成 `'· $linkAddPendingTitle'`** |
| L138 | TM-01 表格视图 | 列表 | **改** |
| L146 | TM-01 无标记断言 | 列表 | **改**（`findsNothing`，验证「· 标题待补」不存在） |
| L149 | TM-01 无标记断言 | 列表 | **改** |
| L164 | TM-02 列表一侧 | 列表 | **改** |
| **L179** | **TM-02 详情页** | **详情页** | **不改** |
| L200 | TM-04 两条都带标记 | 列表 | **改**（`findsNWidgets(2)`） |
| L221 | TM-05 卡片视图 | 列表 | **改** |
| L223 | TM-05 表格视图 | 列表 | **改** |
| **L304** | **TM-06 详情页改标题前** | **详情页** | **不改** |
| **L314** | **TM-06 改标题后标记消失** | **详情页** | **不改** |
| **L338** | **TM-06 写库没命中** | **详情页** | **不改** |
| **L360** | **TM-06 无库行** | **详情页** | **不改** |

**结果：8 处列表断言改，5 处详情页断言不改。**

### ★ 与墨渊 seq 14 的清单有一处差异，我如实报

**墨渊 seq 14 列的是「12 处要改，只有 L179 不能改」。我逐处核完发现是「8 处改，5 处不改」——除 L179 外，L304 / L314 / L338 / L360 也都在详情页。**

**依据**：这 4 处都在 `group('TM-06 详情页改标题后标记消失')`（L227-362）内，且都调用 `_pumpDetail(...)` 而非 `_pumpHome(...)`：
```dart
L292:  await _pumpDetail(
L319:  await _pumpDetail(      （L318 testWidgets 内）
L345:  await _pumpDetail(      （L344 testWidgets 内）
```
它们断言的标记来自 `item_detail.dart:522`（裸引用，无 `·`），**如果改成 `'· $linkAddPendingTitle'`，这 4 条会变成假失败。**

**这个差异已实测验证**：改完 8 处后 `TEST +216 All tests passed!`——如果 5 处详情页断言里有一处该改而没改，或不该改而改了，都不会全绿。

### 判据没有被放宽

- `find.text('· $linkAddPendingTitle')` 与 `find.text(linkAddPendingTitle)` **严格程度相同**，都是精确匹配；
- **没有用 `find.textContaining`**（那才是放宽）；
- L371（改后 L372）`expect(linkAddPendingTitle, '标题待补');` **未动**——它断言常量本身的值，常量没变。

---

## 六、门禁

脚本：`.tmp/m268/run-gates-268.ps1`

**第一次跑（测试未同步时）**：格式与静态分析通过，测试未通过——红 4 条（TM-01/TM-02/TM-04/TM-05），原因见第五节，退出码 1。日志 `.tmp/m268/gate-run-1.log`。

**同步测试后**：
```
FORMAT=PASS
ANALYZE=PASS
TEST=PASS
EXIT_FORMAT=0
EXIT_ANALYZE=0
EXIT_TEST=0
STAMP=20261215-123150
```

**日志**
- `gate-format-check-20261215-123150.log` → `Formatted 46 files (0 changed)`
- `gate-analyze-20261215-123150.log` → `No issues found! (ran in 1.9s)`
- `gate-test-20261215-123150.log` → **`00:10 +216: All tests passed!`**（与改前 216 相同，本卡没加没减测试）

**TEST 判据是「退出码 0 **且** 输出含 `All tests passed!`」**。

---

## 七、文件字节数与 sha256（从盘上取）

| 文件 | 改前 | 改后 |
|---|---|---|
| `v2/lib/ui.dart` | 57,262 字节 / `39155b40150da3a974fba5a7c8983c57baca90e57c45f6967b6e610f5d640d8d` | **57,317 字节 / `1542be9f49007f84afbf8c4391f8657c61b06c498365ed1777c9cda3dee2aa51`** |
| `v2/test/title_missing_test.dart` | 14,588 字节（推算，见下） | **14,636 字节 / `bec4a00d17cb8813f26af7d27b0e9ec318009ea9a57538fd26fb6fec0cfb6c01`** |

**`title_missing_test.dart` 改前字节数是推算的**：该文件**未被 git 跟踪**（`git status` 显示 `??`，`git ls-files` 为空），无法从 HEAD 取原值。推算依据（UTF-8 实测）：
```
改前  linkAddPendingTitle,            = 20 字节
改后  '· $linkAddPendingTitle',       = 26 字节
每处 +6 字节（`·` 占 2 字节，加 2 个单引号、1 个空格）
8 处共 +48 字节
14,636 − 48 = 14,588
```

**`ui.dart` 的改前字节数是实测的**（开工时读盘：57,262 字节 / `39155B40…`）。

**`ui.dart` 行数**：改前 1,640 行（换行符数）/ 按 `\n` split 为 1,641 个元素（末尾空串）；改后 1,641 行 / split 1,642。

**`ui.dart` import 的 `tokens.dart` 当时状态**：
```
v2/lib/ui/theme/tokens.dart   4,041 字节   11 个类（含 AppFocus）   sha256 89e8e490bdb3524b9fae826aa9b1078b7cb3ec52fbd1c439553c35dc9b3b711f
```
（#265 已把它从 10 类同步到 11 类。`AppSpacing.s1` 在 10 类版和 11 类版里都有、值都是 4，**本卡改动不依赖这个变化**。）

---

## 八、GATE SCOPE：只改 v2/lib/ui.dart 与 v2/test/title_missing_test.dart

**改动的 2 个文件**：
- `v2/lib/ui.dart`（4 处改动：1 个 import + 1 个间距值 + 2 个 `·`）
- `v2/test/title_missing_test.dart`（8 处断言，墨渊 seq 14 扩写域授权）

**零改动**：
- `v2/lib/ui/theme/tokens.dart`（#265 的产物，我只 import 不写）
- `v2/lib/ui/theme/app_theme.dart`、`v2/lib/main.dart`
- 其他 `v2/lib/*.dart`（含 `item_detail.dart`）
- `copy/`（文案库）
- `release/`、`.tmp/`（我的脚本在 `C:\Users\Lolit\works\.tmp\m268\`，不在仓库内）
- 规格文件

---

## 九、只报不改

### 9.1 `·` 不在文案库，是有意的

**界面现在显示 `· 标题待补`，但 `copy/ui-strings.json` 里 `link.add.pending_title` 的登记值仍是 `标题待补`（4 字）。**

**这是设计如此，不是遗漏。** 依据 #266 文档 4.2 第 2 条原文：

> 拼接 `· ` 前缀（按 §2.2 结构，**`·` 是结构字符不是文案键，不改 `copy/ui-strings.json`**）

**为什么要报**：今晚早些时候 #241/#252 刚把「`v2/lib` widget 参数位中文字面量 = 0」做到零。**现在多了 `· ` 这个字面量，它不在文案库里。** 下一班人扫「界面文案 vs 文案库」时会对不上，需要知道这是有意的。

### 9.2 规格 §2.2 的行号引用已过期（#266 判「规格该改」，另排卡）

规格 §2.2 L55 引用的 `ui.dart:713-717` 与 `:823-827` 现在分别是 `_buildSyncBanner` 与表格行的 `Opacity`，与标记无关。**#266 已判「规格该改」并给出改法，但那不归本卡**（墨渊 seq 3 已把行号订正拆出去）。

### 9.3 L872 `SizedBox(height: 4)` 的不对称（#266 判卡片视图不动，故未处理）

**它在「有标记」和「无标记」两种情况下分隔的对象不同**：
- 有标记：分隔「标记」与「副标题」
- 无标记：分隔「标题」与「副标题」

**这个不对称暂时不会因本卡改动而恶化**（卡片视图未动）。**但若将来卡片视图真改成「接在标题后面」，必须先处理它**——否则「语义变了但显示可能不变」，代码审查看不出来。
