import 'dart:io' as io;

import 'package:bookmark_hub/bootstrap/bootstrap.dart';
import 'package:bookmark_hub/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test_fixtures.dart';

/// #103 重启读回：同一个 db 文件开两遍，第二遍能读到第一遍写入的
/// 条目 / 集合 / 集合内条目 / 标签 / 同步游标（真开两遍文件库，不是内存断言）。
void main() {
  test('同一 db 文件开两遍：条目、集合、标签、同步游标都还在', () async {
    final io.Directory dir = await io.Directory.systemTemp.createTemp(
      'bookmark_restart_',
    );
    final String path = '${dir.path}${io.Platform.pathSeparator}restart.sqlite';
    try {
      final AppGraph first = await AppGraph.open(dbPath: path);
      final Item item = buildItem(
        id: 'bilibili:BV1restart:favorite',
        contentKey: 'bilibili:BV1restart',
        tags: <String>['重启保留'],
      );
      await first.items.upsert(item);
      // 标签是独立关联表（upsert 只写条目行），按仓储口径单独打标签。
      await first.tags.attach(item.id, '重启保留');
      final Collection collection = await first.collections.create(
        name: '重启保留集合',
      );
      await first.collections.addItem(collection.id, item.id);
      await first.cursors.write('acc-restart', 'fav', 'page-cursor', 'p-3');
      await first.database.close();

      // 第二次打开：模拟应用重启（新进程、同一路径）。
      final AppGraph second = await AppGraph.open(dbPath: path);
      final Item? reread = await second.items.getById(item.id);
      expect(reread, isNotNull);
      expect(reread!.title, item.title);
      expect(reread.tags.contains('重启保留'), isTrue);
      final Collection? rereadCollection = await second.collections.getById(
        collection.id,
      );
      expect(rereadCollection, isNotNull);
      expect(rereadCollection!.name, '重启保留集合');
      expect(await second.collections.countItems(collection.id), 1);
      expect(
        await second.cursors.read('acc-restart', 'fav', 'page-cursor'),
        'p-3',
      );
      await second.database.close();

      // 门禁证据行：只在真读回通过后打印。
      io.stdout.writeln('RESTART_KEEP=PASS');
    } finally {
      // 临时目录清理尽力而为：Windows 上 sqlite 句柄释放可能稍慢，删不掉不影响结论。
      try {
        if (await dir.exists()) {
          await dir.delete(recursive: true);
        }
      } on io.FileSystemException {
        // 忽略：临时目录由系统清理。
      }
    }
  });

  test('数据库父目录不存在时自动创建（首次启动口径）', () async {
    final io.Directory root = await io.Directory.systemTemp.createTemp(
      'bookmark_restart_mkdir_',
    );
    final String nested =
        '${root.path}${io.Platform.pathSeparator}missing'
        '${io.Platform.pathSeparator}deeper'
        '${io.Platform.pathSeparator}bookmark.sqlite';
    final AppGraph graph = await AppGraph.open(dbPath: nested);
    try {
      expect(io.File(nested).existsSync(), isTrue);
      await graph.items.upsert(buildItem());
    } finally {
      await graph.database.close();
      try {
        if (await root.exists()) {
          await root.delete(recursive: true);
        }
      } on io.FileSystemException {
        // 忽略：临时目录由系统清理。
      }
    }
  });
}
