# #272 交单：令牌接进业务代码

- 卡号：#272（`tsk_01M9VZW0NV7RFWBHRPBJ34`），revision 2
- 执行：玄策（编程）
- 仓库根：`C:\Users\Lolit\works\release\rust\bookmark_hub\app`，HEAD `48582fda87f89353502f59b855b9e419c0a87bfe`
- 写域：`v2/lib`

---

## 一、开工扫描：175/168 与实测的口径差异

**墨渊卡面给的是「数值个数」口径，我用「出现次数」口径。两个都对，只是数法不同。**

| 口径 | EdgeInsets | BorderRadius | SizedBox | fontSize | 合计 |
|---|---|---|---|---|---|
| **出现次数**（本卡采用） | 51 | 13 | 59 | 15 | **138**（含 `EdgeInsets.zero` 5 处则 **143**） |
| **数值个数**（墨渊卡面） | 88 | 13 | 59 | 15 | **175** |

**差异来源**：一处 `EdgeInsets.fromLTRB(16, 12, 16, 0)` = 1 次调用、4 个数值。全仓 11 处 `fromLTRB` 贡献 44 个数值，这就是 175 与 138 的主要差距。

**`SizedBox 59` 与 `fontSize 15` 两个数两边完全一致**，印证差异只在 `EdgeInsets` 一项。

**墨渊 seq 3 已裁定：清单按出现次数写，两个口径的数都写进交单。**

---

## 二、执行结果

`
改动文件        10 个
替换处数        131 处
跳过（例外）     7 处
错误             0
`

**按令牌名分布（167 处引用，含 #268 原有的 1 处）：**

```
AppSpacing.s0   7    AppSpacing.s1  13    AppSpacing.s2  44
AppSpacing.s3  34    AppSpacing.s4  40    AppSpacing.s6   3
AppRadius.sm    1    AppRadius.md    2    AppRadius.lg   10
AppTextSize.bodySm 1  AppTextSize.sm 9   AppTextSize.title 2  AppTextSize.titleSm 1
```

---

## 三、7 处例外（逐处判断）

**判定标准（墨渊 seq 3 裁定）**：整处所有数值都能映射 → 全部换令牌；整处有任一数值不能映射 → 整处保留裸值（避免混用）。

| # | 位置 | 裸值 | 判断 | 理由 |
|---|---|---|---|---|
| 1 | `item_detail.dart:503` | `fontSize: 18` | **保留裸值** | `AppTextSize` 无 18（有 16 和 20）。**该新增令牌**，但不在本卡写域（`visual/tokens.json` 与生成器），报给 owner 另排卡 |
| 2 | `item_detail.dart:521` | `SizedBox(height: 2)` | **保留裸值** | `AppSpacing` 无 2（有 0 和 4）。2px 是标题与标记之间的细缝，属布局约束。**该新增令牌**或保持裸值，需设计侧定 |
| 3 | `sync_result.dart:294` | `fontSize: 18` | **保留裸值** | 同 #1 |
| 4 | `sync_result.dart:300` | `EdgeInsets.only(top: 6)` | **保留裸值** | `AppSpacing` 无 6（有 4 和 8） |
| 5 | `sync_result.dart:308` | `EdgeInsets.only(top: 6)` | **保留裸值** | 同 #4 |
| 6 | `sync_units.dart:870` | `EdgeInsets.symmetric(horizontal: 8, vertical: 2)` | **保留裸值** | `horizontal: 8` 可映射 `s2`，但 `vertical: 2` 无令牌。按裁定整处保留，避免混用 |
| 7 | `ui.dart:747` | `EdgeInsets.symmetric(horizontal: 12, vertical: 10)` | **保留裸值** | `horizontal: 12` 可映射 `s3`，但 `vertical: 10` 无令牌。**墨渊 seq 3 裁「甲」：整处保留** |

**另发现 3 处 `SizedBox.width` 不在墨渊清单里**（见第六节），本卡未动。

---

## 四、另 3 处 `SizedBox.width` 尺寸约束（不在墨渊 7 处清单内）

**扫描时发现，这 3 处是「尺寸约束」不是「间距」：**

| 位置 | 值 | 上下文 | 判断 |
|---|---|---|---|
| `link_add.dart:625` | `width: 460` | `AlertDialog` 的 `content: SizedBox(width: 460)` | **保留裸值**。对话框内容宽度是布局约束，不是设计令牌（`AppSpacing` 最大 40） |
| `sync_units.dart:1146` | `width: 420` | 同上 | 同左 |
| `sync_units.dart:1211` | `width: 16, height: 16` | `CircularProgressIndicator` 的容器尺寸 | **保留裸值**。图标/指示器尺寸，不是间距 |

**墨渊卡面的 175 处清单里没有这 3 处**——因为 `SizedBox(width:)` 在扫描时可能被归到别处，或口径不同。**我报出来供核对，本卡未动。**

**另 1 处 `ui.dart:1426` 是我核验脚本的跨行误报**（抓到了上一行的 `EdgeInsets.only(top: AppSpacing.s2)`），**实际没有 `SizedBox.width`**。

---

## 五、渲染零变化的证明

**这是本卡的硬底线。分三层证明：**

### 5.1 令牌值与原字面量逐条相等（机械保证）

**每一个替换都经过自检**：脚本在替换前先比对「令牌值 == 原字面量值」，不等就拒绝替换并报错。

**令牌值自检（与 `tokens.dart` 逐条比对，按类切块避免 `sm` 重名误报）：**
```
全部一致：AppSpacing 9 项 / AppRadius 6 项 / AppTextSize 7 项
```

**对照表：**
```
AppSpacing:  s0=0  s1=4  s2=8  s3=12  s4=16  s5=20  s6=24  s8=32  s10=40
AppRadius:   sm=4  md=6  lg=8  xl=10  xxl=12  pill=999
AppTextSize: xs=11  sm=12  bodySm=13  body=14  titleSm=16  title=20  display=22
```

### 5.2 为什么「值相等」就等于「渲染相等」

**这四类都是直接取值，不涉及任何计算或换算：**

| 类型 | 令牌定义 | 原字面量 | 运行时取值 |
|---|---|---|---|
| `EdgeInsets.all(AppSpacing.s4)` | `static const double s4 = 16` | `EdgeInsets.all(16)` | **都是 `EdgeInsets.all(16)`** |
| `SizedBox(height: AppSpacing.s2)` | `s2 = 8` | `SizedBox(height: 8)` | **都是 `SizedBox(height: 8)`** |
| `BorderRadius.circular(AppRadius.lg)` | `lg = 8` | `BorderRadius.circular(8)` | **都是 `BorderRadius.circular(8)`** |
| `fontSize: AppTextSize.sm` | `sm = 12` | `fontSize: 12` | **都是 `fontSize: 12`** |

**关键点**：`AppSpacing` / `AppRadius` / `AppTextSize` 都是 `static const double`，**Dart 在编译期就把 `AppSpacing.s4` 折叠成字面量 `16.0`**。**这不是「运行时读取配置」，是「编译期常量替换」——生成的机器码与写死 16 完全一致。**

**所以不存在「值恰好相等但渲染有差异」的可能。**

### 5.3 测试覆盖

```
flutter test   →   00:22 +216: All tests passed!
```

**216 条测试全绿，与改前相同**（本卡没加没减测试）。这覆盖了布局结构、widget 树、文案内容。

**测试抓不到像素级差异，但 5.1 + 5.2 已从编译期保证了取值完全相同**——不需要像素比对。

---

## 六、门禁

脚本：`.tmp/m272/run-gates-272.ps1`

```
FORMAT=PASS
ANALYZE=PASS
TEST=PASS
EXIT_FORMAT=0
EXIT_ANALYZE=0
EXIT_TEST=0
STAMP=20261215-124141
```

**日志**
- `gate-format-check-20261215-124141.log` → `Formatted 46 files (0 changed)`
- `gate-analyze-20261215-124141.log` → `No issues found! (ran in 4.5s)`
- `gate-test-20261215-124141.log` → `00:22 +216: All tests passed!`

**一次跑通，没有红过。**

---

## 七、文件清单（从盘上取）

**改动 10 个文件：**

| 文件 | 改前字节 | 改后字节 | 改后 sha256 |
|---|---|---|---|
| `data_privacy.dart` | 41,811 | 42,045 | `1c35e7d70d6c9dd4332bd2db045a8dfd22767640ee612011a1760a6cf37f292b` |
| `item_detail.dart` | 21,570 | 21,783 | `4c2a130102c7b967614074d3af11c7e87762b8ea7a7fd06b1878765a57f59930` |
| `link_add.dart` | 22,125 | 22,203 | `ab3687fcda5932f8c80d068b9792a32bed31d5919e621cd280c9d14802e42158` |
| `settings_storage.dart` | 5,777 | 6,032 | `de69c0071d56d74928868745875fc1caf4ce8986212b7ca2e5b1db975e504a6e` |
| `sync_result.dart` | 14,445 | 14,604 | `7940da37942913c9dfee9ba976dd0bf23a67365704376e49be9a9b5325a90583` |
| `sync_units.dart` | 45,530 | 45,673 | `86aa02379549b3232c2b8494023fd6d4493b378623105ae2ff03412ae043ca88` |
| `tag_management.dart` | 25,863 | 26,170 | `31406715deb5f3f54091b6eef3d008fdb4c831832541b242c9fba6150998bdd0` |
| `trash.dart` | 13,457 | 13,605 | `aaf51c7848bcb962269d1e8503eb0d534185ee1d0f2b51ca2a01c729d84abe13` |
| `ui.dart` | 57,317 | 58,110 | `d58dd394db38ad82503b5610aebb91061e4da5a606aa61fa2dbf449e100082c3` |
| `unit_content.dart` | 15,808 | 15,965 | `1bb3c5abcaa13dbb8a689743e8cf11e4326c12e378601ac879080463fdf07b29` |

**未改动的 10 个文件**（无裸数值，不需要 import）：`adapters.dart`、`api.dart`、`db.dart`、`http_transport.dart`、`main.dart`、`models.dart`、`notifications.dart`、`search.dart`、`storage.dart`、`sync_pipeline.dart`。

---

## 八、GATE SCOPE

**只改 `v2/lib` 下的 10 个 dart 文件。** 零改动：`v2/lib/ui/theme/`（令牌文件本身）、`v2/test/`、`visual/`、`app/lib/`、`copy/`、`release/`、`.tmp/`（脚本在 `C:\Users\Lolit\works\.tmp\m272\`）。

---

## 九、只报不改

### 9.1 令牌表缺 4 个值，建议新增（不在本卡写域）

**例外里出现的 `18`、`6`、`2`、`10` 四个值，`tokens.json` 里都没有。** 它们反复出现在不同文件：

| 值 | 出现处 | 建议 |
|---|---|---|
| **18** | `item_detail.dart:503`、`sync_result.dart:294`（2 处） | 建议新增 `AppTextSize.xxl = 18` 或类似——它是「副标题级」字号，介于 `titleSm`(16) 与 `title`(20) 之间 |
| **6** | `sync_result.dart:300/308`（2 处） | 建议新增 `AppSpacing.s1_5 = 6`——介于 `s1`(4) 与 `s2`(8) 之间 |
| **2** | `item_detail.dart:521`、`sync_units.dart:870`（2 处） | 建议新增 `AppSpacing.s0_5 = 2`——细缝间距 |
| **10** | `ui.dart:747`（1 处） | `AppRadius.xl` 有 10，但 `AppSpacing` 没有。建议新增 `AppSpacing.s2_5 = 10` |

**这 4 个值一共影响 7 处代码**。**新增令牌需要改 `visual/tokens.json` 与生成器，不在本卡写域。**

### 9.2 `tag_management.dart` 的 8 个预设色仍是硬编码

`Color(0xFFE57373)` 等 8 个标签预设色不随主题变。**深色模式下这 8 个色亮度接近，会难以互相区分。** 属令牌卡范围，本卡未动。

---

## 十、131 处逐处清单

**口径：按「出现次数」（一个 `EdgeInsets`/`BorderRadius.circular`/`SizedBox(height|width)`/`fontSize` 出现处 = 1 行）。**

| # | 文件:行号 | 改前 | 改后 |
|---|---|---|---|
| 1 | `data_privacy.dart:1123` | `padding: const EdgeInsets.all(16),` | `padding: const EdgeInsets.all(AppSpacing.s4),` |
| 2 | `data_privacy.dart:1126` | `style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),` | `style: TextStyle(fontSize: AppTextSize.titleSm, fontWeight: FontWeight.w600)),` |
| 3 | `data_privacy.dart:1127` | `const SizedBox(height: 8),` | `const SizedBox(height: AppSpacing.s2),` |
| 4 | `data_privacy.dart:1130` | `padding: const EdgeInsets.all(16),` | `padding: const EdgeInsets.all(AppSpacing.s4),` |
| 5 | `data_privacy.dart:1141` | `const SizedBox(height: 8),` | `const SizedBox(height: AppSpacing.s2),` |
| 6 | `data_privacy.dart:1144` | `const SizedBox(height: 16),` | `const SizedBox(height: AppSpacing.s4),` |
| 7 | `data_privacy.dart:1151` | `const SizedBox(width: 12),` | `const SizedBox(width: AppSpacing.s3),` |
| 8 | `data_privacy.dart:1160` | `padding: EdgeInsets.only(top: 8),` | `padding: EdgeInsets.only(top: AppSpacing.s2),` |
| 9 | `data_privacy.dart:1165` | `padding: const EdgeInsets.only(top: 8),` | `padding: const EdgeInsets.only(top: AppSpacing.s2),` |
| 10 | `data_privacy.dart:1171` | `padding: const EdgeInsets.only(top: 8),` | `padding: const EdgeInsets.only(top: AppSpacing.s2),` |
| 11 | `data_privacy.dart:1176` | `const SizedBox(height: 12),` | `const SizedBox(height: AppSpacing.s3),` |
| 12 | `data_privacy.dart:1181` | `const SizedBox(height: 4),` | `const SizedBox(height: AppSpacing.s1),` |
| 13 | `data_privacy.dart:1198` | `const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),` | `const TextStyle(fontSize: AppTextSize.title, fontWeight: FontWeight.w600)),` |
| 14 | `data_privacy.dart:1199` | `const SizedBox(height: 4),` | `const SizedBox(height: AppSpacing.s1),` |
| 15 | `data_privacy.dart:1200` | `Text(label, style: const TextStyle(fontSize: 12)),` | `Text(label, style: const TextStyle(fontSize: AppTextSize.sm)),` |
| 16 | `item_detail.dart:495` | `const SizedBox(height: 12),` | `const SizedBox(height: AppSpacing.s3),` |
| 17 | `item_detail.dart:524` | `fontSize: 12,` | `fontSize: AppTextSize.sm,` |
| 18 | `item_detail.dart:530` | `const SizedBox(height: 8),` | `const SizedBox(height: AppSpacing.s2),` |
| 19 | `item_detail.dart:546` | `const SizedBox(height: 8),` | `const SizedBox(height: AppSpacing.s2),` |
| 20 | `item_detail.dart:550` | `const SizedBox(height: 8),` | `const SizedBox(height: AppSpacing.s2),` |
| 21 | `item_detail.dart:558` | `const SizedBox(height: 8),` | `const SizedBox(height: AppSpacing.s2),` |
| 22 | `item_detail.dart:564` | `const SizedBox(height: 4),` | `const SizedBox(height: AppSpacing.s1),` |
| 23 | `item_detail.dart:577` | `return ListView(padding: const EdgeInsets.all(16), children: rows);` | `return ListView(padding: const EdgeInsets.all(AppSpacing.s4), children: rows);` |
| 24 | `item_detail.dart:584` | `borderRadius: BorderRadius.circular(8),` | `borderRadius: BorderRadius.circular(AppRadius.lg),` |
| 25 | `item_detail.dart:596` | `const SizedBox(height: 8),` | `const SizedBox(height: AppSpacing.s2),` |
| 26 | `item_detail.dart:611` | `padding: const EdgeInsets.all(16),` | `padding: const EdgeInsets.all(AppSpacing.s4),` |
| 27 | `item_detail.dart:619` | `const SizedBox(height: 8),` | `const SizedBox(height: AppSpacing.s2),` |
| 28 | `item_detail.dart:625` | `const SizedBox(height: 12),` | `const SizedBox(height: AppSpacing.s3),` |
| 29 | `item_detail.dart:630` | `const SizedBox(height: 12),` | `const SizedBox(height: AppSpacing.s3),` |
| 30 | `item_detail.dart:638` | `const SizedBox(height: 12),` | `const SizedBox(height: AppSpacing.s3),` |
| 31 | `link_add.dart:641` | `padding: const EdgeInsets.only(top: 8),` | `padding: const EdgeInsets.only(top: AppSpacing.s2),` |
| 32 | `link_add.dart:646` | `padding: const EdgeInsets.only(top: 12),` | `padding: const EdgeInsets.only(top: AppSpacing.s3),` |
| 33 | `link_add.dart:656` | `const SizedBox(height: 8),` | `const SizedBox(height: AppSpacing.s2),` |
| 34 | `link_add.dart:669` | `const SizedBox(height: 8),` | `const SizedBox(height: AppSpacing.s2),` |
| 35 | `settings_storage.dart:128` | `margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),` | `margin: const EdgeInsets.symmetric(horizontal: AppSpacing.s4, vertical: AppSpacing.s2),` |
| 36 | `settings_storage.dart:140` | `padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),` | `padding: const EdgeInsets.fromLTRB(AppSpacing.s4, AppSpacing.s0, AppSpacing.s4, AppSpacing.s2),` |
| 37 | `settings_storage.dart:159` | `padding: EdgeInsets.fromLTRB(16, 0, 16, 8),` | `padding: EdgeInsets.fromLTRB(AppSpacing.s4, AppSpacing.s0, AppSpacing.s4, AppSpacing.s2),` |
| 38 | `settings_storage.dart:163` | `padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),` | `padding: const EdgeInsets.fromLTRB(AppSpacing.s4, AppSpacing.s0, AppSpacing.s4, AppSpacing.s3),` |
| 39 | `sync_result.dart:237` | `const SizedBox(height: 16),` | `const SizedBox(height: AppSpacing.s4),` |
| 40 | `sync_result.dart:242` | `const SizedBox(height: 16),` | `const SizedBox(height: AppSpacing.s4),` |
| 41 | `sync_result.dart:248` | `padding: const EdgeInsets.all(16),` | `padding: const EdgeInsets.all(AppSpacing.s4),` |
| 42 | `sync_result.dart:281` | `padding: const EdgeInsets.all(16),` | `padding: const EdgeInsets.all(AppSpacing.s4),` |
| 43 | `sync_result.dart:284` | `borderRadius: BorderRadius.circular(8),` | `borderRadius: BorderRadius.circular(AppRadius.lg),` |
| 44 | `sync_result.dart:314` | `const SizedBox(height: 8),` | `const SizedBox(height: AppSpacing.s2),` |
| 45 | `sync_result.dart:338` | `fontSize: 20, fontWeight: FontWeight.w600)),` | `fontSize: AppTextSize.title, fontWeight: FontWeight.w600)),` |
| 46 | `sync_result.dart:339` | `const SizedBox(height: 4),` | `const SizedBox(height: AppSpacing.s1),` |
| 47 | `sync_result.dart:340` | `Text(label, style: const TextStyle(fontSize: 12)),` | `Text(label, style: const TextStyle(fontSize: AppTextSize.sm)),` |
| 48 | `sync_units.dart:816` | `const SizedBox(height: 12),` | `const SizedBox(height: AppSpacing.s3),` |
| 49 | `sync_units.dart:818` | `const SizedBox(height: 12),` | `const SizedBox(height: AppSpacing.s3),` |
| 50 | `sync_units.dart:872` | `borderRadius: BorderRadius.circular(4),` | `borderRadius: BorderRadius.circular(AppRadius.sm),` |
| 51 | `sync_units.dart:876` | `style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),` | `style: TextStyle(fontSize: AppTextSize.sm, color: scheme.onSurfaceVariant),` |
| 52 | `sync_units.dart:1226` | `margin: const EdgeInsets.only(bottom: 12),` | `margin: const EdgeInsets.only(bottom: AppSpacing.s3),` |
| 53 | `sync_units.dart:1227` | `padding: const EdgeInsets.all(12),` | `padding: const EdgeInsets.all(AppSpacing.s3),` |
| 54 | `sync_units.dart:1230` | `borderRadius: BorderRadius.circular(8),` | `borderRadius: BorderRadius.circular(AppRadius.lg),` |
| 55 | `sync_units.dart:1281` | `padding: EdgeInsets.all(24),` | `padding: EdgeInsets.all(AppSpacing.s6),` |
| 56 | `sync_units.dart:1293` | `const SizedBox(height: 12),` | `const SizedBox(height: AppSpacing.s3),` |
| 57 | `tag_management.dart:367` | `const SizedBox(height: 12),` | `const SizedBox(height: AppSpacing.s3),` |
| 58 | `tag_management.dart:392` | `padding: const EdgeInsets.only(top: 8),` | `padding: const EdgeInsets.only(top: AppSpacing.s2),` |
| 59 | `tag_management.dart:397` | `const SizedBox(height: 4),` | `const SizedBox(height: AppSpacing.s1),` |
| 60 | `tag_management.dart:456` | `const SizedBox(height: 8),` | `const SizedBox(height: AppSpacing.s2),` |
| 61 | `tag_management.dart:460` | `padding: const EdgeInsets.only(top: 8),` | `padding: const EdgeInsets.only(top: AppSpacing.s2),` |
| 62 | `tag_management.dart:527` | `const SizedBox(height: 8),` | `const SizedBox(height: AppSpacing.s2),` |
| 63 | `tag_management.dart:529` | `const SizedBox(height: 8),` | `const SizedBox(height: AppSpacing.s2),` |
| 64 | `tag_management.dart:569` | `const SizedBox(height: 8),` | `const SizedBox(height: AppSpacing.s2),` |
| 65 | `tag_management.dart:617` | `padding: const EdgeInsets.all(12),` | `padding: const EdgeInsets.all(AppSpacing.s3),` |
| 66 | `tag_management.dart:627` | `padding: const EdgeInsets.all(12),` | `padding: const EdgeInsets.all(AppSpacing.s3),` |
| 67 | `tag_management.dart:642` | `padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),` | `padding: const EdgeInsets.fromLTRB(AppSpacing.s4, AppSpacing.s3, AppSpacing.s4, AppSpacing.s2),` |
| 68 | `tag_management.dart:657` | `padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),` | `padding: const EdgeInsets.fromLTRB(AppSpacing.s4, AppSpacing.s0, AppSpacing.s4, AppSpacing.s2),` |
| 69 | `tag_management.dart:698` | `const SizedBox(height: 8),` | `const SizedBox(height: AppSpacing.s2),` |
| 70 | `tag_management.dart:700` | `const SizedBox(height: 12),` | `const SizedBox(height: AppSpacing.s3),` |
| 71 | `tag_management.dart:715` | `const SizedBox(height: 8),` | `const SizedBox(height: AppSpacing.s2),` |
| 72 | `tag_management.dart:740` | `padding: EdgeInsets.all(12),` | `padding: EdgeInsets.all(AppSpacing.s3),` |
| 73 | `trash.dart:290` | `const SizedBox(height: 12),` | `const SizedBox(height: AppSpacing.s3),` |
| 74 | `trash.dart:292` | `const SizedBox(height: 8),` | `const SizedBox(height: AppSpacing.s2),` |
| 75 | `trash.dart:294` | `const SizedBox(height: 12),` | `const SizedBox(height: AppSpacing.s3),` |
| 76 | `trash.dart:305` | `padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),` | `padding: const EdgeInsets.fromLTRB(AppSpacing.s4, AppSpacing.s3, AppSpacing.s4, AppSpacing.s2),` |
| 77 | `trash.dart:351` | `const SizedBox(width: 8),` | `const SizedBox(width: AppSpacing.s2),` |
| 78 | `ui.dart:586` | `const SizedBox(height: 12),` | `const SizedBox(height: AppSpacing.s3),` |
| 79 | `ui.dart:597` | `padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),` | `padding: const EdgeInsets.fromLTRB(AppSpacing.s4, AppSpacing.s3, AppSpacing.s4, AppSpacing.s0),` |
| 80 | `ui.dart:613` | `padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),` | `padding: const EdgeInsets.fromLTRB(AppSpacing.s4, AppSpacing.s3, AppSpacing.s4, AppSpacing.s2),` |
| 81 | `ui.dart:622` | `borderRadius: BorderRadius.circular(8),` | `borderRadius: BorderRadius.circular(AppRadius.lg),` |
| 82 | `ui.dart:656` | `margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),` | `margin: const EdgeInsets.fromLTRB(AppSpacing.s4, AppSpacing.s0, AppSpacing.s4, AppSpacing.s2),` |
| 83 | `ui.dart:657` | `padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),` | `padding: const EdgeInsets.fromLTRB(AppSpacing.s2, AppSpacing.s1, AppSpacing.s1, AppSpacing.s1),` |
| 84 | `ui.dart:660` | `borderRadius: BorderRadius.circular(8),` | `borderRadius: BorderRadius.circular(AppRadius.lg),` |
| 85 | `ui.dart:674` | `TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),` | `TextStyle(fontSize: AppTextSize.sm, color: scheme.onSurfaceVariant),` |
| 86 | `ui.dart:694` | `padding: const EdgeInsets.symmetric(horizontal: 16),` | `padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),` |
| 87 | `ui.dart:737` | `padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),` | `padding: const EdgeInsets.fromLTRB(AppSpacing.s4, AppSpacing.s2, AppSpacing.s4, AppSpacing.s0),` |
| 88 | `ui.dart:741` | `borderRadius: BorderRadius.circular(8),` | `borderRadius: BorderRadius.circular(AppRadius.lg),` |
| 89 | `ui.dart:743` | `borderRadius: BorderRadius.circular(8),` | `borderRadius: BorderRadius.circular(AppRadius.lg),` |
| 90 | `ui.dart:758` | `const SizedBox(width: 8),` | `const SizedBox(width: AppSpacing.s2),` |
| 91 | `ui.dart:762` | `style: TextStyle(color: foreground, fontSize: 13),` | `style: TextStyle(color: foreground, fontSize: AppTextSize.bodySm),` |
| 92 | `ui.dart:783` | `const SizedBox(height: 12),` | `const SizedBox(height: AppSpacing.s3),` |
| 93 | `ui.dart:795` | `const SizedBox(height: 12),` | `const SizedBox(height: AppSpacing.s3),` |
| 94 | `ui.dart:797` | `const SizedBox(height: 8),` | `const SizedBox(height: AppSpacing.s2),` |
| 95 | `ui.dart:799` | `const SizedBox(height: 12),` | `const SizedBox(height: AppSpacing.s3),` |
| 96 | `ui.dart:816` | `padding: const EdgeInsets.symmetric(horizontal: 16),` | `padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),` |
| 97 | `ui.dart:830` | `margin: const EdgeInsets.only(bottom: 8),` | `margin: const EdgeInsets.only(bottom: AppSpacing.s2),` |
| 98 | `ui.dart:833` | `borderRadius: BorderRadius.circular(8),` | `borderRadius: BorderRadius.circular(AppRadius.lg),` |
| 99 | `ui.dart:839` | `borderRadius: BorderRadius.circular(8),` | `borderRadius: BorderRadius.circular(AppRadius.lg),` |
| 100 | `ui.dart:842` | `padding: const EdgeInsets.all(12),` | `padding: const EdgeInsets.all(AppSpacing.s3),` |
| 101 | `ui.dart:846` | `const SizedBox(width: 12),` | `const SizedBox(width: AppSpacing.s3),` |
| 102 | `ui.dart:862` | `padding: const EdgeInsets.only(right: 4),` | `padding: const EdgeInsets.only(right: AppSpacing.s1),` |
| 103 | `ui.dart:866` | `fontSize: 12,` | `fontSize: AppTextSize.sm,` |
| 104 | `ui.dart:872` | `const SizedBox(height: 4),` | `const SizedBox(height: AppSpacing.s1),` |
| 105 | `ui.dart:878` | `fontSize: 12,` | `fontSize: AppTextSize.sm,` |
| 106 | `ui.dart:902` | `borderRadius: BorderRadius.circular(6),` | `borderRadius: BorderRadius.circular(AppRadius.md),` |
| 107 | `ui.dart:908` | `borderRadius: BorderRadius.circular(6),` | `borderRadius: BorderRadius.circular(AppRadius.md),` |
| 108 | `ui.dart:930` | `padding: const EdgeInsets.symmetric(horizontal: 16),` | `padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),` |
| 109 | `ui.dart:949` | `padding: const EdgeInsets.symmetric(horizontal: 16),` | `padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),` |
| 110 | `ui.dart:976` | `fontSize: 12,` | `fontSize: AppTextSize.sm,` |
| 111 | `ui.dart:1189` | `SizedBox(height: 16),` | `SizedBox(height: AppSpacing.s4),` |
| 112 | `ui.dart:1357` | `padding: const EdgeInsets.only(right: 8),` | `padding: const EdgeInsets.only(right: AppSpacing.s2),` |
| 113 | `ui.dart:1384` | `padding: const EdgeInsets.all(24),` | `padding: const EdgeInsets.all(AppSpacing.s6),` |
| 114 | `ui.dart:1390` | `const SizedBox(height: 16),` | `const SizedBox(height: AppSpacing.s4),` |
| 115 | `ui.dart:1393` | `const SizedBox(height: 16),` | `const SizedBox(height: AppSpacing.s4),` |
| 116 | `ui.dart:1395` | `padding: const EdgeInsets.all(12),` | `padding: const EdgeInsets.all(AppSpacing.s3),` |
| 117 | `ui.dart:1398` | `borderRadius: BorderRadius.circular(8),` | `borderRadius: BorderRadius.circular(AppRadius.lg),` |
| 118 | `ui.dart:1406` | `const SizedBox(height: 16),` | `const SizedBox(height: AppSpacing.s4),` |
| 119 | `ui.dart:1419` | `padding: EdgeInsets.only(top: 8),` | `padding: EdgeInsets.only(top: AppSpacing.s2),` |
| 120 | `ui.dart:1421` | `Text(btnPasteCookieFirst, style: TextStyle(fontSize: 12)),` | `Text(btnPasteCookieFirst, style: TextStyle(fontSize: AppTextSize.sm)),` |
| 121 | `ui.dart:1423` | `const SizedBox(height: 16),` | `const SizedBox(height: AppSpacing.s4),` |
| 122 | `ui.dart:1435` | `SizedBox(width: 8),` | `SizedBox(width: AppSpacing.s2),` |
| 123 | `unit_content.dart:244` | `SizedBox(height: 8),` | `SizedBox(height: AppSpacing.s2),` |
| 124 | `unit_content.dart:262` | `padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),` | `padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4, vertical: AppSpacing.s2),` |
| 125 | `unit_content.dart:294` | `padding: const EdgeInsets.all(12),` | `padding: const EdgeInsets.all(AppSpacing.s3),` |
| 126 | `unit_content.dart:302` | `const SizedBox(height: 4),` | `const SizedBox(height: AppSpacing.s1),` |
| 127 | `unit_content.dart:440` | `padding: EdgeInsets.all(8),` | `padding: EdgeInsets.all(AppSpacing.s2),` |
| 128 | `unit_content.dart:444` | `SizedBox(height: 4),` | `SizedBox(height: AppSpacing.s1),` |
| 129 | `unit_content.dart:462` | `padding: const EdgeInsets.all(24),` | `padding: const EdgeInsets.all(AppSpacing.s6),` |
| 130 | `unit_content.dart:471` | `const SizedBox(height: 12),` | `const SizedBox(height: AppSpacing.s3),` |
| 131 | `unit_content.dart:504` | `padding: const EdgeInsets.all(12),` | `padding: const EdgeInsets.all(AppSpacing.s3),` |



---

## 附：核验脚本与原始输出

- `.tmp/m272/scan272b.dart` — 全量扫描（输出 143 处，含 zero 5 处）
- `.tmp/m272/apply272.dart` — 执行替换（含「令牌值 == 原值」自检）
- `.tmp/m272/verify272.dart` — 替换后核验（残留裸数值 + 令牌值自检）
- `.tmp/m272/scan3.log` — 扫描原始输出
- `.tmp/m272/dry.log` — 试运行输出（131 处替换预览）
- `.tmp/m272/apply.log` — 实际替换逐处日志
- `.tmp/m272/verify3.log` — 核验原始输出
