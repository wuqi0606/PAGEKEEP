# 收藏箱域页面 v0.1（P-08 列表 / P-09 详情 / P-11 搜索）

本目录实现收藏箱域的三个页面，依据 `design/implementation-spec/P-08-收藏箱列表.md`、
`P-09-条目详情.md`、`P-11-搜索页.md`，复用 #46 的 CMP 组件、#9 的数据层与
`lib/write/` 的写操作路由（乐观更新、unknown 回读、防抖）。文案统一走
`copy/ui-strings.json` 的 key，不在页面里写中文字面量。

## 文件

```text
lib/pages/collect/
├── README.md              # 本说明
├── collect.dart           # 导出入口（页面 + 依赖 + 文案）
├── collect_copy.dart      # CollectCopy（按 key 取文案 + 占位符）、CollectTruncation、
│                          #   InMemorySearchHistory、CollectDeps（页面依赖注入）
├── copy_bundle.dart       # copy/ui-strings.json 的 Dart 快照（只读，别手改）
├── collect_widgets.dart   # 三页共用：来源/平台角标、筛选条、操作行（收藏/点赞/分享/
│                          #   待确认/重新检查）、截断横幅、骨架屏、高亮文本
├── inbox_page.dart        # P-08InboxPage 收藏箱列表
├── item_detail_page.dart  # P09ItemDetailPage 条目详情（含抽屉形态）
└── search_page.dart       # P11SearchPage 搜索页
```

## 页面行为（与规格逐条对应）

- **P-08 列表**：按 `content_key` 聚成内容卡（收藏/点赞/分享同一内容只出一张卡）；
  顶部截断横幅（同步条数 vs 平台声明），来源/平台筛选条**可多选**（再点取消，
  「全部」一键清空），长按进多选并显示「已选 N」+ 加标签 / 加入集合 / 取消；
  排序入口按收藏时间「新→旧 / 旧→新」切换（切换后列表重排、筛选与选中状态保持，
  默认新→旧，取值复用规格的排序枚举口径）；「按内容分组」tabs 可在分组视图与
  平铺视图（每个来源行一张卡）间切换；卡片元信息行显示作者 + 来源夹名 + 收藏时间，
  徽标按收藏/点赞/书签固定顺序最多两个、其余折叠成 +N；点卡片回调
  `onOpenDetail(id)`；写操作经 `WriteRouter` 乐观更新，失败页内横幅 + 回滚，
  unknown 显示「待确认」角标与「重新检查」；离线时收藏/点赞置灰给 toast，
  浏览与分享不受影响；四态（加载/空/失败/离线）齐全。顶部「搜索」入口走
  宿主回调 `onOpenSearch`（P-11 由外壳接入）。
- **P-09 详情**：字段两列（平台/来源/收藏时间/作者/来源收藏夹/标签/备注，有才
  显示），操作行与列表一致；「加备注」就地编辑（多行、2000 字上限，空备注=清空，
  超长拒绝写入并保留编辑内容；超限时输入框字数计数转红、边框进 error 态，
  缺一条「备注最多 2000 字」的专用文案 key，已在 #65 Thread 登记 `fail.note_too_long`，
  页面不硬编码中文）、「删除本地」二次确认（dialog.delete.* 文案，
  确认后软删并通知宿主，删除本地 ≠ 平台取消收藏）；备注保存后详情字段即时刷新
  （列表卡片不展示备注，重进详情仍可见）；失效条目显示「已失效」角标、
  打开入口换成平台搜索；离线横幅 + 写入口禁用提示，复制链接仍可用；写失败横幅与
  回滚、待确认状态与重新检查入口；`asDrawer` 形态为底部抽屉（收起 70% 高，
  把手可点上拉/收，上拉/收各给一次轻提示）。
- **P-11 搜索**：300ms 防抖、关键词最多 64 字（截断并提示，不把整段发出去）；
  只搜已同步数据；无结果给说明 + 去同步入口；历史记录（`SearchHistory`，
  默认内存实现）与清空历史（`CmpConfirmDialog` 危险确认）；离线横幅说明
  「搜索的是本机已同步的数据」，范围注记给出已同步条数与上次同步时间；
  Esc 清空搜索框并提示（只清框、不清历史），Ctrl/⌘+K 聚焦搜索框。

## D9 写开关口径（以既有拍板为准）

写操作**默认开启**，按平台能力开关：`CollectDeps.writeCapablePlatforms` 默认
`{Platform.bilibili}`（与 `writeExecutors` 注册表一致），`canWrite(platform)` 判断
该平台是否在集合里；宿主装配时应传 `graph.writeExecutors.keys` 保持一致。不在集合
里的平台不渲染收藏/点赞入口（写了也只会得到「平台不支持」），保留分享。不要改成
「全局默认隐藏」。

## 未实现项（本卡不渲染入口或只接线不落地）

- **加入集合（多选动作）**：集合存储（collections 表/仓储）v1 未落地，页面入口
  照常可见，动作走宿主回调 `CollectDeps.onAddToCollection`（交给外壳打开集合
  选择器并写入）；宿主未接线时只给 `toast.collection_pending` 轻提示，不伪造
  加入成功。集合存储卡落地后由外壳接真选择器，页面不用改。
- 其余按钮（复制链接、在浏览器打开、编辑标签、加备注、删除本地）已实现：
  编辑标签走最小弹窗（输入 → 确认 → 写 `ItemTagRepository` → 刷新字段）；
  加备注走 `ItemRepository.updateNote`（逐字按 UTF-16 长度判 2000 上限，与数据层
  同口径）；删除本地走 `CmpConfirmDialog` + `ItemRepository.deleteLocal` 软删，
  成功后调 `CollectDeps.onDeleted(itemId)` 让外壳把该条从列表移除。

## 测试与验证

```powershell
cd app
flutter analyze                                  # 0 error（本域；app_shell 的历史红点另算）
flutter test test/pages/collect                   # 本域 45 项全绿（p08 19 / p09 14 / p11 8 / 快照 4）
flutter test                                     # 全量跑；非本域文件的历史红点与本次改动无关
```

测试文件（`app/test/pages/collect/`）：

- `collect_fixtures.dart`：内存库 `AppGraph.openInMemory`、假 B 站传输、写策略门、
  页面宿主（亮色主题 + Scaffold，视口 1200×900）、`opButton`/`filterChip` 等定位
  助手；
- `copy_bundle_test.dart`：逐条比对 `copy_bundle.dart` 与
  `copy/ui-strings.json`，防文案漂移（快照在 #62 文案定稿后一次性重生成）；
- `p08_inbox_test.dart`（19 项）、`p09_detail_test.dart`（14 项）、
  `p11_search_test.dart`（8 项）：覆盖默认/空/失败回滚/离线四态、来源多选与
  清空、排序切换与状态保持、分组/平铺切换、徽标 2+N、搜索入口、多选加标签与
  加入集合（接线/未接线）、写成功与失败回滚、unknown 不当作成功、截断横幅、
  D9 按平台开关、抽屉形态、备注保存/清空/超长拒绝、删除本地确认/取消/成功、
  防抖与 64 字截断、历史与清空确认、Esc/Ctrl+K 快捷键。

## 已知取舍

- 页面依赖全部从 `CollectDeps` 注入（数据库、写路由、离线标志、上次同步时间、
  写开关、回调），页面自身不建路由、不初始化数据库，方便单测与后续外壳替换；
- README 里没写「文案清单之外新增 key」——三页 89 个 key 全部来自已验收的
  `copy/ui-strings.json`（#62 定稿后重生成快照）；本卡新增的排序/多选/分组/
  加入集合提示 key 由 #62 补齐，本卡（加备注/删除本地）复用已有
  `btn.edit_note`、`btn.delete_local_item`、`dialog.delete.*`、`guide.field_note`、
  `btn.cancel`，页面没有硬编码中文。
