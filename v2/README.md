# Bookmark Hub V2.0.10（Android）

V1.0.0（桌面 Windows，已交付）之后的第二产品阶段：**自有 Android 应用**（`com.bookmarkhub.android` APK）。
本目录是为了让 Android 端跑起来而重建的骨架（原 `worktrees/v2` 被外部删除，内容按会话记录复原）：

- 功能：B 站自带账号登录（cookie 落盘，flutter_secure_storage）、收藏夹浏览（WBI 签名 + Cookie 请求）、
  同步单元管理（元数据落盘、分页扫描）、视频详情（playurl + 视频/音频直链）、设置页、本地通知。
- 安全：只读 API（无写操作），cookie 只在本机存储；不接第三方登录。

## 目录结构（标准 Flutter 工程布局）

```text
v2/
├─ pubspec.yaml          # Flutter 工程根
├─ flutter.properties    # flutter.sdk 指向本机 Flutter SDK（Gradle 通过它定位 SDK）
├─ lib/                  # main.dart / api / models / storage / ui
└─ android/              # Android 构建工程（AGP 9.3.1 + Gradle 9.5.0 + Kotlin 2.4.20）
```

> 骨架重建时 `pubspec.yaml` 误放在 `v2/app/`、`lib/` 留在 `v2/` 根，导致 `flutter` 找不到 Android 工程；
> #106 已把 pubspec 挪到 `v2/` 根、`android/` 保持原位，并在 `android/` 下补齐 gradle wrapper 与启动图标。

## 构建

```powershell
$env:JAVA_HOME    = 'C:\Users\Lolit\devtools\jdk-21.0.13.1+2'
$env:ANDROID_HOME = 'C:\Users\Lolit\devtools\android-sdk'
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME

cd v2\android
flutter build apk --debug
# 产物：v2/build/app/outputs/flutter-apk/app-debug.apk
```

- **版本下限**：Flutter 3.50.1 的 Gradle 插件对 AGP/Gradle/Kotlin 有硬性下限（AGP ≥ 9.1.1、Gradle ≥ 9.3.1、
  Kotlin ≥ 2.4.10）；骨架原定的 AGP 8.7 / Gradle 8.9 / Kotlin 2.0.21 会直接报错，已升级为与 V1 一致的
  9.3.1 / 9.5.0 / 2.4.20。
- **镜像**：本机访问 dl.google.com 会超时，`settings.gradle.kts` 与 `build.gradle.kts` 已把阿里云镜像放在
  `google()`/`mavenCentral()` 之前（坐标一致，CI 上同样可用）。
- **Flutter SDK 路径**：`flutter.properties` 当前指向 `C:/Users/Lolit/devtools/flutter-gitee/flutter`，
  换机器时改这一行即可。

## 数据层（drift）

- 表结构与 schema 版本在 `lib/data/db/tables.dart`、`lib/data/db/database.dart`（`AppDatabase`，schema v8 不变）。
- 生成代码 `lib/data/db/database.g.dart` 由 drift 生成，修改表定义或迁移后需重新生成：

```powershell
cd v2
dart run build_runner build
```

- 连接沿用 `drift_sqflite`：Android/iOS 走 sqflite 平台实现，Windows/测试走 `sqflite_common_ffi`；
  升级前的文件备份与失败回退仍由 `openLibraryWithBackup` 负责。
- 检索（`json_each`、动态平台显示名 `CASE`）属于 drift 类型化查询无法直接表达的部分，
  走 `AppDatabase.customSelect` 参数绑定；其余读写走 drift 类型化表/Companion。

## 内容模型（sealed + json_serializable）

- `lib/content/document.dart` 中 `ContentBlock` 为 `sealed class`，七种块变体均为 `final class`；
  阅读页渲染与 `ContentDocument.readMinutes` 使用穷举 `switch`，新增块类型时由编译器提醒补分支。
- `ContentSpan`、`ContentAuthor`、`ContentMetrics`、`ContentDocument` 的 JSON 映射由
  `json_serializable` 生成到 `lib/content/document.g.dart`，修改模型字段后需重新执行上面的
  `dart run build_runner build`。
- 多态入口仍由手写 `ContentBlock.fromJson` 负责分派，未知 `type` 回退为 `ParagraphBlock`；
  序列化继续省略默认样式与空可选字段，兼容历史 `item_content.payload_json` 缓存。
