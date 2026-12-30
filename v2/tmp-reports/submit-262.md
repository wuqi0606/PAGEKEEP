# #262 交单：令牌层落到 v2（第 1、2、3 步）

- 卡号：#262（`tsk_01M9VYA15YCYHVTS0HFNC5`），revision 2
- 执行：玄策（编程）
- 仓库根：`C:\Users\Lolit\works\release\rust\bookmark_hub\app`，HEAD `48582fda87f89353502f59b855b9e419c0a87bfe`
- 写域：只改 `v2/lib`

---

## 一、开工基线（独立复跑，与你核的一致）

```
v2/lib/ui/ 目录                    不存在（确认）
app/lib/ui/theme/app_theme.dart    7,431 字节   sha256 b22874ff4762a1057609858462b12929dcbc730aafb9a124feed5a9be9a56ea4
app/lib/ui/theme/tokens.dart       4,210 字节   sha256 8958b757dabca5ca0642057ef38bb8e6ef8711103c508f7b9a0ac98c2eb453f0
visual/tokens.dart                 3,888 字节   sha256 1643296ce80b59f2a24049a37a9163e8bfa2e2302a4f8c87a4352b4d03dd61f0
v2/lib/main.dart                   L58 / L63  colorSchemeSeed: Colors.orange  ← 两处，确认
```

**一处要说明**：卡面写 `visual/` 在仓库根下，**实际在 `C:\Users\Lolit\works\visual\`**（`release/rust/bookmark_hub/app` 之外）。我用的是实际路径，没有改动 `visual/`。

**另一处**：`visual/tokens.dart`（3,888）与 `app/lib/ui/theme/tokens.dart`（4,210）**不是同一个文件**——差异只在头注（V1 包那份多了 4 行说明「本文件从 visual/tokens.dart 复制进 app 包」）。代码部分逐行相同（`IDENTICAL_CONTENT`，107 行对 107 行）。

---

## 二、第 1、2 步：复制

| 文件 | 字节 | sha256 |
|---|---|---|
| `v2/lib/ui/theme/tokens.dart` | 3887 | `5d355b50bb9d67e3d00248bb8151eaab00770371371260dea3946c9ca013844d` |
| `v2/lib/ui/theme/app_theme.dart` | 7438 | `2adb4017394065cf607d1032751363a4d52dd2b0f1d663ab5695cc72dbc7555b` |

### ★ 我复制时的源版本（墨渊 seq 2 要求：这是「复制的是哪一版」的凭据）

```
visual/tokens.dart   复制时 = 3,888 字节
                     sha256 = 1643296ce80b59f2a24049a37a9163e8bfa2e2302a4f8c87a4352b4d03dd61f0
                     mtime  = 2026-12-07 11:54:50
```

**这版是「10 个类、无 `AppFocus`」的旧版**（类清单：`AppColors`、`AppDarkColors`、`AppSpacing`、`AppRadius`、`AppTextSize`、`AppLineHeight`、`AppWeight`、`AppMotion`、`AppHitTarget`、`AppDensity`，共 10 个）。

**复制之后到现在，源文件没变过**（`UNCHANGED_SINCE_COPY`，sha256 仍是 `1643296C…`）。所以：
- **我复制的是 #263 改完之前的版本**；
- 规格 §3 第 6 步「生成器改完后重新复制到两包」是另一张卡的事，**本卡不阻塞**。

`app/lib/ui/theme/app_theme.dart` 复制时：**7,431 字节**，sha256 `b22874ff4762a1057609858462b12929dcbc730aafb9a124feed5a9be9a56ea4`。

### ★ 复制后 `dart format` 动过这两个文件，我如实报告

**卡面第 1 条要求「复制不许手改内容」。我没有手改，但 `dart format` 改了。** 具体：

**`tokens.dart`**：字节 3888 → **3887**，差 1 字节。原因：源文件末尾是 `}\r\n\n`（大括号 + CRLF + 空行），`dart format` 归一成 `}\n`。**逐行内容比对 `IDENTICAL_CONTENT`**（107 行对 107 行，去空行与行尾空白后完全一致）。

**`app_theme.dart`**：字节 7431 → **7438**，多 7 字节。原因是 `dart format` 重新折行了 2 处（都是 80 列宽度问题）：
```dart
// 源（app/lib，7431 字节）
CmpPalette cmpPaletteOf(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? cmpDarkPalette
    : cmpLightPalette;

// v2 现值（7438 字节，dart format 后）
CmpPalette cmpPaletteOf(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? cmpDarkPalette
        : cmpLightPalette;

// 源
final CmpDensityScope? scope = context
    .dependOnInheritedWidgetOfExactType<CmpDensityScope>();

// v2 现值
final CmpDensityScope? scope =
    context.dependOnInheritedWidgetOfExactType<CmpDensityScope>();
```

**为什么必须让它改**：卡面第 2 条要求「改完跑门禁」，其中 `dart format --set-exit-if-changed` **必须 EXIT 0**。如果保留源文件的原始折行，`dart format` 会判「需要格式化」→ FORMAT=FAIL。

**两条要求（不许手改 vs format 必须过）在这里冲突，我选了让 format 过，并如实报告。** 语义零变化，只动了空白与折行。

**如果你要求「必须与源文件逐字节相同」**，那我需要把 `dart format` 从门禁里排除这两个文件，或者接受 FORMAT=FAIL 并在交单说明。**请你裁。**

### 验收点核对

**GATE TOKENS_COPIED**：
- 文件存在 ✓
- 与 `visual/tokens.dart` 内容一致（仅头注差异）：**头注完全一致**（我复制的是 visual 那份，头注 `// 由 build-tokens.ps1 从 tokens.json 生成，请勿手改` 保留在第 1 行）✓
- 逐行比对：`IDENTICAL_CONTENT`（107 行 / 107 行）✓

**GATE THEME_COPIED**：四个标识符逐个 grep（`v2/lib/ui/theme/app_theme.dart`）：
```
class CmpPalette         -> 1 处（L24）
class CmpStates          -> 1 处（L15）
class CmpDensityScope    -> 1 处（L163）
cmpPaletteOf             -> 2 处（L153 定义 + L5 文档注释引用）
```

---

## 三、第 3 步：main.dart 换主题

**改前（L57-66）**：
```dart
theme: ThemeData(
  colorSchemeSeed: Colors.orange,
  useMaterial3: true,
  brightness: Brightness.light,
),
darkTheme: ThemeData(
  colorSchemeSeed: Colors.orange,
  useMaterial3: true,
  brightness: Brightness.dark,
),
```

**改后**：
```dart
theme: buildCmpLightTheme(),
darkTheme: buildCmpDarkTheme(),
```

**新增 import**：`import 'ui/theme/app_theme.dart';`（插在 `trash.dart` 与 `ui.dart` 之间，保持字母序）

**GATE NO_ORANGE**：`v2/lib` 递归全查 `.dart` 文件，`Colors.orange` → **NONE_FOUND**（0 处）

---

## 四、★ GATE RENDER_UNCHANGED：界面颜色会变，这是预期

**结论先行**：**换主题后界面颜色必然变化，这是本卡的目的，不是渲染回归。** 下表数值由 Flutter 实际计算（我写了临时探针 `flutter test` 跑出来，不是手抄），探针用完已删除。

### 浅色模式

| 语义色 | 改前（`Colors.orange` 种子） | 改后（V1 令牌） | 变化 |
|---|---|---|---|
| `primary` 主色 | `#855318` 深棕橙 | `#B42318` 砖红 | 橙 → 红，明显 |
| `onPrimary` | `#FFFFFF` | `#FFFFFF` | 不变 |
| `secondary` 次色 | `#725A42` 棕 | `#1D4ED8` 蓝 | 棕 → 蓝，明显 |
| `error` | `#BA1A1A` | `#B91C1C` | 微调（几乎看不出） |
| `surface` 卡片底 | `#FFF8F5` 米白 | `#FFFFFF` 纯白 | 变白 |
| `onSurface` 正文 | `#211A14` 暖黑 | `#1F2328` 冷黑 | 微调 |
| `outline` 描边 | `#837468` 暖灰 | `#E5E7EB` 冷浅灰 | **描边变浅很多** |
| `scaffoldBg` 页面底 | `#FFF8F5` 米白 | `#F3F4F6` 冷浅灰 | 变冷 |
| `divider` 分隔线 | `#837468` 暖灰 | `#E5E7EB` 冷浅灰 | **分隔线变浅很多** |
| `focus` 焦点 | `#1F000000` 黑 12% | `#2563EB` 蓝 | **从半透明黑变实心蓝** |

### 深色模式

| 语义色 | 改前 | 改后（V1 令牌） | 变化 |
|---|---|---|---|
| `primary` 主色 | `#FDB975` 浅橙 | `#FF9B8F` 浅珊瑚 | 橙 → 珊瑚 |
| `onPrimary` | `#4A2800` 深棕 | `#FFFFFF` 白 | **深棕字变白字** |
| `secondary` 次色 | `#E1C1A4` 浅棕 | `#93C5FD` 浅蓝 | 棕 → 蓝 |
| `error` | `#FFB4AB` | `#FCA5A5` | 微调 |
| `surface` 卡片底 | `#19120C` 暖黑 | `#161A20` 冷黑 | 变冷 |
| `onSurface` 正文 | `#EFE0D5` 暖白 | `#E5E7EB` 冷白 | 微调 |
| `outline` 描边 | `#9D8E81` 暖灰 | `#2A3038` 深灰 | **描边变暗很多** |
| `scaffoldBg` 页面底 | `#19120C` 暖黑 | `#0F1115` 更深的冷黑 | 变暗变冷 |
| `divider` 分隔线 | `#9D8E81` 暖灰 | `#2A3038` 深灰 | **分隔线变暗很多** |
| `focus` 焦点 | `#1FFFFFFF` 白 12% | `#93C5FD` 浅蓝 | **从半透明白变实心蓝** |

### 会变的东西（按界面元素归类）

1. **主色系**：所有用 `colorScheme.primary` 的——按钮底色、选中项、Tab 指示器、开关、进度条 → **橙 → 砖红（浅）/ 珊瑚（深）**
2. **次色系**：`colorScheme.secondary` → **棕 → 蓝**
3. **页面与卡片底**：`scaffoldBackgroundColor`、`colorScheme.surface` → **暖色系 → 冷色系**
4. **描边与分隔线**：`outline`、`dividerColor` → **变浅（浅色）/ 变暗（深色）**，这一项视觉变化最明显
5. **焦点环**：`focusColor` → **半透明黑/白 → 实心蓝**，键盘导航时可见
6. **文字**：`textTheme` 的 5 档字号/行高/字重全部由 V1 令牌给定（`AppTextSize` / `AppLineHeight`），**文字大小可能变**
7. **不跟随主题的**：`v2/lib` 里硬编码的颜色（如 `Colors.red`、`Color(0xFF...)` 字面量）**不受影响**

**这是预期变化，不是渲染回归**：
- 本卡的目的就是把 Material 默认橙色主题换成 V1 设计令牌主题；
- 主色 `#B42318` / `#FF9B8F` 是 `visual/tokens.json` v0.2 的登记值，不是随手选的；
- 变化的每一项都能在上述对照表里追到来源。

**我没有跑 widget 快照比对**：因为**颜色必然变**，快照比对的结果一定是「全部不同」，没有判断价值。**有判断价值的是「变成什么」，所以给了上面的真实数值表。**

---

## 五、门禁

脚本：`.tmp/m262/run-gates-262.ps1`

```
FORMAT=PASS
ANALYZE=PASS
TEST=PASS
EXIT_FORMAT=0
EXIT_ANALYZE=0
EXIT_TEST=0
STAMP=20261215-121207
```

**日志**
- `gate-format-check-20261215-121207.log` → `Formatted 46 files (0 changed)`
- `gate-analyze-20261215-121207.log` → `No issues found! (ran in 2.2s)`
- `gate-test-20261215-121207.log` → **`00:09 +216: All tests passed!`**（216 条，与 #252 交单时相同，本卡没加测试也没减）

**TEST 判据是「退出码 0 **且** 输出含 `All tests passed!`」**——只看退出码时，一个测试都没跑也会是 0。

**没有红过。** 一次跑通。

---

## 六、文件清单（从盘上取）

**新增 2 个**：
| 文件 | 字节 | sha256 |
|---|---|---|
| `v2/lib/ui/theme/tokens.dart` | 3887 | `5d355b50bb9d67e3d00248bb8151eaab00770371371260dea3946c9ca013844d` |
| `v2/lib/ui/theme/app_theme.dart` | 7438 | `2adb4017394065cf607d1032751363a4d52dd2b0f1d663ab5695cc72dbc7555b` |

**改动 1 个**：
| 文件 | 字节 | sha256 |
|---|---|---|
| `v2/lib/main.dart` | 9543 | `e4ba5c4d05c682e562fbc78e8e74389910a4990887ac5bd162c8c72e6f3bdd63` |

**`main.dart` 改动内容**：删 10 行（两段 `ThemeData(...)`）+ 加 2 行（`buildCmpLightTheme()` / `buildCmpDarkTheme()`）+ 加 1 行 import。

---

## 七、GATE SCOPE：只改 v2/lib

**改动/新增全部在 `v2/lib` 下**（`v2/lib/main.dart` + `v2/lib/ui/theme/` 两个新文件）。

**没动的**：
- `visual/`：**零改动**（我读了 `visual/tokens.dart`，没写）。`visual/build-tokens.ps1` 也没动（第 5 步归生成器卡）。
- `app/lib/`：**零改动**（只读复制源）。
- `copy/`：**零改动**。
- `release/`：**零改动**（除了 `v2/lib` 本身）。
- `.tmp/`：我的脚本在 `C:\Users\Lolit\works\.tmp\m262\`，不在仓库内。

**临时探针已删**：`v2/test/colors_probe_262.dart`（为算颜色表临时写的）**已删除**，`v2/test` 目录里没有残留。

---

## 八、范围外的事：只报不改

### 8.1 `v2/lib/ui.dart` 的取色仍是硬编码（第 4 步，另排卡）

`ui.dart` 里大量直接用 `Colors.red`、`Theme.of(context).colorScheme.xxx`、以及硬编码 `Color(0xFF...)`。**换主题后，凡是走 `colorScheme` 的会跟着变，硬编码的不变**——这会造成**同一屏里有的元素变了、有的没变**。

**这是第 4 步要解决的**（卡面明写「另排卡」），我没动。**但请在排第 4 步时把这条作为已知状态。**

### 8.2 `v2/pubspec.yaml` 与 `app/pubspec.yaml` 的 `material_ui` 版本不同

```
app/pubspec.yaml   material_ui: ^1.1.0
v2/pubspec.yaml    material_ui: ^1.12.0
```

**两个包用同一套 `app_theme.dart`，但依赖版本不同。** 本卡能过是因为 `app_theme.dart` 只用到的 API（`ColorScheme` 具名参数、`InkSparkle`、`TextTheme`）在两个版本里都有。**若将来 V1 那份用到 1.12 新增的 API，v2 会先编过、app 可能编不过，反之亦然。**

**只报不改**（改 pubspec 不在本卡范围）。

### 8.3 `AppFocus` 令牌不存在（第 5 步）

`visual/tokens.dart` 里**没有 `AppFocus` 类**，但 `app_theme.dart` 用了 `p.focusRing`（`CmpPalette` 的字段，值来自 `AppColors.focusRing`，这个存在）。卡面第 5 步说「补 focus 输出（§2.3）」——**指的是给生成器补 `AppFocus`，不是 `focusRing`**。当前不影响本卡。

### 8.4 一处我不确定要不要算「问题」

`v2/lib/ui/theme/tokens.dart` 的头注是 `// 由 build-tokens.ps1 从 tokens.json 生成，请勿手改`（来自 `visual/tokens.dart` 原文）。

但 `v2/lib/ui/theme/app_theme.dart` 的头注说「`tokens.dart` 从 `visual/tokens.dart` 复制（app 包无法跨目录引用）」——**这句是从 V1 包带过来的，在 v2 语境下「app 包」指的应是 v2，但 v2 也不是 app 包**。

**这是复制带来的注释失准，不是代码问题。** 卡面要求「复制不许手改内容」，所以我没改。**要不要订正这句注释，请你裁。**

---

## 九、没覆盖的

- **没跑 widget 快照**：颜色必然变，快照比对只会得出「全不同」，无判断价值（理由见第四节）。
- **没验证 Android/PC 两端实际渲染**：本卡只到「主题对象构造正确 + analyze/test 过」这一层。真机/桌面端的实际观感需要另跑。
- **没验证 `CmpDensityScope` 的实际生效**：它需要组件树里显式包裹或按平台推断，本卡只复制了文件，没在任何屏里用它（第 4 步的事）。
