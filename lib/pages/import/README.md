# 书签导入（P-16 → P-17 → P-18）

v0.1 的浏览器书签导入模块：自动检测本机 Chrome/Edge 书签 → 解析预览与去重 → 入库结果。范围与交互以 `design/implementation-spec/flows.md` 的 P-16/P-17/P-18 与 `design/implementation-spec/pages.md` 为准。

## 文件

| 文件 | 职责 |
| --- | --- |
| `bookmark_source.dart` | 桌面端检测 Chrome/Edge 的 Bookmarks 文件、按路径读内容、手动选 HTML（宿主注入文件选择）。Android/离线返回空列表，只走手动选文件。 |
| `import_engine.dart` | `planImport` 分桶（新增/重复/内容变化/无效）+ 文件夹分组（含祖先层级）；`runImport` 分批入库、写批次号；`selectedImportable` 计算勾选条数。 |
| `import_pages.dart` | P-16 入口（检测卡/手动选文件/拖拽区/解析进度与失败）、P-17 预览（统计、四分支、文件夹勾选、10 层折叠）、P-18 结果（结果块、失败明细、重试/查看/再次导入）。 |
| `import_copy.dart` | 从 `copy/ui-strings.json` 生成的文案快照，页面只用 key 取词。 |
| `copy_bundle.dart` | 与 `ui-strings.snapshot.json` 逐条一致的本域文案表。 |
| `import.dart` | 模块导出。 |

## 验证命令

均在 `app/` 下执行：

```powershell
# 静态检查（不得有 error）
dart analyze lib/pages/import test/pages/import
flutter analyze

# 本域测试（引擎 + 三页状态机 + 文案防漂移 + 三页真实路由串联）
flutter test test/pages/import

# 全量回归
flutter test
```

文案源在仓库根目录 `copy/ui-strings.json`，重新生成用根目录命令 `node copy/build-copy.mjs`；页面不得硬编码中文，新增 key 先去 copy 侧登记。

## 实测记录

- 2026-12-09：真实 Edge 导出（`node poc/scripts/bookmarks.mjs --export <路径>`，本机 2,555 条 URL、169 个文件夹、最深 5 层）由本模块解析：`entries=1166 folders=169 issues=0 dups=1389`。文件内重复 URL 按规范化 URL 剪枝，所以预览统计的「新增 + 重复」合计仍等于导出总条数；条数随本机新增书签自然变化，不是固定值。
- P-16 在 Windows 上自动检测到本机 Chrome/Edge 的 Bookmarks 文件；Android 与离线模式不自动检测，只接受手动选择/拖入 HTML。
- 打开真实导出复跑：设置环境变量 `IMPORT_EXPORT_HTML=<html 路径>` 后运行
  `flutter test test/pages/import/real_export_check_test.dart`（未设置时该测试跳过，不依赖本机数据）。
