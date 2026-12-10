# CMP 组件基座（app/lib/ui/）

Flutter 共享组件基座 v0.1——#7 视觉规范（设计令牌与组件状态）、#20 可访问性
规范 v0.2（暗色与键盘焦点）的 CMP 组件落地。**不实现任何 P0 页面**，
页面归 UI 页面实现卡；组件文字一律参数传入（key 由页面卡从 copy/ 注入），
本卡不依赖 #38 文案进度。

## 文件结构

```text
lib/ui/
├── cmp_ui.dart        # 导出入口
├── cmp_foundation.dart# CmpFocusable（键盘焦点环）、CmpPlatform、tone 枚举
├── theme/
│   ├── tokens.dart    # 令牌常量（从 visual/tokens.dart 复制，勿手改）
│   └── app_theme.dart # 亮暗调色板 + 密度作用域 + ThemeData
└── widgets/           # CMP 组件（对照表见下）
```

## CMP 对照表（组件 ↔ 编号 ↔ 规范出处，不漏不增）

| CMP | 组件 | 文件与入口 | 规范出处 |
| --- | --- | --- | --- |
| CMP-01 | hero 引导区 | widgets/cmp_hero.dart `CmpHero` | ui-qa 清单 CMP-01；visual §4.12 hero |
| CMP-02 | banner 横幅 | widgets/cmp_banner.dart `CmpBanner`（四种 tone） | CMP-02；visual §4.10-4.11 |
| CMP-03 | cards 平台卡 | widgets/cmp_card.dart `CmpSourceCard` | CMP-03；visual §4.4 |
| CMP-04 | checks 勾选项 | widgets/cmp_check_row.dart `CmpCheckRow`（禁用必给原因） | CMP-04；visual §4.12、P-05 机检点 |
| CMP-05 | fields 字段 | widgets/cmp_rows.dart `CmpFieldRow`/`CmpFieldGroup` | CMP-05；visual §4.12 |
| CMP-06 | buttons 按钮 | widgets/cmp_buttons.dart `CmpButton`（主/次/幽灵/危险/禁用） | CMP-06；visual §4.1 |
| CMP-07 | progress 进度 | widgets/cmp_item_ops.dart `CmpProgress`（null=不定进度） | CMP-07；visual §4.12 |
| CMP-08 | stats 统计块 | widgets/cmp_card.dart `CmpStatBlock`（0 值也显示） | CMP-08；visual §4.12 |
| CMP-09 | result 结果摘要 | widgets/cmp_result_block.dart `CmpResultBlock`（三 tone 左边框 4px） | CMP-09；visual §4.10 |
| CMP-10 | qr 二维码 | widgets/cmp_qr.dart `CmpQrView`（倒计时文字 + 过期态） | CMP-10；visual §4.12 |
| CMP-11 | webview 容器 | widgets/cmp_webview_container.dart `CmpWebviewContainer`（加载/失败/离线/就绪） | CMP-11；visual §4.12；真实 WebView 属 P-04 页面卡 |
| CMP-12 | empty 空态 | widgets/cmp_empty_state.dart `CmpEmptyState`（虚线框+标题+说明+主按钮） | CMP-12；visual §4.9 |
| CMP-13 | detail 详情 | widgets/cmp_detail.dart `CmpDetail` | CMP-13；visual §4.12；抽屉承载属页面层 |
| CMP-14 | table 表格 | widgets/cmp_table.dart `CmpTable`（表头+分隔线，无斑马纹） | CMP-14；visual §4.12 |
| CMP-15 | rows 列表行 | widgets/cmp_rows.dart `CmpRow`（行高 64/48/72，标题省略） | CMP-15；visual §5 |
| CMP-16 | tabs 标签页 | widgets/cmp_table.dart `CmpTabs`（选中 pill；键盘 Tab 聚焦 + Enter/Space 切换） | CMP-16；visual §4.12 |
| CMP-17 | items 条目卡片 | widgets/cmp_item_card.dart `CmpItemCard`（徽标/来源/失效灰显/多选） | CMP-17；visual §4.5 |
| CMP-18 | note 提示条 | widgets/cmp_note.dart `CmpNote`（浅底说明不抢层级） | CMP-18；visual §4.12 |
| CMP-19 | ops 条目操作 | widgets/cmp_item_ops.dart `CmpOpButton`/`CmpPendingOps`（激活/禁用/待确认） | CMP-19；visual §4.6 |
| CMP-20 | shareSheet 分享 | widgets/cmp_detail.dart `CmpShareSheet`/`CmpShareOption`（安卓底部面板 4 项；PC toast 走 CmpToast） | CMP-20；visual §4.7 |
| CMP-21 | statusChip 角标 | widgets/cmp_chip.dart `CmpStatusChip`/`CmpPlatformChip`（五色+成功类） | CMP-21；visual §4.8 |
| CMP-22 | annotation 评审标注 | widgets/cmp_annotation.dart `CmpAnnotation`（debug 专用，release 抛错） | CMP-22；visual §4.12（评审工具不进产品） |
| CMP-23 | details 失败明细 | widgets/cmp_result_block.dart `CmpFailureDetails`（可展开；可重试才显示重试） | CMP-23；visual §4.10 |
| CMP-24 | dialog 确认弹窗 | widgets/cmp_dialog.dart `CmpConfirmDialog`（焦点锁+危险样式+默认焦点在取消） | CMP-24；visual §4.12；a11y §3.2 |

toast（轻提示，PC 复制链接反馈）在 widgets/cmp_dialog.dart `CmpToast`
（不属于 CMP 编号清单，依据 visual §4.7 PC 轻提示：深底白字 pill 2 秒）。

## 主题与令牌

- `theme/tokens.dart`：与 `visual/tokens.dart`（v0.2）逐值一致；改值只走
  `visual/tokens.json` → `build-tokens.ps1` → 复制同步，不在组件里写死取值。
- `theme/app_theme.dart`：`CmpPalette`（亮/暗两套语义色）、`cmpPaletteOf()`
  组件统一取色入口、`CmpDensityScope`（PC/安卓密度，缺省按平台推断）、
  `buildCmpLightTheme()` / `buildCmpDarkTheme()`（应用 ThemeData）。
- 组件状态常量 `CmpStates`：禁用 45%、失效卡 70%。

## 无障碍基础（a11y v0.2 口径）

- 焦点环：`CmpFocusable` 2px focusRing + offset 2，仅键盘导航
  （highlightMode == traditional）时出现；圆角跟随控件外形。
- Enter/Space 激活：可聚焦容器响应键盘激活（列表整卡可操作）。
- Semantics：横幅/空态/角标/卡片/表格等带 label；操作按钮 `toggled`
  表达 aria-pressed（与文案同步由调用方保证）；横幅 error/warn 标
  liveRegion；toast 不抢焦点（liveRegion polite）。
- 弹窗：showDialog 自带遮罩 + 焦点锁（closedLoop 循环）+ 关闭回触发元素；
  危险确认默认焦点在「取消」。
- 禁用项原因：CMP-04 禁用必须带原因文案（assert 钉死）。

## 测试

```powershell
cd app
cmd /c "C:\Users\Lolit\devtools\flutter-gitee\bin\flutter.bat" test test\ui
```

- widget 测试覆盖（52 条，全过）：每组件状态渲染断言；亮暗两主题取色
  （按钮/角标/结果块/表格逐色断言）；焦点环实际着色（亮/暗 focusRing，
  失焦消失）；Tab 焦点导航（每个可操作卡/行/标签只占一个 tab 停靠点）；
  Enter/Space 激活；CMP-04、CMP-14 的 assert 真实触发；CMP-16 键盘切换；
  CMP-24 默认焦点在取消、Esc 关闭、关闭后焦点回触发元素；toast 不抢焦点。
- 不发真实网络、不依赖文案库；文字全部测试内传参。
