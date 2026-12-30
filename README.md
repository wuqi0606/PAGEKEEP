# BookmarkHub V2 仓库

本仓库当前只维护 V2 Flutter 工程：

- 源码与说明：[v2/README.md](v2/README.md)
- 目录：`v2/`（Android / Windows 目标）
- CI：[`.github/workflows/flutter-ci-v2.yml`](.github/workflows/flutter-ci-v2.yml)，仅监听 `v2/**` 与工作流自身变更

V1 历史源码与构建产物已归档到工作区的 `archive/v1/`，不在本仓库内继续维护。

## 常用命令

```powershell
cd v2
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```
