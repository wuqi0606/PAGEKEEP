# 藏页 PAGEKEEP

本地优先的多平台收藏聚合应用，使用 Flutter 开发，支持 Windows 和 Android。

> 项目仍在开发中，目录、功能和界面都可能继续调整。

## 当前功能

- 聚合 B站、知乎、小黑盒、小红书等平台收藏
- 本地 SQLite 存储，不需要自建服务端
- Fluent UI 界面，支持浅色/深色主题与主题色设置
- 平台账号登录、收藏同步、正文阅读、标签、回收站、备份与恢复

## 目录

- `lib/`：应用代码（入口、页面、领域模型、数据层）
- `test/`：测试
- `android/`、`windows/`：各平台工程
- `assets/`：品牌与平台图标
- `docs/`：架构文档与数据 schema
- `ui-copy/`：界面文案库
- `tool/`：开发脚本（构建、边界检查等）

## 开发

在仓库根目录执行：

```powershell
flutter pub get
flutter analyze
flutter test
dart tool/verify_boundaries.dart
```

架构和分层约定见 `docs/arch/架构说明.md`。

## 构建

Windows 构建统一使用脚本；首次构建、清缓存或修改 CMake 配置时加 `-Clean`：

```powershell
pwsh -NoProfile -File tool/build_windows.ps1
pwsh -NoProfile -File tool/build_windows.ps1 -Clean
```

产物在 `build/windows/x64/runner/Release/`。不要直接执行 `flutter build windows`，也不要用 Ninja 替代。

Android 构建：

```powershell
flutter build apk --debug
flutter build apk --release
```

产物在 `build/app/outputs/flutter-apk/`。
