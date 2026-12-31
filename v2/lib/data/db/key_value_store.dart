import 'package:drift/drift.dart';

import 'package:bookmarkhub_android/data/db/database.dart';

/// 键值存储：设置项与开关落库用。
abstract class KeyValueStore {
  Future<String?> read(String key);

  Future<void> write(String key, String value);
}

class SqliteKeyValueStore implements KeyValueStore {
  SqliteKeyValueStore(this.db);

  final AppDatabase db;

  @override
  Future<String?> read(String key) async {
    final SettingRow? row =
        await (db.select(db.settings)
              ..where((Settings t) => t.key.equals(key))
              ..limit(1))
            .getSingleOrNull();
    return row?.value;
  }

  @override
  Future<void> write(String key, String value) async {
    await db
        .into(db.settings)
        .insert(
          SettingsCompanion(
            key: Value<String>(key),
            value: Value<String>(value),
          ),
          mode: InsertMode.replace,
        );
  }
}
