# Bookmark Hub V2.0.10（Android）

V1.0.0（桌面 Windows，已交付）之后的第二产品阶段：**自有 Android 应用**（`com.bookmarkhub.android` APK）。
本目录是为了让 Android 端跑起来而重建的骨架（原 `worktrees/v2` 被外部删除，内容按会话记录复原）：

- `app/`：Flutter 应用（lib 代码 + pubspec）；`android/`：构建配置（AGP 8.7 + Gradle 8.9 + Kotlin 2.0.21）。
- 功能：B 站自带账号登录（cookie 落盘，flutter_secure_storage）、收藏夹浏览（WBI 签名 + Cookie 请求）、
  同步单元管理（元数据落盘、分页扫描）、视频详情（playurl + 视频/音频直链）、设置页、本地通知。
- 安全：只读 API（无写操作），cookie 只在本机存储；不接第三方登录。
- 构建：见 `android/README`（需 Flutter SDK + Android SDK 环境）。

> 正式重建时以本骨架为起点；`flutter create` 生成的缺失件（gradle wrapper jar 等）在首次构建时补齐。
