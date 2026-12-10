/// 平台默认数据库工厂（#100）：Android 用 sqflite 插件，桌面用 FFI。
///
/// 背景：本机（以及 CI 构建机）访问 github.com 会超时，sqlite3 的
/// 「下载预编译 SQLite」在 native assets 阶段会直接失败；Android 系统
/// 只有 `libsqlite.so`，也没有 `libsqlite3.so` 可 dlopen。因此 Android
/// 不再依赖 sqlite3 原生资产，改走 `sqflite` 插件（系统 SQLite）。
library;

import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;

/// 按平台选默认工厂：
///
/// - Android：`sqflite` 插件（系统 SQLite，无原生资产下载）；
/// - 其他（Windows 生产、测试宿主）：`sqflite_common_ffi`。
///
/// [isAndroid] 只给单测注入平台判断；生产不传，默认读 [Platform.isAndroid]。
///
/// sqflite 走 MethodChannel，生产启动在 `runApp` 之前就打开库，所以这里
/// 先补一次 `WidgetsFlutterBinding.ensureInitialized()`（幂等）。桌面 FFI
/// 不需要绑定，不受影响。
ffi.DatabaseFactory defaultDatabaseFactory({bool? isAndroid}) {
  final bool android = isAndroid ?? Platform.isAndroid;
  if (android) {
    WidgetsFlutterBinding.ensureInitialized();
    return sqflite.databaseFactorySqflitePlugin;
  }
  return ffi.databaseFactoryFfi;
}
