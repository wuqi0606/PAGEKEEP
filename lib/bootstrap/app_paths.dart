/// 应用数据目录解析（#103）：生产启动把数据库与凭证放到哪里。
///
/// - Windows：`%APPDATA%\bookmark_hub\`，库文件 `bookmark_hub.sqlite`、
///   凭证密文 `credentials.dpapi`；目录不存在由 [ensureExists] 先建。
///   卸载程序不会删这个目录（应用没有安装器/卸载脚本），备份=复制该目录。
/// - 非 Windows：暂用 `$HOME/.bookmark_hub`，安卓真正的应用私有目录由
///   #100（安卓工厂卡）接入，不在本卡。
library;

import 'dart:io';

/// 数据目录与两个落盘文件路径。
class AppPaths {
  AppPaths._(this.dataDir);

  /// 应用数据目录（已解析、不一定已创建）。
  final Directory dataDir;

  /// 解析默认数据目录；[overrideDir] 给测试或特殊部署指定目录。
  static AppPaths resolve({String? overrideDir}) {
    return AppPaths._(Directory(overrideDir ?? _defaultDataDir()));
  }

  static String _defaultDataDir() {
    if (Platform.isWindows) {
      final String? appData = Platform.environment['APPDATA'];
      if (appData == null || appData.isEmpty) {
        throw StateError('Windows 上找不到 APPDATA 环境变量，无法确定数据目录');
      }
      return '$appData\\bookmark_hub';
    }
    final String? home = Platform.environment['HOME'];
    final String base = (home == null || home.isEmpty)
        ? Directory.systemTemp.path
        : home;
    return '$base${Platform.pathSeparator}.bookmark_hub';
  }

  /// 建目录（已存在时无操作）。
  Future<void> ensureExists() => dataDir.create(recursive: true);

  /// 生产库文件路径。
  String get databasePath =>
      '${dataDir.path}${Platform.pathSeparator}bookmark_hub.sqlite';

  /// 凭证密文文件路径（DPAPI 加密后的整块 JSON）。
  String get credentialPath =>
      '${dataDir.path}${Platform.pathSeparator}credentials.dpapi';
}
