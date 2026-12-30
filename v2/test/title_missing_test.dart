// #232 验收断言 TM-01…TM-06：占位标题与「标题待补」标记落到界面。
//
// 期望值一律独立算出来：文案从 link_add.dart 的常量引用（与 copy/ui-strings.json
// 逐字相同），命中/标题写死具体值，**不用被测对象自己的返回值拼期望**。
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:bookmarkhub_android/api.dart';
import 'package:bookmarkhub_android/db.dart';
import 'package:bookmarkhub_android/item_detail.dart';
import 'package:bookmarkhub_android/link_add.dart';
import 'package:bookmarkhub_android/models.dart';
import 'package:bookmarkhub_android/ui.dart';

Future<Database> _openDb() async {
  sqfliteFfiInit();
  final Directory dir = await Directory.systemTemp.createTemp('bh_232');
  return openLibraryWithBackup(
    p.join(dir.path, 'library.db'),
    factory: databaseFactoryFfi,
  );
}

/// 造一行「标题待补」的条目（`extra.titleMissing = true`，标题是占位或猜的）。
Map<String, Object?> _row({
  required String id,
  required String title,
  bool titleMissing = true,
}) {
  return <String, Object?>{
    'id': id,
    'contentKey': 'k-$id',
    'sourceType': 'bookmark',
    'platform': 'bilibili',
    'nativeId': id,
    'title': title,
    'summary': null,
    'url': 'https://example.com/$id',
    'jumpUrl': 'https://example.com/$id',
    'coverUrl': null,
    'authorName': null,
    'authorUrl': null,
    'collectedAt': null,
    'timeConfidence': 'unknown',
    'sourceFolderId': null,
    'sourceFolderName': null,
    'tags': '[]',
    'note': null,
    'status': 'available',
    'favoriteState': 'unknown',
    'likeState': 'unknown',
    'importedAt': '2026-12-14T00:00:00+08:00',
    'lastSeenAt': '2026-12-14T00:00:00+08:00',
    'importBatchId': 'b',
    'extra': titleMissing
        ? jsonEncode(<String, Object?>{'titleMissing': true})
        : null,
  };
}

class _StubClient extends ApiClient {
  @override
  Future<List<FavEntry>> favoriteEntries() async => <FavEntry>[];
}

/// 用固定条目列表起一个收藏箱页面。
Future<void> _pumpHome(
  WidgetTester tester,
  List<FavEntry> entries, {
  Future<int> Function(String, String)? rename,
  Size size = const Size(900, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(useMaterial3: true),
      home: CollectHomePage(
        client: _StubClient(),
        loadEntries: () async => entries,
        renameItemTitle: rename,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _switchToTable(WidgetTester tester) async {
  await tester.tap(find.text('表格'));
  await tester.pumpAndSettle();
}

/// 直接起一个详情页（不经过收藏箱——收藏箱里点卡片只是选中，不进详情页；
/// 详情页的真实入口是「添加链接」对话框的「去看看」）。
Future<void> _pumpDetail(
  WidgetTester tester,
  EntryDetail entry, {
  Future<bool> Function(String newTitle)? onRenameTitle,
}) async {
  tester.view.physicalSize = const Size(900, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(useMaterial3: true),
      home: EntryDetailPage(
        entry: entry,
        onRenameTitle: onRenameTitle,
      ),
    ),
  );
  // 详情页里有 TabBar，pumpAndSettle 会等不到「完全静止」；用固定几次 pump。
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  group('TM-01/TM-03 列表两套版式的标记', () {
    testWidgets('占位条目在卡片视图与表格视图都显示「标题待补」', (WidgetTester tester) async {
      await _pumpHome(tester, <FavEntry>[
        const FavEntry(
          id: 'p1',
          title: itemPlaceholderTitle,
          platform: 'B站',
          titleMissing: true,
        ),
      ]);
      // 卡片视图
      // #268：列表标记按规格 §2.2 形如「· 标题待补」，`·` 是结构字符拼在字符串里。
      expect(find.text('· $linkAddPendingTitle'), findsOneWidget);
      // 表格视图
      await _switchToTable(tester);
      expect(find.text('· $linkAddPendingTitle'), findsOneWidget);
    });

    testWidgets('有真标题的条目，列表两套版式都没有标记', (WidgetTester tester) async {
      await _pumpHome(tester, <FavEntry>[
        const FavEntry(id: 'r1', title: '真标题条目', platform: 'B站'),
      ]);
      expect(find.text('真标题条目'), findsOneWidget);
      expect(find.text('· $linkAddPendingTitle'), findsNothing);
      await _switchToTable(tester);
      expect(find.text('真标题条目'), findsOneWidget);
      expect(find.text('· $linkAddPendingTitle'), findsNothing);
    });
  });

  group('TM-02 详情页标记', () {
    testWidgets('详情页标题下方也显示标记，与列表同时存在', (WidgetTester tester) async {
      const FavEntry entry = FavEntry(
        id: 'p1',
        rowId: 'row-1',
        title: itemPlaceholderTitle,
        platform: 'B站',
        titleMissing: true,
      );
      // 列表一侧：卡片视图带标记。
      await _pumpHome(tester, <FavEntry>[entry]);
      expect(find.text('· $linkAddPendingTitle'), findsOneWidget);

      // 详情页一侧：同一条数据的标记也在（两根线都通）。
      await _pumpDetail(
        tester,
        EntryDetail(
          title: entry.title,
          platform: entry.platform,
          titleMissing: entry.titleMissing,
          rowId: entry.rowId,
        ),
        onRenameTitle: (String newTitle) async => true,
      );
      // 详情页里占位标题出现两处：AppBar 标题 + 正文标题。
      expect(find.text(itemPlaceholderTitle), findsNWidgets(2));
      expect(find.text(linkAddPendingTitle), findsOneWidget);
    });
  });

  group('TM-04 两种情形一眼能分辨', () {
    testWidgets('占位与猜的标题，标记文字相同、标题文字不同', (WidgetTester tester) async {
      await _pumpHome(tester, <FavEntry>[
        const FavEntry(
          id: 'p1',
          title: itemPlaceholderTitle,
          platform: 'B站',
          titleMissing: true,
        ),
        const FavEntry(
          id: 'g1',
          title: '从分享文本猜的标题',
          platform: 'B站',
          titleMissing: true,
        ),
      ]);
      // 两条都带标记。
      expect(find.text('· $linkAddPendingTitle'), findsNWidgets(2));
      // 标题段一个显示占位、一个显示猜到的文字（写死具体值）。
      expect(find.text(itemPlaceholderTitle), findsOneWidget);
      expect(find.text('从分享文本猜的标题'), findsOneWidget);
      // 两者完整文案不同：占位段与猜的那段不是同一串。
      expect(itemPlaceholderTitle == '从分享文本猜的标题', isFalse);
    });
  });

  group('TM-05 标题被省略也不吃掉标记', () {
    testWidgets('超长标题被省略时，标记仍然显示', (WidgetTester tester) async {
      final String longTitle = '很长的标题' * 30;
      await _pumpHome(tester, <FavEntry>[
        FavEntry(
          id: 'l1',
          title: longTitle,
          platform: 'B站',
          titleMissing: true,
        ),
      ]);
      // 标记段不参与省略：标题被 maxLines:1 截断，标记照样在。
      expect(find.text('· $linkAddPendingTitle'), findsOneWidget);
      await _switchToTable(tester);
      expect(find.text('· $linkAddPendingTitle'), findsOneWidget);
    });
  });

  group('TM-06 详情页改标题后标记消失', () {
    // ── 数据层（真库）：库里真的改了、标记真的清了 ──────────────────
    //
    // 这几条**不放进组件测试**：组件测试跑在假时钟里，真实数据库 I/O 不会完成，
    // `pumpAndSettle` 会一直挂着（实测 10 分钟超时）。与 #221 那次同一个教训。
    test('真库：updateItemTitle 改标题并清掉 extra.titleMissing，从库里读回来验证', () async {
      final Database db = await _openDb();
      await db.insert('items', _row(id: 'row-1', title: itemPlaceholderTitle));

      // 前置：造出来的这条确实是「标题待补」。
      final List<Map<String, Object?>> before = await db.query('items');
      expect(favEntryFromRow(before.single).titleMissing, isTrue);

      final int affected =
          await SqliteItemRepository(db).updateItemTitle('row-1', '用户改过的标题');
      // 命中 1 行才算成功。
      expect(affected, 1);

      // **从库里重新读回来**验证，不看内存对象。
      final List<Map<String, Object?>> after = await db.query(
        'items',
        where: 'id = ?',
        whereArgs: <Object?>['row-1'],
      );
      expect(after.single['title'], '用户改过的标题');
      final FavEntry fromDb = favEntryFromRow(after.single);
      expect(fromDb.titleMissing, isFalse);
      expect(decodeExtraMap(after.single['extra'])['titleMissing'], isNull);
      await db.close();
    });

    test('真库：命中 0 行时返回 0（不存在的行改不动，原行不动）', () async {
      final Database db = await _openDb();
      await db.insert('items', _row(id: 'row-1', title: itemPlaceholderTitle));
      final int affected =
          await SqliteItemRepository(db).updateItemTitle('不存在的主键', '新标题');
      expect(affected, 0);
      // 原行没被动过。
      final List<Map<String, Object?>> rows = await db.query('items');
      expect(rows.single['title'], itemPlaceholderTitle);
      expect(favEntryFromRow(rows.single).titleMissing, isTrue);
      await db.close();
    });

    test('真库：extra 里的其余字段原样保留，只去掉 titleMissing', () async {
      final Database db = await _openDb();
      final Map<String, Object?> row =
          _row(id: 'row-2', title: itemPlaceholderTitle);
      // 手动添加的条目 extra 里还带 manual: true。
      row['extra'] = jsonEncode(<String, Object?>{
        'titleMissing': true,
        'manual': true,
      });
      await db.insert('items', row);

      await SqliteItemRepository(db).updateItemTitle('row-2', '改过的标题');
      final List<Map<String, Object?>> after = await db.query('items');
      final Map<String, Object?> extra = decodeExtraMap(after.single['extra']);
      expect(extra['titleMissing'], isNull);
      expect(extra['manual'], isTrue);
      await db.close();
    });

    // ── 界面层（假回调）：改成功后标记消失、标题换成新标题 ────────────
    testWidgets('改标题成功后：详情页标记消失、标题变成新标题', (WidgetTester tester) async {
      await _pumpDetail(
        tester,
        const EntryDetail(
          title: itemPlaceholderTitle,
          platform: 'B站',
          titleMissing: true,
          rowId: 'row-1',
        ),
        onRenameTitle: (String newTitle) async => true,
      );

      // 进来时：占位标题 + 标记。
      expect(find.text(linkAddPendingTitle), findsOneWidget);

      await tester
          .tap(find.byKey(const ValueKey<String>('detail-rename-title')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '用户改过的标题');
      await tester.tap(find.text(renameTitleSave));
      await tester.pumpAndSettle();

      // 断言界面上看得见的东西：标记没了、新标题在（写死具体值）。
      expect(find.text(linkAddPendingTitle), findsNothing);
      expect(find.text('用户改过的标题'), findsOneWidget);
    });

    testWidgets('写库没命中（返回 false）时，界面不改标题、标记保留', (WidgetTester tester) async {
      await _pumpDetail(
        tester,
        const EntryDetail(
          title: itemPlaceholderTitle,
          platform: 'B站',
          titleMissing: true,
          rowId: 'row-missing',
        ),
        onRenameTitle: (String newTitle) async => false,
      );
      await tester
          .tap(find.byKey(const ValueKey<String>('detail-rename-title')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '用户改过的标题');
      await tester.tap(find.text(renameTitleSave));
      await tester.pumpAndSettle();

      // 失败：标记保留、标题仍是占位（AppBar 标题 + 正文标题共 2 处），
      // 并给了失败提示、界面没变成新标题。
      expect(find.text(linkAddPendingTitle), findsOneWidget);
      expect(find.text(itemPlaceholderTitle), findsNWidgets(2));
      expect(find.text(renameTitleFailed), findsOneWidget);
      expect(find.text('用户改过的标题'), findsNothing);
    });

    testWidgets('没有库行（rowId 为空）时不出现改标题入口', (WidgetTester tester) async {
      await _pumpDetail(
        tester,
        const EntryDetail(
          title: itemPlaceholderTitle,
          platform: 'B站',
          titleMissing: true,
          // rowId 留空 = 从 API 直读、没有库行。
        ),
        onRenameTitle: (String newTitle) async => true,
      );
      // 入口不存在——**不拼假 id 去写库**。
      expect(find.byKey(const ValueKey<String>('detail-rename-title')),
          findsNothing);
      expect(find.text(renameTitleAction), findsNothing);
      // 但标记照常显示。
      expect(find.text(linkAddPendingTitle), findsOneWidget);
    });
  });

  group('detail 模块的文案常量与登记值', () {
    test('改标题入口的文案是已定义的常量（不是内联字面量）', () {
      expect(renameTitleAction, '改标题');
      expect(renameTitleSave, '保存');
      expect(renameTitleCancel, '取消');
      // 占位与标记按名引用 link_add.dart 的常量。
      expect(itemPlaceholderTitle, '（无标题）');
      expect(linkAddPendingTitle, '标题待补');
    });
  });
}
