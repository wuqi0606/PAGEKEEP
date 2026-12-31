# 藏页 PAGEKEEP

本地优先的多平台收藏聚合应用，Flutter 实现，Windows 与 Android 共用一套代码；当前版本 `2.0.10+1`。中文名「藏页」，英文名「PAGEKEEP」；Dart 包名、Android applicationId 与 Windows 数据目录为兼容已有安装与本地数据继续沿用旧标识。

- 聚合平台：B站、知乎、小黑盒、小红书（平台适配器可扩展）。
- 界面：`fluent_ui 4.18.2` 原生控件，统一 Fluent 2 视觉；Windows 与 Android 同等支持，跟随系统亮/暗主题。品牌图标由 `tool/gen_brand_assets.py` 生成，导航栏/任务栏/Android 启动器共用一套；平台图标取官方应用图标放在 `assets/platforms/`。
- 账号：顶部右侧账号胶囊展开已登录平台列表（头像带官方平台角标 + 昵称），仅右侧跳转按钮可点，调用系统默认浏览器打开对应个人中心；全部平台已登录时隐藏「登录其他平台」入口。
- 数据：本地 SQLite（drift，schema v9），无自建服务端。

## 目录

```text
v2/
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
├─ docs/arch/              架构说明、拆分边界、交接清单
├─ tool/                   边界校验等脚本
├─ test/                   业务与组件测试
└─ pubspec.yaml
```

架构约定与依赖方向见 `docs/arch/V2-架构说明.md`；接续开发先读 `docs/arch/V2-本轮架构重构交接.md`。

## 构建

先在仓库根 `release/rust/bookmark_hub/app/v2` 执行 `flutter pub get`。本机 Flutter SDK 位于 `C:\Users\Lolit\devtools\flutter-gitee\bin`。

### Windows

```powershell
$env:PATH = "C:\Users\Lolit\devtools\flutter-gitee\bin;C:\Users\Lolit\devtools;$env:PATH"
cd release\rust\bookmark_hub\app\v2
flutter build windows --release --no-pub
# 产物：build\windows\x64\runner\Release\pagekeep.exe
```

若 CMake 首次配置卡住，先执行一次（PowerShell 中 `-D...` 整段加引号）：

```powershell
cmake -S windows -B build\windows\x64 -G "Visual Studio 17 2022" -A x64 `
  '-DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY' '-DFLUTTER_TARGET=lib/main.dart' '-DBUILD_TYPE=release'
```

### Android

```powershell
$env:JAVA_HOME        = 'C:\Users\Lolit\devtools\jdk-21.0.13.1+2'
$env:ANDROID_HOME     = 'C:\Users\Lolit\devtools\android-sdk'
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
cd release\rust\bookmark_hub\app\v2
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
cd release\rust\bookmark_hub\app\v2
flutter analyze --no-pub
flutter test --no-pub
dart tool/verify_boundaries.dart
```

- `verify_boundaries.dart` 检查分层越界、根目录遗留文件、`AppDatabase` 泄漏、生产 `InMemory*` 实现，以及 `lib/` 中是否残留 Material 依赖。
