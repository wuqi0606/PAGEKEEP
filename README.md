# 藏页 PAGEKEEP

本地优先的多平台收藏聚合应用，Flutter 实现，Windows 与 Android 共用一套代码；当前版本 `2.0.10+1`。中文名「藏页」，英文名「PAGEKEEP」；Dart 包名 `pagekeep`、Android applicationId `com.pagekeep.app`、Windows 数据目录 `%APPDATA%\com.pagekeep\PAGEKEEP`、数据库 `pagekeep.db`、备份 generator `pagekeep`。首次启动会把旧标识下的本地数据一次性迁移到新目录与新键名。

- 聚合平台：B站、知乎、小黑盒、小红书（平台适配器可扩展）。
- 界面：`fluent_ui 4.18.2` 原生控件，统一 Fluent 2 视觉；Windows 与 Android 同等支持，跟随系统亮/暗主题。品牌图标由 `tool/gen_brand_assets.py` 生成，导航栏/任务栏/Android 启动器共用一套；平台图标取官方应用图标放在 `assets/platforms/`。
- 账号：顶部右侧账号胶囊展开已登录平台列表（头像带官方平台角标 + 昵称），仅右侧跳转按钮可点，调用系统默认浏览器打开对应个人中心；全部平台已登录时隐藏「登录其他平台」入口。
- 数据：本地 SQLite（drift，schema v9），无自建服务端。

## 目录

```text
.
├─ lib/
│  ├─ main.dart            入口：FluentApp + StartupGate
│  ├─ app/                 组合根、AppScope、启动分流、首页外壳
│  ├─ core/                无业务基础能力（HTTP 传输）
│  ├─ domain/              纯 Dart 模型与契约（不依赖 Flutter/数据库）
│  ├─ data/                SQLite、平台适配器、正文抓取、备份、安全存储
│  ├─ features/            按业务垂直切分的页面（auth/inbox/reader/sync_units/...）
│  └─ ui/                  Fluent 主题令牌、公共组件、全局文案
├─ android/                Android 构建工程
├─ windows/                Windows 构建工程
├─ assets/                 品牌与平台图标
├─ docs/
│  ├─ arch/                架构说明、拆分边界、交接清单
│  └─ schema/              条目数据 schema
├─ ui-copy/                界面文案库与文案对照表
├─ tool/                   边界校验、品牌资产生成、Windows 构建脚本
├─ test/                   业务与组件测试
├─ pubspec.yaml
└─ README.md
```

架构约定与依赖方向见 `docs/arch/架构说明.md`；接续开发先读 `docs/arch/架构重构交接.md`。

## 构建

先在仓库根 `C:\Users\Lolit\Documents\.workspace\IdeaProjects\pagekeep` 执行 `flutter pub get`。本机 Flutter SDK 位于 `C:\Users\Lolit\devtools\flutter-gitee\bin`。

### Windows

Windows 构建统一通过 `tool/build_windows.ps1`，**不要**在首次构建或清缓存后直接执行 `flutter build windows`：

```powershell
cd C:\Users\Lolit\Documents\.workspace\IdeaProjects\pagekeep

# 日常增量构建 / 交付前构建
pwsh -NoProfile -File tool\build_windows.ps1

# 首次构建、清空 build\windows、改了 CMake 目标名后
pwsh -NoProfile -File tool\build_windows.ps1 -Clean
# 产物：build\windows\x64\runner\Release\pagekeep.exe
```

脚本会先用 Visual Studio 生成器并以 `CMAKE_TRY_COMPILE_CONFIGURATION=Release` 预配置，再调用 Flutter 构建；同时检查藏页是否占用产物、监控配置/构建无进展超时，并把日志写到 `build\windows\x64\configure.log` 与 `flutter_build_release.log`。

原因：VS 生成器默认在 Debug 配置下做编译器探测，本机曾出现 `link.exe` 链接探测程序时单核跑死、两次卡住超过 10 分钟；设置 Release 探测后配置约 3–6 秒完成。不要改用 Ninja：`flutter_inappwebview_windows` 依赖 MSBuild 的 NuGet `.targets`，Ninja 下还会把 `/wd4100` 错误转义为 `/wd"4100"` 导致 `cl` 报 D8021。若 `build\windows` 删除失败，先关闭占用进程并确认目录已清空，不要在残留缓存上继续构建。

### Android

```powershell
$env:JAVA_HOME        = 'C:\Users\Lolit\devtools\jdk-21.0.13.1+2'
$env:ANDROID_HOME     = 'C:\Users\Lolit\devtools\android-sdk'
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
cd C:\Users\Lolit\Documents\.workspace\IdeaProjects\pagekeep
flutter build apk --release --no-pub
# 产物：build\app\outputs\flutter-apk\app-release.apk
```

- Android 工程使用 AGP 9.3.1 / Gradle 9.5.0 / Kotlin 2.4.20；镜像配置在 `android/settings.gradle.kts` 与 `android/build.gradle.kts`。
- `flutter.properties` 记录本机 Flutter SDK 路径，换机器时调整。

## 数据与内容

- 表结构与 schema 版本在 `lib/data/db/tables.dart`、`lib/data/db/database.dart`（schema v9，`tags` 表含颜色列）；修改表定义或迁移后执行 `dart run build_runner build` 重新生成 `database.g.dart`。
- 连接由 `drift_sqflite` 承载：Android 走 sqflite，Windows/测试走 `sqflite_common_ffi`；升级前自动备份、失败回退由 `openLibraryWithBackup` 负责。
- 正文内容模型在 `lib/domain/content/`（sealed `ContentBlock` + 七种块类型），由知乎/小黑盒内容源抓取并缓存到 SQLite。
- 凭证由 `flutter_secure_storage` 按平台保存，不写入 SQLite，也不进入备份。

## 验证

```powershell
flutter analyze --no-pub
flutter test --no-pub
dart tool/verify_boundaries.dart
```

- `verify_boundaries.dart` 检查分层越界、根目录遗留文件、`AppDatabase` 泄漏、生产 `InMemory*` 实现，以及 `lib/` 中是否残留 Material 依赖。
