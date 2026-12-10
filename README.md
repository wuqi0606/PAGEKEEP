# 收藏聚合工具 · app 工程骨架

本目录是 Flutter 双端工程（Windows 桌面 + Android）的骨架，只产出「可构建的空壳 + 质量基线」，**不包含任何业务功能代码**。收藏聚合的页面、数据层、平台接入在后续卡片中实现。

## 环境要求

| 依赖 | 版本 / 要求 | 本机实测 |
| --- | --- | --- |
| Flutter SDK | 3.50.1（stable） | 3.50.1，Dart 3.14.0 |
| Visual Studio | 2022 生成工具，勾选「使用 C++ 的桌面开发」 | 14.44.35207，CMake 组件已装 |
| JDK（Android 构建） | 17 及以上 | Microsoft OpenJDK 21.0.13.1 |
| Android SDK | platforms;android-36、build-tools;36.0.0、platform-tools | 已安装并接受全部许可证 |
| Windows 开发者模式 | 「设置 → 系统 → 开发者选项 → 开发人员模式」 | 本机未开启；**Windows 桌面构建与 `flutter pub get` 需要它**（含 Windows 实现的插件要用符号链接），GitHub 托管 runner 默认已允许 |

Windows 桌面构建必须依赖 MSVC 工具链（`flutter build windows` 内部用 CMake + Visual Studio 生成器），只装 Flutter 是不够的。从 WebView 插件 `6.2.0-beta.3`（见下文「WebView 插件与 Android 构建适配」）起，工程带有 Windows 端插件实现，因此：

- 在 Windows 上执行 `flutter build windows` 前，必须先开启开发者模式（`start ms-settings:developers`），否则会报 `Building with plugins requires symlink support`；首次 `flutter pub get` 或依赖变动后重新拉依赖时同样可能要求该权限（依赖已就绪后普通 `flutter pub get` 可通过）。
- 只构建 Android APK 时不受影响；若依赖已装好（`dart pub get` 可绕过符号链接检查），`flutter build apk --debug` 可正常执行。

## 构建与运行

以下命令均在 `app/` 目录下执行。

```powershell
# 1. 拉依赖
flutter pub get

# 2. 跑起来看空壳（自动选择 Windows 桌面）
flutter run -d windows

# 3. 静态检查（不得有 error）
flutter analyze

# 4. 冒烟测试（当前全包 widget 测试，约 520 项）
flutter test

# 5. 构建 Windows 发布版（需先开启开发者模式，见上）
flutter build windows --release
# 产物：build/windows/x64/runner/Release/bookmark_hub.exe

# 6. 构建 Android debug APK（不受开发者模式影响）
flutter build apk --debug
# 产物：build/app/outputs/flutter-apk/app-debug.apk
```

> 本机 Windows 桌面包验证记录：`6.2.0-beta.3` 依赖更新后，在本机（未开开发者模式）执行 `flutter build windows --release` 会以「需要符号链接支持（Developer Mode）」失败，这是环境限制，不是代码问题；CI 的 `windows-latest` runner 允许符号链接，构建路径不受影响。开启开发者模式后命令可复跑通过。

Android 构建前需保证 `JAVA_HOME`、`ANDROID_HOME`（或 `ANDROID_SDK_ROOT`）指向有效目录，且已执行过 `sdkmanager --licenses` 接受许可证。本机可照抄的环境变量（本机已按此装好）：

```powershell
$env:JAVA_HOME    = 'C:\Users\Lolit\devtools\jdk-21.0.13.1+2'
$env:ANDROID_HOME = 'C:\Users\Lolit\devtools\android-sdk'
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
$env:Path = 'C:\Users\Lolit\devtools\flutter-gitee\bin;' + $env:Path
```


首次执行 `flutter build apk` 时，Flutter 3.50 的 Gradle 插件会强制安装 NDK 28.2.13676358（约 700MB）。这一步由插件内部触发，删掉 `build.gradle.kts` 里的 `ndkVersion` 行也不能跳过。若下载慢，可手工下载 `android-ndk-r28c-windows.zip` 解压到 `<ANDROID_HOME>/ndk/28.2.13676358`（压缩包根目录 `android-ndk-r28c/` 里的内容整体放进去，其中自带的 `source.properties` 标明 `Pkg.Revision = 28.2.13676358`）。

## 关键依赖

| 依赖 | 版本 | 用途 |
| --- | --- | --- |
| material_ui | ^1.1.0 | Flutter 材质组件（本版本 Flutter 已把 Material 拆成独立包） |
| sqflite_common_ffi | ^2.4.7 | 数据层用的 SQLite 驱动；纯 Dart FFI 实现，Windows 上可直接开内存库跑测试，不需要 build_runner 代码生成 |
| flutter_inappwebview | 6.2.0-beta.3 | P-04 WebView 登录页的页内拦截（Android 实现 1.2.0-beta.3）；**不要随意改回 6.0.0/6.1.5**，原因见下节 |

`sqflite_common_ffi` 由数据层卡片（#9）提出并经本卡加入，数据层接口按 `DatabaseFactory` 抽象编写，将来换 drift 或原生 sqflite 只改实现层。

### WebView 插件与 Android 构建适配（#67）

**结论**：`flutter_inappwebview` 定在 `6.2.0-beta.3`（2026-02 发布），`flutter build apk --debug` 可出包；工程继续用 Flutter 3.50 要求的 AGP 9.3.1 / Gradle 9.5 / Kotlin 2.4.20。

**为什么不是 6.0.0 / 6.1.5**：这两个版本的 Android 实现（`flutter_inappwebview_android 1.1.3`）的 `build.gradle` 还在用 `getDefaultProguardFile('proguard-android.txt')`，该写法已被 AGP 9 移除，APK 在插件求值阶段直接失败。`6.2.0-beta.3` 的 Android 实现 `1.2.0-beta.3` 已改用 `proguard-android-optimize.txt`，实测通过。

**为什么不能降 AGP**：Flutter 3.50 的 Gradle 插件内置了版本下限（`packages/flutter_tools/gradle/src/main/kotlin/DependencyVersionChecker.kt`）：AGP 低于 9.1.1、Gradle 低于 9.3.1、Kotlin 低于 2.4.10 会直接报错。因此「降 AGP 8.x」这条路在 Flutter 3.50 上走不通。

**取舍与风险**：
- `6.2.0-beta.3` 是预发布版本，但它是当前唯一同时满足「支持 AGP 9」与「官方维护」的组合；发布前需回归 P-04 WebView 页内拦截（真机）。
- 升级后 Windows 端多出插件实现（`flutter_inappwebview_windows 0.7.0-beta.3`），因此 Windows 构建要求开发者模式（见环境要求）；Android 构建不受影响。
- 若团队不接受预发布依赖，回退路线是 `6.0.0` + P-04「系统浏览器打开 + 手动粘贴」降级方案（页内拦截记 v0.2），APK 因 AGP 9 仍红，见 #67 任务回帖。

**复验命令（本机实测 2026-12-09）**：

```powershell
dart pub get                          # 或（开开发者模式后）flutter pub get
flutter analyze                       # No issues found!
flutter test                          # +524 ~1: All tests passed!
flutter build apk --debug             # √ Built build\app\outputs\flutter-apk\app-debug.apk（164,198,799 字节）
```

### sqlite3 使用系统库的原因

`sqflite_common_ffi` 依赖的 `sqlite3` 3.9.3 默认会从 GitHub Releases 下载预编译动态库（`sqlite3.x64.windows.dll`）。本机访问 github.com 超时（`SocketException ... errno = 121`），会让 `flutter test` 与 `flutter build windows` 在 native assets 阶段直接失败。因此在 `pubspec.yaml` 里加了：

```yaml
hooks:
  user_defines:
    sqlite3:
      source: system
      name:
        windows: winsqlite3   # Windows 自带 winsqlite3.dll
        default: sqlite3
```

改为使用操作系统自带的 SQLite，构建与测试都不再联网下载。若将来需要 SQLite 的特定编译选项（如 FTS5、加密），把 `source` 改回 `sqlite3` 并保证能访问 GitHub，或按官方文档用 `source: source` 自行编译。

## 构建环境适配（本机网络）

本机访问 `dl.google.com`（Google Maven）会超时，导致 Gradle 解析 Android 依赖失败。`android/build.gradle.kts` 与 `android/settings.gradle.kts` 的仓库列表里，在 `google()` / `mavenCentral()` 之前加了公开镜像（阿里云 Google/公共镜像）以及 Flutter 引擎工件仓库 `storage.googleapis.com/download.flutter.io`。这些仓库坐标与官方一致，网络正常的 CI 上同样可用；如果团队不接受镜像优先，可以删掉前面的 `maven(...)` 行恢复官方顺序。



## 目录结构

```text
app/
├─ lib/main.dart          # 应用外壳（页面路由由 #64 接入）
├─ lib/pages/             # 各页面实现（collect/search/onboard/import/login/tags/activity 等）
├─ lib/data/              # 数据层与平台接入（sqflite、仓库接口）
├─ test/                  # 全包 widget 测试
├─ android/               # Android 平台工程（flutter create 生成）
├─ windows/               # Windows 桌面平台工程（flutter create 生成）
├─ analysis_options.yaml  # 静态分析规则
└─ pubspec.yaml           # 依赖与版本
```

## 持续集成

仓库根目录的 `.github/workflows/flutter-ci.yml` 在 push 与 pull_request 时执行三个 job：

| Job | 运行环境 | 内容 |
| --- | --- | --- |
| analyze-and-test | ubuntu-latest | `flutter pub get`、`flutter analyze`、`flutter test` |
| build-windows | windows-latest | `flutter build windows --release`，并上传产物 |
| build-android | ubuntu-latest | `flutter build apk --debug`，并上传 APK |

三个 job 的 Flutter 版本都固定为 3.50.1，与本地一致。

## 后续接入说明

- Android 侧若要上架，需要在 `android/app/build.gradle.kts` 里把 `applicationId` 从 `com.shizang.bookmark_hub` 改成正式包名，并配置签名。
- Windows 侧安装包（MSIX / Inno Setup）不在本卡范围，后续单开卡片。
