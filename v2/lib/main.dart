import 'dart:async';

import 'package:flutter/material.dart';

import 'api.dart';
import 'models.dart';
import 'storage.dart';
import 'ui.dart';

/// V2 入口：读账号 → 建客户端 → 进入界面（无账号先登录页）。
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final AccountStorage storage = AccountStorage();
  final SavedAccount? saved = await storage.load();
  final ApiClient client = ApiClient();
  if (saved != null) {
    client.setCookie(saved.cookie);
    final bool ok = await client.ping();
    if (!ok) await storage.clear();
  }
  runApp(AppRoot(storage: storage, client: client));
}

/// 主题与路由根。
class AppRoot extends StatelessWidget {
  const AppRoot({super.key, required this.storage, required this.client});

  final AccountStorage storage;
  final ApiClient client;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '收藏箱',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.orange,
        useMaterial3: true,
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.orange,
        useMaterial3: true,
        brightness: Brightness.dark,
      ),
      home: HomePage(storage: storage, client: client),
    );
  }
}
