import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('Windows FFI 能真实开库、写入、重开读取', () async {
    sqfliteFfiInit();
    final Directory dir = await Directory.systemTemp.createTemp('bh_db_probe');
    final String path = '${dir.path}${Platform.pathSeparator}probe.db';

    Database db = await databaseFactoryFfi.openDatabase(path);
    await db.execute(
      'CREATE TABLE t (id TEXT PRIMARY KEY, value TEXT NOT NULL)',
    );
    await db.insert('t', <String, Object?>{'id': 'a', 'value': 'b'});
    await db.close();

    db = await databaseFactoryFfi.openDatabase(path);
    final List<Map<String, Object?>> rows = await db.query('t');
    expect(rows, hasLength(1));
    expect(rows.single['value'], 'b');
    await db.close();
    await dir.delete(recursive: true);
  });
}
