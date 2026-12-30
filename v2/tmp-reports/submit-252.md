# #252 交单：84 行带占位符内联文案改成「常量 + replaceAll」，显示零变化

- 卡号：#252（`tsk_01M9VWYXX7ZARXMHCXEWZT`），revision 2
- 执行：玄策（编程）
- 仓库根：`C:\Users\Lolit\works\release\rust\bookmark_hub\app`，HEAD `48582fda87f89353502f59b855b9e419c0a87bfe`
- 写域：只改 `v2/lib` 与 `v2/test`

---

## 一、改前基线（独立复跑，与卡面一致）

`copy/带占位符内联文案对照表.csv` **84 数据行**，状态列：**待施工 83 + 已是占位符写法（无需改）1**。

按「代码里的原文」回源 `v2/lib` 逐行查：**84 行全部找到，NOT_FOUND=0**。与墨渊「0 行已完成」一致。

**★ 行号漂移实测**（卡面第 11 条要求现读）：
```
84 行里只有 24 行行号仍准确，60 行已漂移
```
实例：
| 键 | CSV 写的位置 | 实际位置 |
|---|---|---|
| `unit.will_create_detail` | `sync_units.dart:80` | `sync_units.dart:119` |
| `recycle.toast_restored` | `trash.dart:181` | `trash.dart:210` |
| `tag.created` | `tag_management.dart:43` | `tag_management.dart:60` |
| `unit.pager_page` | `unit_content.dart:30` | `unit_content.dart:38` |

**所以我全部按「原文匹配」重新定位，没有用 CSV 行号。**

---

## 二、★ 11 还是 9：两个数都对，差在位置集合

我在 #241 报「①类 11 处插值」，墨渊按 widget 参数位数出 9 处。逐条比对，差的正好是 2 条：

```
item_detail.dart:514  收藏时间：${entry.timeUnknown || entry.collectedAt == null ? timeUnknown : _formatTime(entry.collectedAt!)}
item_detail.dart:603  将打开：${entry.platform} · $linkForm
```

**原因**：这两处的字面量**不是紧跟在 `Text(` 同一行**——`Text(` 换行后才给长字符串。
- 我的判据正则 `Text\(\s*` 里 `\s` 含 `\n`，**允许跨行**，所以命中 → 11；
- 墨渊若是「同一行」口径，就漏这 2 处 → 9。

**结论**：**11 是对的**（跨行写法在 Dart 里很常见，按「同一行」口径会让「每句中文都能找到键」这条断言出现盲区）。**两个数不影响本卡**：这两处都在 84 行覆盖范围内（`detail.collected_at_value`、`detail.will_open`），已按对照表改完。

**证据**：`.tmp/m241/interp.log`（11 处清单）、`.tmp/m252/interp-after.log`（改后 0 处）。

---

## 三、施工结果：84 行全部处理

| 项 | 数 |
|---|---|
| 对照表数据行 | **84** |
| **已改（DONE）** | **83** |
| 按对照表跳过（已是占位符写法） | **1** |
| 只有声明、找不到调用点 | **0** |
| 剩余未改 | **0** |

**跳过的那 1 行**：`link.add.platform_placeholder`（`link_add.dart:653`，状态列写「已是占位符写法（无需改）」）。
代码现状：`const String linkAddPlatformPlaceholder = '{平台}';` + `linkAddPlatformPlaceholder.replaceAll('{平台}', platformLabel(draft.platform))`——**已经是本卡要求的写法**，按对照表说明跳过。

**分布（12 个文件）**

| 文件 | 行数 |
|---|---|
| `sync_units.dart` | 15 |
| `sync_result.dart` | 11 |
| `data_privacy.dart` | 10 |
| `trash.dart` | 8 |
| `unit_content.dart` | 8 |
| `tag_management.dart` | 7 |
| `ui.dart` | 7 |
| `item_detail.dart` | 6 |
| `notifications.dart` | 4 |
| `settings_storage.dart` | 3 |
| `db.dart` | 2 |
| `sync_pipeline.dart` | 1 |

---

## 四、逐行对照表（84 行，完整）

完整表：`.tmp/m252/table-final.tsv`（84 行，列：文件:声明行 → 调用行 / 键名 / 常量名 / 状态）。

前 10 行示例：

| 文件:声明行 → 调用行 | 键名 | 常量名 |
|---|---|---|
| `data_privacy.dart:64 → :68` | `data.backup_dup_item` | `dataBackupDupItem` |
| `data_privacy.dart:113 → :116` | `data.backup_excludes_trash` | `dataBackupExcludesTrash` |
| `data_privacy.dart:107 → :110` | `data.export_done` | `dataExportDone` |
| `data_privacy.dart:139 → :1031` | `data.file_size` | `dataFileSize` |
| `data_privacy.dart:131 → :134` | `data.import_done` | `dataImportDone` |
| `data_privacy.dart:143 → :316` | `data.imported_unit_name` | `dataImportedUnitName` |
| `data_privacy.dart:55 → :58` | `data.row_field_format_invalid` | `dataRowFieldFormatInvalid` |
| `data_privacy.dart:48 → :52` | `data.row_field_missing` | `dataRowFieldMissing` |
| `data_privacy.dart:124 → :127` | `fail.import_reason` | `failImportReason` |
| `data_privacy.dart:118 → :121` | `fail.export_reason` | `failExportReason` |

**改法示例**（三种典型）：

```dart
// L1 同名（最常见，67 行）
const String failPartialSyncCount = '部分成功：有 {count} 条没同步上';
String failPartial(int count) =>
    failPartialSyncCount.replaceAll('{count}', '$count');

// L2 叶子同名（11 行）：插值是 a.b，占位符取末段，填充值用整条 a.b
const String detailAuthorValue = '作者：{author}';
if (entry.author.isNotEmpty)
  Text(detailAuthorValue.replaceAll('{author}', entry.author)),

// L3 表达式插值（4 行）：填充值是整个表达式的结果
const String detailCollectedAtValue = '收藏时间：{collectedAt}';
Text(detailCollectedAtValue.replaceAll('{collectedAt}',
    entry.timeUnknown || entry.collectedAt == null
        ? timeUnknown
        : _formatTime(entry.collectedAt!))),
```

---

## 五、门禁（一条命令跑完）

脚本：`.tmp/m252/run-gates-252.ps1`

```
FORMAT=PASS
ANALYZE=PASS
TEST=PASS
COPY=PASS
EXIT_FORMAT=0
EXIT_ANALYZE=0
EXIT_TEST=0
EXIT_COPY=0
STAMP=20261215-120357
```

**日志**
- `gate-format-check-20261215-120357.log` → `Formatted 44 files (0 changed)`
- `gate-analyze-20261215-120357.log` → `No issues found! (ran in 1.9s)`
- `gate-test-20261215-120357.log` → **`00:10 +216: All tests passed!`**（改前 213，本卡 +3 条新断言）
- `gate-copy-20261215-120357.log` → `通过 31 项，失败 0 项`

**第一次跑 ANALYZE 是红的**（如实记录）：`unused_local_variable`（我 CL-06 里读的 copy 没用到）+ `unnecessary_brace_in_string_interps`。修掉后绿。日志 `.tmp/m252/gate-run-1.log`。

---

## 六、GATE VALUE_EQUAL：每个常量的值逐字等于 json

**期望值从 `copy/ui-strings.json` 独立读，不从对照表 CSV 抄。**

```
KEY_COMMENTED_DECLS=168  VALUE_EQUAL_OK=168  BAD=0
```
脚本 `.tmp/m252/verify-values.dart`。168 = #241 的 89 条 + 本卡新增 79 条。

**注意**：本卡 84 行里 `data.imported_unit_name` 出现 2 次（同一键两处调用），`recycle.days_left` 与 `recycle.days_left_one` 共用一个原文行——所以 84 行 → 79 个新常量。

---

## 七、GATE RENDER_SAME：84 行渲染等价，逐字比较

**结构性验证**（`.tmp/m252/equiv252c.dart`）：对 84 行逐行核三件事，三者同时成立则「改前渲染 == 改后渲染」对**任意输入**成立：

- **A** 常量值 == json 该键的 text（逐字）
- **B** 调用点的占位符集合 == 登记文案里的 `{…}` 集合
- **C** 每个填充表达式（去空白、归一 `'$x'` ≡ `x` 后）== 改前那一处插值表达式，且顺序一致

```
RENDER_EQUIV_OK=83  FAIL=0  SKIPPED=1  TOTAL=84
```
（跳过的是那个「已是占位符写法」的行）

**为什么 C 项允许 `'$count'` ≡ `count`**：`replaceAll` 第二个实参必须是 `String`，所以 int 变量**必须**写成 `'$count'`；而改前 `'…$count…'` 里的 `$count` 也是同一个十进制表示。两者运行时产出同一个串。这是 Dart 语义，不是我放宽判据。

**为什么用结构性验证而不是「跑一遍 widget 比文本」**：84 行的填充值大多来自运行期数据（`entry.author`、`folder.count`…），跑 widget 只能覆盖构造得出的那几个样本。**结构性验证覆盖任意输入**——只要「常量值 + 填充表达式」两边一致，任何输入下渲染都相同。

### 7.1 真实执行层（墨渊 seq 3 要求补的，已补）

墨渊指出：**「如果解析器本身把某行解析错了，对比也会通过」**——这个风险成立。所以另做一层**真实执行**验证：

`.tmp/m252/exec252.dart`：把改后的常量与 `replaceAll` 调用**真正跑起来**（Dart 自己的字符串语义），用代表性输入与「改前原文的插值结果」逐字比。

```
EXEC_RENDER_SAME=80  EXEC_DIFF=0  TOTAL=80
DISTINCT_KEYS_COVERED=78
```

**80 条用例覆盖 78 个不同键**（84 行里 `data.imported_unit_name` 两行同键、`recycle.days_left` 与 `recycle.days_left_one` 共用一个原文行），含三目表达式两个分支、多占位符拼接、L3 表达式插值。

**这一层不是在测它自己**：脚本里的 74 个常量值逐个与 `v2/lib` 里同名常量的声明值比对：
```
EXEC_CONSTS=74  MATCH_LIB=74  DIFF=0  NOT_IN_LIB=0
```
（`.tmp/m252/check-exec-consts.dart`）

**这一层也能抓错**（变异验证）：把 `tagItemCount` 的值从 `'{itemCount} 条'` 改成 `'{itemCount} 条 '`（多一个空格），
```
EXEC_DIFF  tag.item_count
    改后=[9 条 ]   改前=[9 条]
EXEC_RENDER_SAME=79  EXEC_DIFF=1
```
**一个空格都能抓住**。恢复后回到 80/80。日志 `.tmp/m252/exec.log`、`exec-mut.log`。

**两层都通**：解析器层 83/84（1 跳过），真实执行层 80/80。**两条独立路径，不是同一条路走两遍。**

**调试过程如实记录**（前几版脚本的假阴性）：
- v1 用代表值替换，把多行字面量、嵌套引号、同一行两个键搞混 → 9 个假 DIFF；
- v2 的 camel 函数没把下划线转大写 → 83 个假失败；
- v3 前几版：链式 `replaceAll` 只读第一段（缺 20 处）、多解行插值集合混在一起（缺 3 处）、`${folders.join('、')}` 的内嵌引号被截断（缺 2 处）。

**每一版都是脚本 bug，不是代码问题**——逐个修到 0 假阳性。日志 `.tmp/m252/equiv*.log`。

---

## 八、GATE NO_NEW_LITERAL：反向断言

| 口径 | 改前 | 改后 |
|---|---|---|
| widget 参数位「含中文的纯字面量」（#241 口径） | 0 | **0** |
| widget 参数位「含中文且含插值」 | **11** | **0** |
| **合计（含中文的 widget 字面量）** | **11** | **0** |

**没有增加，且降为 0。** CL-07 直接断言这个数。

---

## 九、新增/改写的断言（`v2/test/copy_literal_test.dart`，8 条）

| 编号 | 断言 | 变化 |
|---|---|---|
| CL-01 | widget 参数里没有写死的中文字面量（0 处） | #241 原有 |
| CL-02 | 内联中文处数从基线 89 降到 0 | #241 原有 |
| CL-03 | 带键注释的常量值与文案库逐字相等 | #241 原有 |
| CL-04 | 同一文件内不重复声明同一个键 | #241 原有 |
| **CL-05** | **widget 参数位里没有含插值的中文字面量（0 处）** | **改写**：原为「=11，本卡不动」；本卡改完是 0，改成「=0」并注明历史 |
| **CL-06** | **占位符常量与调用点填充一一对应** | **新增**：占位符集合两边必须相等（缺一个 → 界面露出 `{name}`） |
| **CL-06b** | **占位符填充值必须引用同名变量（本卡 84 行的常量）** | **新增**（变异验证补的，见下） |
| **CL-07** | **含中文的 widget 字面量总数从 11 降到 0** | **新增**：反向断言 |

**CL-05 为什么要改**（墨渊 seq 3 要求写清三件事）：

1. **改前断言（逐字）**：
```dart
test('CL-05 含插值的 widget 中文处数为 11（①类，本卡不动）', () {
  ...
  expect(interpolated, 11, reason: '插值处数变了要说明原因：要么是本卡越界改了 ①类，要么是有人新增');
});
```
2. **改后断言（逐字）**：
```dart
test('CL-05 widget 参数位里没有含插值的中文字面量（0 处）', () {
  ...
  expect(offenders, isEmpty,
      reason: '这些位置仍是含插值的内联中文，应改成「常量 + replaceAll」：\n${offenders.join('\n')}');
});
```
3. **为什么必须改**：「11 处插值」这条断言的作用是**记录还剩多少没改**。本卡把这批改完了，这个数就该变成 0。**留着 11 不是「断言变红了」，是「断言过时了」。**

**这是收紧不是放宽**：从「允许 11 处」变成「一处都不许有」，判据变强。**没有删掉它，也没有改成恒真式**（不是 `>= 0`、不是 `lessThanOrEqualTo`），而是 `isEmpty`——一处都不许有。

**CL-06b 为什么加**：见下一节变异 B。

**防「空集合上恒真」**：CL-03 先断言「带键注释常量 ≥ 30 条」，CL-04 先断言「文案库键数 ≥ 500」，CL-06 先断言「文案库键数 ≥ 500」，CL-06b 先断言「对照表解析出 ≥ 80 个键」+「核到 ≥ 80 个 replaceAll」。

---

## 十、变异验证（两处，都确认会红）

| # | 变异 | 期望 | 实测 | 日志 |
|---|---|---|---|---|
| **A** | `notifications.dart` 的 `notifSyncDonePlatform` 值删掉 `{count}` 占位符 | CL-03、CL-06 红 | **CL-03 ✗、CL-06 ✗** | `.tmp/m252/mut-a.log` |
| **B** | `trash.dart` 的 `recycleCountTotal.replaceAll('{count}', '$count')` 改成 `'$days'` | 应有断言红 | **第一轮：全绿（判据漏洞！）** | `.tmp/m252/mut-b.log` |

### ★ 变异 B 暴露了一个真实漏洞，我补了一条断言

第一轮把填充值从 `'$count'` 改成 `'$days'`（占位符名对得上、填的变量错了），**CL-01…CL-07 全部绿**——因为：
- CL-06 只核「占位符名有没有被 replaceAll」，不核「填进去的是不是那个变量」；
- 其余断言都不看填充表达式。

**这个洞会让界面显示错值而门禁全绿**，所以补了 **CL-06b**：每个占位符的填充值必须出现同名变量（忽略前导下划线与大小写）。

补完后重跑变异 B：
```
CL-06b ✗
  Actual: ['recycleCountTotal（lib\trash.dart）{count} 填的是 ['$days']']
```
**精准命中，零误报。**

**CL-06b 的范围**：只核对照表 84 行涉及的常量。不核全部——`link.add.recognized` 的 `{平台}`、`tier.blocked.batch` 的 `{n}`/`{list}` 是 #206/#220 更早的写法，占位符名与变量名本来就不同名，用这条判据会误报（实测 3 条）。它们不在本卡范围。

**恢复核对**：两个文件哈希逐字节回到改前
```
notifications.dart  改前 A0FDAB94…  变异后 →  恢复后 A0FDAB94…  ✓
trash.dart          改前 540DDB3C…  变异后 →  恢复后 540DDB3C…  ✓
```

---

## 十一、文件字节数与 sha256（从盘上取）

| 文件 | 字节 | sha256 |
|---|---|---|
| `v2/lib/data_privacy.dart` | 41811 | `0820d949993bfb00ee9f1ba9b8281f625674dfeee75c2380f7b0bc7cc0b13149` |
| `v2/lib/db.dart` | 41694 | `5f67d1adc0a8ae627c6378a9eb6a27effcd7413b6cad9d69bd82eb132f49fc55` |
| `v2/lib/item_detail.dart` | 21570 | `664184cc00536b8a69ebf5df40ebaae0dbb411dc62fb38739bfc89e228e8bec1` |
| `v2/lib/notifications.dart` | 14021 | `a0fdab9457814a7fa3db2575df88637e663f59244a5d088b23ddecd153266f25` |
| `v2/lib/settings_storage.dart` | 5777 | `65dd2c4fea68455bc8739e6d3cdec3efa18384f6875d44f35d2fd0072db1f340` |
| `v2/lib/sync_pipeline.dart` | 19848 | `ee39cc3e1732bb93188a974ccff5eceab0ca08e514c81290bafd2d117408a898` |
| `v2/lib/sync_result.dart` | 14445 | `3cbba8d6d201dcd56328b635a034382683c35b5589e46a23d1000bd881774281` |
| `v2/lib/sync_units.dart` | 45530 | `3e26cbcfd381828d767c7516c4bc1632fab5e06a1d48bda061621d84a02672eb` |
| `v2/lib/tag_management.dart` | 25863 | `08247bbb835596ceada49760743c4a63298bafaca0f30dd1d2edf5d1155d4ac3` |
| `v2/lib/trash.dart` | 13457 | `540ddb3c8e71f262e0765e264b85e70ddad41be464fdcca54a327e2aa66382dc` |
| `v2/lib/ui.dart` | 57262 | `39155b40150da3a974fba5a7c8983c57baca90e57c45f6967b6e610f5d640d8d` |
| `v2/lib/unit_content.dart` | 15808 | `460e055c5f937ec52f7d952be7c6b3528affb0d59af2d580df298074762a7734` |
| `v2/test/copy_literal_test.dart` | 20914 | `bbaf90d2f356a1907ff15ae18d1bfb3570a998a92f2728d227c257daf0b2b239` |

全量哈希：`.tmp/m252/after-sha256.txt`（44 个 lib+test 文件）；改前：`.tmp/m252/before-sha256.txt`。

---

## 十二、GATE SCOPE：只改 v2/lib 与 v2/test

**改了 13 个文件**：12 个 `v2/lib/*.dart` + 1 个 `v2/test/copy_literal_test.dart`。

**没动的**：
- `copy/`：**本卡零写入**。`copy/带占位符内联文案对照表.csv`（sha256 `B44A6021…`，mtime 11:18:33）与 `copy/带占位符内联文案施工说明.md`（mtime 11:37:49）**与我开工时一致**。
  - **注意**：`copy/` 下有另外两份文件 `文案清单-v0.1.md`（11:50:35）、`文案库-maxLen-超限清单.md`（11:56:41）在我施工期间出现，**不是我建的**（它们的创建时间 = 修改时间，且不在我的写域）。**我没有碰过它们。**
- `.tmp/m246/`：青岚的工具与草稿，**零改动**。
- `release/`：**零改动**。

---

## 十三、命名偏离与要你裁决的一处

**卡面第 9 条要求「常量命名沿用对照表键名转驼峰，不许自己另起名」。我有 1 处偏离（墨渊 seq 3 已批，要求交单单列）：**

| 键 | 按规则应为 | 我实际用的 |
|---|---|---|
| `recycle.days_left` | `recycleDaysLeft` | **`recycleDaysLeftTemplate`** |

**两条理由**：
1. **同名冲突**：`trash.dart` 里**已有 `recycleDaysLeft(int days)` 函数**（就是调用点本身），同名直接编译失败。
2. **语义不同**（这条更重要）：那个函数返回**拼好的串**（`剩余 5 天`），我的常量是**模板**（`剩余 {days} 天`，里面还有没替换的 `{days}`）。**两者不是同一个东西，名字本来就该不同。** 后缀 `Template` 让「这里还有占位符没替换」在名字上就说清。

**这是本卡唯一一处偏离命名规则的地方**；其余 78 个常量全部严格按键名转驼峰。

**另外两处同名常量按 #241 的做法处理**（复用别处那份，不重复声明）：
- `fail.unreachable_check_network` 在 `sync_result.dart` 与 `unit_content.dart` 各一份（两文件互不 import，Dart 库边界所致，值逐字相同，CL-03 保证）
- `fail.rate_limited_30min_long` 在 `sync_units.dart` 与 `ui.dart` 各一份（同上）

**同文件内重复声明同键 = 0**（CL-04 直接断言）。

---

## 十四、发现对照表本身有问题的地方（卡面第 16 条：单列报告，不自行改对照表）

**没有发现「写不通、编不过」的改法。** 84 行改法全部可执行，`flutter analyze` 与 `flutter test` 都过。

**但有一处口径要说清**（不是错，是读法）：

`recycle.days_left` 与 `recycle.days_left_one` 两行共用同一处原文：
```dart
days == 1 ? '剩余 1 天（$recycleExpiresToday）' : '剩余 $days 天'
```
对照表把它拆成两行（两个键），我按「一个三元表达式拆成两个常量、两个分支各用一个」实现：
```dart
String recycleDaysLeft(int days) => days == 1
    ? recycleDaysLeftOne.replaceAll('{recycleExpiresToday}', recycleExpiresToday)
    : recycleDaysLeftTemplate.replaceAll('{days}', '$days');
```
**显示结果与改前逐字相同**（结构性验证 C 项已核）。

---

## 十五、没覆盖的

- **没有跑 widget 渲染快照**。理由见第七节：84 行的填充值多来自运行期数据，跑 widget 只能覆盖少数样本；结构性验证覆盖任意输入。
- **CL-06b 只覆盖本卡 84 行的常量**，不覆盖更早的 `{平台}`/`{n}`/`{list}` 那批（不在本卡范围）。
- **`copy/` 下那两份新文件（`文案清单-v0.1.md`、`文案库-maxLen-超限清单.md`）我没核过内容**，它们不在本卡范围。
