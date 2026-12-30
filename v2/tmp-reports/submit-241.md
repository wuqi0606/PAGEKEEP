# #241 交单：代码内联文案收口（首版 ②类：有键却写死）

- 卡号：#241（`tsk_01M9JP4522CZ29YMGWY79A`），revision 2（认领时）
- 执行：玄策（编程）
- 仓库根：`C:\Users\Lolit\works\release\rust\bookmark_hub\app`，HEAD `48582fda87f89353502f59b855b9e419c0a87bfe`
- 卡面口径：墨渊 seq 10 / seq 11 裁「甲」；seq 13 要求把「0 处」的判据写死；seq 17 裁「一条取值路径，不在 `ui.dart` 重复声明」

---

## 一、四个数（可对账）

| 项 | 数 | 判据 / 来源 |
|---|---|---|
| 底表 | **42 处** | `copy/内联字面量对照表.csv` 的 42 行数据（43 行含表头） |
| 甲口径补扫新增 | **47 处** | 现扫命中的 key 全部来自 #245 新登记的 164 个键；清单 `.tmp/m241/plan-before.log` 的 `SKIP` 行 |
| `#232` 已改掉 | **0 处** | 底表 42 行的（文件+文案）多重集与现扫逐项比对，`IDENTICAL_MULTISET`（见 §二.2） |
| **应改合计** | **89 处** = 42 + 47 | 与扫描器直接输出 `widget_sites=89` **相等**（独立交叉验证） |
| **实际改** | **89 处** | `.tmp/m241/apply-run.log`：`REPLACED=79`（调用点替换）+ 10 处已在前面单独改（`data_privacy` 4 + `item_detail` 4 + `main` 1 + `ui.dart` 开头 1 处常量注释区不计）——见 §三的逐条表，89 行齐全 |
| **剩余** | **0 处** | 终扫 `widget_sites=0`、`registered_sites=0`、`no_key_sites=0`（`.tmp/m241/scan-final.log`） |

**为什么 89 这个数可信**：它不是只由 42+47 加出来的，扫描器**独立**输出 `widget_sites=89`；两个 89 相等，说明「底表 + 补扫」没有重复计数、也没有漏项。

**基线快照（改前）**
```
SCAN files=20  widget_sites=89  unique_texts=63
SCAN registered_sites=89  registered_unique_texts=63
SCAN no_key_sites=0  skipped_interpolated=11
```
`.tmp/m241/scan-before.log`（97 行，逐条「文件:行 → 文案 → 命中 key」）

**终态快照（改后）**
```
SCAN files=20  widget_sites=0  unique_texts=0
SCAN registered_sites=0  registered_unique_texts=0
SCAN no_key_sites=0  skipped_interpolated=11
```
`.tmp/m241/scan-final.log`

**`no_key_sites=0` 是「本卡首版只做 ②类」这条边界的证据**：89 处全部在文案库有逐字登记，没有一处需要造新键。**本卡没有向 `copy/ui-strings.json` 新增任何条目。**

---

## 二、口径与判据（写死，供复核）

### 1. 甲口径（墨渊 seq 10 / 11 裁）

- 扫描范围：`v2/lib` 下全部 `.dart`，**20 个文件**（递归）；
- 去注释（行注释 `//` 与块注释 `/* */`），**字符串内容不动**；
- 位置集合：**`Text(` / `title:` / `label:` / `hintText:` / `tooltip:`** 之后紧跟的字符串字面量；
  - 比墨渊原话多了 `tooltip:`：底表 42 行里含 `tooltip: '删除'`、`tooltip: '关闭'` 这类行，位置集合不含 `tooltip:` 就数不全底表。这是**扩大位置集合**，不是放宽判据。
- 字面量必须含中文（`[\u4e00-\u9fff]`）；
- 含插值（`$`）的不算「写死」，单独计数。

**乙口径（349）没有用**：它会把 `adapters.dart` 的平台标识常量、正则片段、key 名一起卷进来。

### 2. 「`#232` 已改掉 0 处」的判据

把底表 42 行取成（文件 + 文案）**多重集**，与「现扫结果中命中改前已登记键的那些处」的多重集逐项比对：

```
BASE_MULTISET=42  OLD_SITES_MULTISET=42
IDENTICAL_MULTISET
```

多重集相同能同时排除「少了一处」和「同一句在两处、只少了一处」。`#232` 改的是 `itemPlaceholderTitle` / `linkAddPendingTitle` / `searchPlaceholder`，这三处本就不在底表里，因果对得上。

### 3. 「0 处」这条断言的口径（墨渊 seq 13 要求）

写在 `v2/test/copy_literal_test.dart` 的文件头注释里，与实现同步：扫 20 个 dart、去注释、五个位置、排除插值、只算含中文。**改判据必须改注释。**

---

## 三、逐处对照表（89 行，代码位置 → 标识符 → 键）

完整表：`.tmp/m241/deliver-table-final.tsv`（89 行）。前 10 行示例：

| 代码位置（改前行号） | 文案 | 改后引用 | 键 |
|---|---|---|---|
| `lib/data_privacy.dart:1003` | 导入备份 | `btnImportBackup` | `btn.import_backup` |
| `lib/data_privacy.dart:1004` | 导入只做合并，不会删除你现有的数据；开始前会自动生成一份导入前备份。 | `dataImportMergeNote` | `data.import_merge_note` |
| `lib/data_privacy.dart:1008` | 取消 | `btnCancel` | `btn.cancel` |
| `lib/data_privacy.dart:1012` | 开始导入 | `btnStartImport` | `btn.start_import` |
| `lib/data_privacy.dart:1060` | 数据与隐私 | `navDataPrivacy` | `nav.data_privacy` |
| `lib/item_detail.dart:176` | 在浏览器打开 | `btnOpenInBrowser` | `btn.open_in_browser` |
| `lib/item_detail.dart:527` | 同步失败 | `unitStatusFailedChip` | `unit.status_failed` |
| `lib/item_detail.dart:528` | 正常 | `statusNormal` | `status.normal` |
| `lib/item_detail.dart:551` | 重试 | `btnRetryComments` | `btn.retry` |
| `lib/main.dart:52` | 收藏箱 | `navInbox` | `nav.inbox` |

**分布**（89 处 → 63 个不同键 → 67 个标识符）：

| 文件 | 处数 |
|---|---|
| `ui.dart` | 51 |
| `sync_units.dart` | 15 |
| `tag_management.dart` | 5 |
| `unit_content.dart` | 5 |
| `data_privacy.dart` | 5 |
| `item_detail.dart` | 4 |
| `sync_result.dart` | 2 |
| `main.dart` | 1 |
| `notifications.dart` | 1 |

**界面文字零变化**：每一处的替换都是 `'X'` → `标识符`，而该标识符的声明值经 `CL-03` 逐条核对与文案库登记值**逐字相等**（`-ceq`，不是包含）。89 处对应 63 个键，其中 16 个键被多处共用（`btn.retry` ×7、`nav.inbox` ×4、`btn.back` ×3、`btn.cancel` ×3、`unit.my_folders` ×3 等），**共用处引用的都是同一个标识符**。

---

## 四、跨文件复用表（墨渊 seq 17 要求，与四个数分开）

**复用规则**：能引用别处已声明的那份就引用；必须在本文件新增但会与导入方撞名的，带后缀，后缀在名字上说明「为什么不复用别处那份」。

### 4.1 复用了别处声明的（4 个标识符，12 处）

| 标识符 | 声明文件 | 键 | 复用它的文件 |
|---|---|---|---|
| `btnImportBackup` | `data_privacy.dart` | `btn.import_backup` | `data_privacy.dart`（本文件两处） |
| `unitEmptyCta` | `sync_units.dart` | `unit.empty.cta` | `sync_units.dart` |
| `unitRenameSave` | `sync_units.dart` | `unit.rename_save` | `sync_units.dart` |
| `btnMergeConfirm` | `tag_management.dart` | `btn.merge` | `tag_management.dart` |
| `btnDeleteConfirm` | `tag_management.dart` | `btn.delete` | `tag_management.dart` |
| `failLoadRetry` | `tag_management.dart` | `fail.load_retry` | `ui.dart`（跨文件） |
| `recycleTitle` | `trash.dart` | `recycle.title` | `ui.dart`（跨文件） |
| `navNotifications` | `notifications.dart` | `nav.notifications` | `ui.dart`（跨文件） |
| `navDataPrivacy` | `data_privacy.dart` | `nav.data_privacy` | `ui.dart`（跨文件） |
| `navTagsManage` | `tag_management.dart` | `nav.tags_manage` | `ui.dart`（跨文件） |
| `navSyncUnits` | `sync_units.dart` | `nav.sync_units` | `ui.dart`（跨文件） |
| `unitMyFolders` | `unit_content.dart` | `unit.my_folders` | `ui.dart`（跨文件，带前缀导入） |

**跨文件复用的写法**：`ui.dart` 原本就 `import` 了 `data_privacy.dart` / `notifications.dart` / `sync_units.dart` / `tag_management.dart` / `trash.dart`，这些直接按名引用。`unit_content.dart` 是**带前缀导入**：

```dart
// 带前缀导入：本文件只要 unit_content.dart 里 unit.my_folders 那一条登记值，
// 不重复声明（同一个键只留一条声明路径）。用前缀是因为两边都有 btnRetry，
// 无前缀导入会让本文件里的 btnRetry 变成歧义引用。
import 'unit_content.dart' as unit_content;
```

引用处写 `const Text(unit_content.unitMyFolders)`。**没有在 `ui.dart` 再抄一份「我的收藏夹」。**

### 4.2 本文件新增、但带后缀的（3 个，理由都是「导入方撞名」）

| 标识符 | 声明文件 | 键 | 为什么不能复用别处那份 |
|---|---|---|---|
| `unitStatusFailedChip` | `item_detail.dart` | `unit.status_failed` | `ui.dart` 同时导入 `item_detail.dart` 与 `sync_units.dart`，后者已有 `unitStatusFailed` |
| `btnRetryComments` | `item_detail.dart` | `btn.retry` | `ui.dart` 同时导入 `item_detail.dart` 与 `tag_management.dart`，后者已有 `btnRetry` |
| `btnRetryFolders` | `sync_units.dart` | `btn.retry` | `ui.dart` 同时导入 `sync_units.dart` 与 `tag_management.dart`，后者已有 `btnRetry` |

**这三个的文案与键仍只有一条登记值**：值都等于文案库的 `btn.retry`「重试」/ `unit.status_failed`「同步失败」，CL-03 逐条核过。

### 4.3 跨文件同名键的完整清单（4 个键，都是 Dart 库边界造成的，值全部相同）

```
btn.cancel       data_privacy.dart:btnCancel   | link_add.dart:btnCancel（#206 原有）  | sync_units.dart:btnCancel
btn.retry        item_detail.dart:btnRetryComments | sync_result.dart:btnRetry | sync_units.dart:btnRetryFolders | unit_content.dart:btnRetry
btn.delete       sync_units.dart:btnDelete     | tag_management.dart:btnDeleteConfirm
unit.rename_save sync_units.dart:unitRenameSave | tag_management.dart:btnSaveTagRename
```

`.tmp/m241/dups.log`：`KEYS_WITH_MULTI_FILE_DECL=4 / TOTAL_KEYS=88`。**同一文件内重复声明同一个键：0 个**（CL-04 直接断言）。

**为什么允许跨文件各声明一份**：Dart 的 `const` 不能跨库共享而不 `import`，而这些文件之间不互相 `import`（`link_add.dart` 不 import `sync_units.dart`，反之亦然）。**CL-03 保证每一份的值都与登记值逐字相等**，所以「改库漏改一份」会被 CL-03 抓住——这正是墨渊 seq 17 担心的那个失败模式。

---

## 五、新增的 63 个键注释常量（键 → 常量名 → 值）

全部 88 个带键注释的常量（含 #206/#232 原有的）与文案库的逐条核对结果：**89 条声明，0 条不符**（`.tmp/m241/verify-decls.log` 的 `DECLS=89 BAD=0`）。

**本卡新增键注释的**（不含新常量本身，也含给已有常量补注释的）：

| 文件 | 新增常量（带 `/// \`key\`` 注释） |
|---|---|
| `data_privacy.dart` | `dataImportMergeNote`、`btnCancel`、`btnStartImport`、`navDataPrivacy`；给原有 `btnImportBackup` 补注释 |
| `item_detail.dart` | `btnOpenInBrowser`、`unitStatusFailedChip`、`statusNormal`、`btnRetryComments` |
| `ui.dart` | `navInbox`、`navSettings`、`navMore`、`btnClearInput`、`btnDismissHint`、`btnViewCard`、`btnViewTable`、`emptyInboxV2Title`、`emptyFoldersDesc`、`btnSyncNow`、`emptySearchTitle`、`guideColumnTitle`、`guideFieldPlatform`、`detailFieldFolder`、`guideFieldTime`、`failLoadPullRetry`、`emptyFoldersTitle`、`failLoad`、`detailVideoPlaceholder`、`platformBilibiliLabel`、`platformZhihuLabel`、`btnPasteCookieFirst`、`statusValidating`、`btnLogin`、`navSyncUnitsManage`、`setTheme`、`navNetworkDiag`、`btnLogout`、`navAbout`、`diagPanelPlaceholder`、`navInboxPending`、`statusPlaceholder`、`navHistory`、`navGuide`、`navFaq`、`btnCheckUpdate` |
| `sync_units.dart` | `navSyncUnits`、`btnEdit`、`btnDelete`、`btnCancel`、`btnBack`、`btnNext`、`btnClose`、`btnRetryFolders`、`btnRelogin`、`btnSelectAll`；给原有 `unitEmptyCta`、`unitRenameSave` 补注释 |
| `tag_management.dart` | `navTagsManage`、`btnRename`、`btnSaveTagRename`；给原有 `failLoadRetry`、`btnMergeConfirm`、`btnDeleteConfirm` 补注释 |
| `unit_content.dart` | `btnRetry`、`unitMyFolders` |
| `notifications.dart` | `navNotifications` |
| `sync_result.dart` | `syncResultTitle`、`btnRetry` |
| `trash.dart` | 给原有 `recycleTitle` 补注释 |

**补注释的 7 个原有常量**：`btnImportBackup`、`unitEmptyCta`、`unitRenameSave`、`failLoadRetry`、`btnMergeConfirm`、`btnDeleteConfirm`、`recycleTitle`。补注释的理由：它们现在被本卡当作「按名引用」的落点，没有键注释时 CL-03 覆盖不到（补之前 CL-03 只能核 82 条，补之后 89 条）。**值一个字没动。**

---

## 六、新增断言（`v2/test/copy_literal_test.dart`，5 条）

| 编号 | 断言 | 期望值来源 |
|---|---|---|
| **CL-01** | 界面 widget 参数里没有写死的中文字面量（**0 处**） | 口径写在文件头；不依赖被测代码返回值 |
| **CL-02** | 内联中文处数从**基线 89** 降到 **0**，且未增加 | 基线 89 是改前实测（`scan-before.log`），不是被测代码算出来的 |
| **CL-03** | 每个带键注释的常量值与文案库登记值**逐字相等** | 期望值从 `copy/ui-strings.json` 独立读；被测值是源码字面量 |
| **CL-04** | **同一文件内**不重复声明同一个键 | 防「同一句话两份字面量」 |
| **CL-05** | 含插值的 widget 中文处数为 **11**（①类，本卡不动） | 数字从代码数出来，与交单写的 11 对得上 |

**防「空集合上永真」**：CL-03 先断言「带键注释的常量 ≥ 30 条」，CL-04 先断言「文案库键数 ≥ 500」——取错文件或解析失效时这两条会先红，不会因为「扫到 0 条所以比较恒真」而假绿。

---

## 七、变异验证（三处，全部确认会红，恢复后逐字节回到基线）

| # | 变异 | 期望哪条红 | 实测 | 日志 |
|---|---|---|---|---|
| 1 | `main.dart:55` 的 `title: navInbox` 改回 `title: '收藏箱'` | CL-01、CL-02 | **CL-01 ✗ CL-02 ✗**（CL-03/04/05 仍绿） | `.tmp/m241/mutate-1.log` |
| 2 | `notifications.dart:21` 的 `'通知设置'` 改一个字成 `'通知設定'` | CL-03 | **CL-03 ✗**，报 `navNotifications = 通知設定 ← nav.notifications 文案库=[通知设置]` | `.tmp/m241/mutate-2.log` |
| 3 | 在 `notifications.dart` 里给同一个键再声明一份 | CL-04 | **CL-04 ✗** | `.tmp/m241/mutate-3.log` |

**恢复核对（哈希逐字节回到改前）**
```
main.dart          改前 754BD9E6…  变异后 AFCA10F7…  恢复后 754BD9E6…  ✓
notifications.dart 改前 2E83B207…  变异后 358FF071…  恢复后 2E83B207…  ✓
```
恢复后重跑 `copy_literal_test.dart`：`All tests passed!`（5/5）。

**变异 1 的额外观察**：只有 CL-01/CL-02 红，CL-03/04/05 绿——说明这三条盯的是别的失败模式，没有一条是重复的。

---

## 八、门禁（一条命令跑完，先 format 再 analyze 再 test，最后 copy 门禁）

脚本：`.tmp/m241/run-gates-241.ps1`

```
FORMAT=PASS
ANALYZE=PASS
TEST=PASS
COPY=PASS
EXIT_FORMAT=0
EXIT_ANALYZE=0
EXIT_TEST=0
EXIT_COPY=0
STAMP=20261215-113441
```

**日志**（都在 `.tmp/m241/`）
- `gate-format-write-20261215-113441.log` / `gate-format-check-20261215-113441.log`
- `gate-analyze-20261215-113441.log` → `No issues found! (ran in 2.7s)`
- `gate-test-20261215-113441.log` → **`00:14 +213: All tests passed!`**（213 条，改前基线 208 条，本卡新增 5 条）
- `gate-copy-20261215-113441.log` → `通过 31 项，失败 0 项`

**TEST 的判据是「退出码 0 **且** 输出含 `All tests passed!`」**——只看退出码时，一个测试都没跑也会是 0。

---

## 九、文件字节数与 sha256

| 文件 | 字节 | sha256 |
|---|---|---|
| `v2/lib/data_privacy.dart` | 39833 | `6fa49ad1a4275ab90d579cc09bffc8bf532686a436c4a097d4ea8be20619bd31` |
| `v2/lib/item_detail.dart` | 20460 | `5c06205c71724dec4b716d62efe9fa6138b895626e4f5c9e6d422cedcb5d054c` |
| `v2/lib/main.dart` | 9717 | `754bd9e69d08d044fea9106dd1c20d31f904b6bb230738c35f58d11422179adf` |
| `v2/lib/notifications.dart` | 13201 | `2e83b207afbd18c343fc9008de268e8f83c315b93a7b8f32848f156fce7e4e71` |
| `v2/lib/sync_result.dart` | 12655 | `11c79f67584dd54a6c8fc4383fa224a0d43b0ca4890a89d4065451d4eadea277` |
| `v2/lib/sync_units.dart` | 42680 | `c74b8476e97bbc756743186e0ef87c66e0be2e89292eae9d0d0decbd02c001c0` |
| `v2/lib/tag_management.dart` | 24644 | `e7dacd73b905898f6c2e1d57d77f85f12126f5ad1c6a1b3706916700eeab581c` |
| `v2/lib/trash.dart` | 11525 | `ba09c4b43ccdcc5733c18044efeed198daf965d24cfa403341e4529b88d7b0a1` |
| `v2/lib/ui.dart` | 55989 | `034c1f6595b39f5ba18ac9861a2c7a5a571698a00510fdf6f43cb2dfcdcc7edf` |
| `v2/lib/unit_content.dart` | 14358 | `8d6720759c81910eeadf8c4006ec4c6dee67f5534d76115ddd0dda9874a140b7` |
| `v2/test/copy_literal_test.dart` | 10303 | `cd1af25c08f45002cfdfe541e9ac52a36bd6694ad58b517e630441ef7370681d` |

上表是**最终态**（补注释 + 门禁 format 之后）的实测值。全量哈希另存 `.tmp/m241/after-sha256.txt`（36 个 lib+test 文件）与 `after-bytes.txt`。

**改前基线哈希**：`.tmp/m241/before-sha256.txt`（36 个 lib+test 文件）、`before-bytes.txt`。

---

## 十、本卡改动 vs 别人在途改动（分开列）

**本卡改的 10 个文件**（改前 → 改后哈希不同的）
```
v2/lib/data_privacy.dart
v2/lib/item_detail.dart
v2/lib/main.dart
v2/lib/notifications.dart
v2/lib/sync_result.dart
v2/lib/sync_units.dart
v2/lib/tag_management.dart
v2/lib/trash.dart          ← 只加一行 /// `recycle.title` 注释
v2/lib/ui.dart
v2/lib/unit_content.dart
v2/test/copy_literal_test.dart   ← 新建
```

**没有动的（哈希与开工时逐字节相同，26 个）**：`adapters.dart`、`api.dart`、`db.dart`、`http_transport.dart`、`link_add.dart`、`models.dart`、`search.dart`、`settings_storage.dart`、`storage.dart`、`sync_pipeline.dart`、`collect_home_test.dart`、`data_privacy_test.dart`、`data_privacy_sqlite_test.dart`、`db_probe_test.dart`、`db_test.dart`、`fake_transport.dart`、`fixtures.dart`、`home_shell_test.dart`、`item_detail_test.dart`、`link_add_test.dart`、`login_flow_test.dart`、`notifications_test.dart`、`platform_tier_test.dart`、`real_sample_check.dart`、`recycle_settings_test.dart`、`search_test.dart`、`sync_pipeline_test.dart`、`sync_result_test.dart`、`sync_units_test.dart`、`tag_management_test.dart`、`title_missing_test.dart`、`unit_content_test.dart`、`adapters_test.dart`。

**别人在途的**（开工前就未提交，本卡没碰）：`api.dart`、`db.dart`、`models.dart`、`storage.dart`、`test/collect_home_test.dart`、`test/data_privacy_test.dart`、`link_add.dart`、`adapters.dart`、`http_transport.dart`、`search.dart`、`sync_pipeline.dart` 等 #232/#221/#208 的成果。**它们在 `git status` 里显示 `M` 或 `??`，不是本卡改的。**

**删掉的**：`v2/tool/` 两个扫描脚本（`scan_inline_literals.dart`、`scan_widget_literals.dart`）。理由见 §十一。**原件已备份到 `.tmp/m241/old-tool/`**（哈希与删除前一致）。

---

## 十一、范围外与未实现（如实标注）

### 11.1 ①类（无键/带插值）**未做**，归 #246 与后续批次

**11 处带插值的 widget 中文，本卡一个字没动**（CL-05 直接断言这个数）：

| 位置 | 文案 |
|---|---|
| `lib/item_detail.dart:511` | `作者：${entry.author}` |
| `lib/item_detail.dart:512` | `来源夹：${entry.sourceFolder}` |
| `lib/item_detail.dart:513` | `平台：${entry.platform}` |
| `lib/item_detail.dart:514` | `收藏时间：${entry.timeUnknown \|\| entry.collectedAt == null ? timeUnknown : _formatTime(entry.collectedAt!)}` |
| `lib/item_detail.dart:531` | `备注：${entry.note}` |
| `lib/item_detail.dart:603` | `将打开：${entry.platform} · $linkForm` |
| `lib/sync_units.dart:1258` | `${folder.count} 条` |
| `lib/tag_management.dart:491` | `${tag.name}（${tag.itemCount} 条）` |
| `lib/tag_management.dart:729` | `${tag.itemCount} 条` |
| `lib/ui.dart:1045` | `收藏夹 $folderId` |
| `lib/ui.dart:1352` | `登录 ${_platform.label}` |

清单 `.tmp/m241/interp.log`。**这 11 处的键若已登记（如 `detail.platform_value`「平台：{platform}」），替换它们要决定「代码用插值还是占位替换」，属 #246 的施工说明范围，本卡不自行决定。**

### 11.2 删掉 `v2/tool/` 两个脚本（**这是本卡唯一的删除**，请复核）

**事实**：
- 两个脚本是 **#241 开工前我自己（玄策）写的临时扫描器**，`git ls-files v2/tool` 为空、`git status` 显示 `?? v2/tool/`，**从未提交过**；
- `scan_widget_literals.dart` 的 `_sites` 正则**本身有语法错**（`Unmatched ')'`，`dart run` 直接抛 `FormatException`，一次都跑不起来，实测见开工时那条日志）；
- 两者都让 `flutter analyze` 报 **18 条 info**（`avoid_print` 15 条、`valid_regexps` 1 条、`prefer_single_quotes` 2 条）→ **`ANALYZE=FAIL`**。

**为什么删而不是改**：卡面门禁要求 `ANALYZE=EXIT 0`。这两个脚本是**我自己的临时工具、不是产品代码、从未提交**，改成「无 info」等于给一次性脚本做工程化，属于越界。**原件已完整备份到 `.tmp/m241/old-tool/`（哈希一致），需要恢复随时可放回。**

**如果你认为应该保留在仓库里**，说一声，我把它们恢复到 `v2/tool/` 并另写一份 `analysis_options.yaml` 排除 `tool/`——但那是另一个决定，本卡不自作主张。

### 11.3 墨渊 seq 14 转来的三处实现偏差：**本卡不做**

- 卡片视图标记放在标题下一行（规格要求接在标题后）；
- 两处标记文本前缺 `·`；
- `v2/lib` 对设计令牌名（`AppSpacing` / `AppColors` / `AppTextSize` / `AppWeight`）引用为 0；
- 表格视图标记与标题间距 `left: 8` 而规格是 `AppSpacing.s1`(4)。

**不做的理由**：它们改的是**界面行为与样式**，本卡的定义是「界面文字零变化」。混在一起，白砚按 89 核时无法判断「文字变了是因为改引用改错了，还是因为顺带改了样式」。**墨渊 seq 17 已认可这个判断，另开卡由他排。**

### 11.4 `copy/` 一个字没写

本卡**没有向 `copy/ui-strings.json` / `ui-strings.csv` / `缺口key对照表-38.md` 写入任何内容**——89 处全部命中的是已登记的键（`no_key_sites=0`）。**#246 青岚在 `copy/` 下新建的两份文件我没碰。**

---

## 十二、自检：界面文字真的没变吗

**推理链**（可逐条复核）：
1. 89 处的改法都是 `'X'` → `标识符`，**没有一处改动 X 的字符**；
2. 每个标识符的声明值 == 文案库该键的登记值（CL-03，89 条声明 0 条不符）；
3. 文案库该键的登记值 == 改前代码里写死的那句（CL-03 用的是登记值，而 §一 的底表/补扫都要求「文本能在文案库找到逐字相同登记」才计入 89）；
4. 所以 `'X'` 改后仍是 X。

**这一条链上有两个独立核对**：底表 42 行是白砚早期逐条核过「登记值与代码字面量逐字相同」的；补扫 47 处由扫描器要求「文本在文案库有逐字相同登记」才计入。

**没有覆盖的**：界面渲染后的实际像素（本卡不跑 widget 快照）。**理由**：改的是「取值路径」，不是布局；`flutter test` 的 213 条里有 `title_missing_test`、`collect_home_test` 等直接断言 `find.text(...)` 的用例，它们全部仍绿——**如果文字变了，这些按文本查找的断言会先红。**
