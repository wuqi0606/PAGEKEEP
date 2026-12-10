import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:bookmark_hub/core/db/database_factory.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;

void main() {
  test('桌面平台默认返回 ffi 工厂', () {
    expect(
      defaultDatabaseFactory(isAndroid: false),
      same(ffi.databaseFactoryFfi),
    );
  });

  test('Android 平台默认返回 sqflite 插件工厂', () {
    final dynamic factory = defaultDatabaseFactory(isAndroid: true);
    expect(factory, same(sqflite.databaseFactorySqflitePlugin));
    expect(identical(factory, ffi.databaseFactoryFfi), isFalse);
  });

  test('不传平台时按当前宿主判断（桌面宿主 → ffi）', () {
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      expect(defaultDatabaseFactory(), same(ffi.databaseFactoryFfi));
    }
  });
}
