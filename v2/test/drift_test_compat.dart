import 'package:bookmarkhub_android/data/db/database.dart';
import 'package:drift/drift.dart';
import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

/// 测试侧原始 SQL 快捷方法：用 drift 的 customSelect/customInsert/customUpdate
/// 复现旧 sqflite Database 的 query/insert/update/delete 语义，方便现有行为断言
/// 在迁移到 drift 后不改口径继续跑。
extension AppDatabaseRawTestCompat on AppDatabase {
  List<Variable<Object>> _variables(List<Object?>? args) => <Variable<Object>>[
        for (final Object? arg in args ?? const <Object?>[])
          Variable<Object>(arg),
      ];

  Future<List<Map<String, Object?>>> query(
    String table, {
    String? where,
    List<Object?>? whereArgs,
    String? orderBy,
    int? limit,
    List<String>? columns,
  }) async {
    final String cols =
        columns == null ? '*' : columns.map((String c) => '"$c"').join(', ');
    final StringBuffer sql = StringBuffer('SELECT $cols FROM "$table"');
    if (where != null) sql.write(' WHERE $where');
    if (orderBy != null) sql.write(' ORDER BY $orderBy');
    if (limit != null) sql.write(' LIMIT $limit');
    return rawQuery(sql.toString(), whereArgs);
  }

  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? args,
  ]) async {
    final List<QueryRow> rows =
        await customSelect(sql, variables: _variables(args)).get();
    return rows
        .map((QueryRow row) => Map<String, Object?>.from(row.data))
        .toList();
  }

  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    ConflictAlgorithm? conflictAlgorithm,
  }) {
    final String mode = switch (conflictAlgorithm) {
      ConflictAlgorithm.replace => 'OR REPLACE ',
      ConflictAlgorithm.ignore => 'OR IGNORE ',
      _ => '',
    };
    final String cols = values.keys.map((String c) => '"$c"').join(', ');
    final String marks = List<String>.filled(values.length, '?').join(', ');
    return customInsert(
      'INSERT ${mode}INTO "$table" ($cols) VALUES ($marks)',
      variables: _variables(values.values.toList()),
    );
  }

  Future<int> rawUpdate(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
  }) {
    final String sets =
        values.keys.map((String c) => '"$c" = ?').join(', ');
    final String sql =
        'UPDATE "$table" SET $sets${where == null ? '' : ' WHERE $where'}';
    return customUpdate(
      sql,
      variables: _variables(<Object?>[...values.values, ...?whereArgs]),
    );
  }

  Future<int> rawDelete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) {
    final String sql =
        'DELETE FROM "$table"${where == null ? '' : ' WHERE $where'}';
    return customUpdate(sql, variables: _variables(whereArgs));
  }

  Future<void> execute(String sql, [List<Object?>? args]) =>
      customStatement(sql, args);
}
