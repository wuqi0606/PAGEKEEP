import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'app/app_shell.dart';
import 'bootstrap/app_paths.dart';
import 'bootstrap/bootstrap.dart';
import 'bootstrap/persistent_credential_port.dart';
import 'core/core.dart';
import 'ui/theme/app_theme.dart';

Future<void> main() async {
  // 装配层（#49）：数据层 + 同步引擎（#39/#47）+ 写路由（#40/#45）一次接成整体。
  // #103：数据库落盘到 %APPDATA%\bookmark_hub\bookmark_hub.sqlite，
  // 凭证走 DPAPI 密文读回（PersistentCredentialPort），重启后条目/集合/
  // 登录态都还在；目录不存在先建。
  final AppPaths paths = AppPaths.resolve();
  await paths.ensureExists();
  final AppGraph graph = await AppGraph.open(
    dbPath: paths.databasePath,
    credentialPort: PersistentCredentialPort(
      SecureCredentialStore(file: File(paths.credentialPath)),
    ),
  );
  runApp(BookmarkHubApp(graph: graph));
}

/// 应用根：主题 + 外壳（P-01 起随外壳路由）。
class BookmarkHubApp extends StatelessWidget {
  /// 创建根组件；[graph] 为启动装配图。
  const BookmarkHubApp({super.key, required this.graph});

  /// 装配图（数据层 / 同步引擎 / 写路由）。
  final AppGraph graph;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '收藏箱',
      theme: buildCmpLightTheme(),
      darkTheme: buildCmpDarkTheme(),
      home: AppShell(graph: graph),
    );
  }
}
