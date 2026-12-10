/// 同步游标读写。
library;

import 'package:bookmark_hub/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late CoreDatabase core;
  late SqliteSyncCursorRepository cursors;

  setUp(() async {
    core = await CoreDatabase.openInMemory();
    cursors = SqliteSyncCursorRepository(core);
  });

  tearDown(() async {
    await core.close();
  });

  test('未写入时读到 null', () async {
    expect(await cursors.read('acc-1', 'favorite', 'pn'), isNull);
  });

  test('写入后可读回，重复写入是覆盖而不是插入第二行', () async {
    await cursors.write('acc-1', 'favorite', 'pn', '2');
    expect(await cursors.read('acc-1', 'favorite', 'pn'), '2');

    await cursors.write('acc-1', 'favorite', 'pn', '3');
    expect(await cursors.read('acc-1', 'favorite', 'pn'), '3');

    final List<Map<String, Object?>> rows = await core.db.query('sync_cursors');
    expect(rows.length, 1);
  });

  test('不同账号 / 范围 / 游标键互不影响', () async {
    await cursors.write('acc-1', 'favorite', 'pn', '2');
    await cursors.write('acc-1', 'like', 'pn', '5');
    await cursors.write('acc-2', 'favorite', 'pn', '9');
    await cursors.write('acc-1', 'favorite', 'lastval', 'abc');

    expect(await cursors.read('acc-1', 'favorite', 'pn'), '2');
    expect(await cursors.read('acc-1', 'like', 'pn'), '5');
    expect(await cursors.read('acc-2', 'favorite', 'pn'), '9');
    expect(await cursors.read('acc-1', 'favorite', 'lastval'), 'abc');
  });

  test('clear 只清指定账号 + 范围', () async {
    await cursors.write('acc-1', 'favorite', 'pn', '2');
    await cursors.write('acc-1', 'like', 'pn', '5');
    await cursors.clear('acc-1', 'favorite');

    expect(await cursors.read('acc-1', 'favorite', 'pn'), isNull);
    expect(await cursors.read('acc-1', 'like', 'pn'), '5');
  });

  test('null 值也能写入（表示从头开始）', () async {
    await cursors.write('acc-1', 'favorite', 'pn', null);
    expect(await cursors.read('acc-1', 'favorite', 'pn'), isNull);
    final List<Map<String, Object?>> rows = await core.db.query('sync_cursors');
    expect(rows.length, 1);
  });
}
