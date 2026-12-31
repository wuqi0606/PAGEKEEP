# 藏页 PAGEKEEP 项目规则

本仓库根目录即 Flutter 工程根目录（`C:\Users\Lolit\Documents\.workspace\IdeaProjects\pagekeep`）。接续开发前先读 `README.md` 与 `docs/arch/架构重构交接.md`。

## Windows 构建（必须遵守）

1. **首次构建、清空 `build\windows`、修改 `windows/CMakeLists.txt` 或可执行目标名后**，必须执行完整构建脚本：

   ```powershell
   pwsh -NoProfile -File tool\build_windows.ps1 -Clean
   ```

   禁止直接运行 `flutter build windows --release --no-pub`。VS 生成器默认在 Debug 配置下做编译器探测，本机曾两次出现 `link.exe` 链接探测程序时单核跑死超过 10 分钟；脚本用 `-DCMAKE_TRY_COMPILE_CONFIGURATION=Release` 预配置解决，实测配置 3–6 秒、清缓存完整构建约 5 分钟。

2. **已有构建缓存的日常构建 / 交付前构建**，必须执行增量脚本：

   ```powershell
   pwsh -NoProfile -File tool\build_windows.ps1
   ```

3. 脚本内置规则：
   - 构建前检查正在运行的 `pagekeep`，占用产物时明确报错，需先关闭应用。
   - 校验已有 CMake 缓存必须来自 `Visual Studio 17 2022` 生成器。
   - 配置 90 秒、构建 90 秒无新日志时警告；配置 120 秒 / 构建 180 秒无进展自动中止并结束构建进程树（总超时 900 秒）。
   - 日志位置：`build\windows\x64\configure.log`、`configure.err.log`、`flutter_build_release.log`、`flutter_build_release.err.log`。

4. 禁止用 Ninja 替代：`flutter_inappwebview_windows` 依赖 MSBuild 的 NuGet `.targets`，且 Ninja 会把 `/wd4100` 错误转义成 `/wd"4100"` 导致 `cl` 报 D8021。若 `build\windows` 删除失败，先关闭占用进程并确认目录已清空，禁止在残留缓存上继续构建。

5. 构建按需触发：代码小步修改阶段不要每次都构建 Windows 安装包，交付或需要实机验证时再构建；只交付用户要求的平台。

## 其他验证

- 交付前再执行一次静态检查、测试和边界校验；小改动用对应测试文件验证，不要每次改动都跑全量测试。
- 中文界面文案有文案库校验，修改 `lib/ui/strings.dart` 或带 `///` 文案键注释的常量时需同步仓库根 `ui-copy/ui-strings.json`。
- 条目 schema 在 `docs/schema/item.schema.json`；架构文档在 `docs/arch/`。
