// 标题缺失数据仍保留占位与 extra.titleMissing，界面不再催办用户手动补标题；
// 改标题只作为主动重命名入口，真库写成功后仍清掉 extra.titleMissing。
//
// 期望值一律独立算出来：文案从 link_add.dart 的常量引用（与 copy/ui-strings.json
// 逐字相同），命中/标题写死具体值，**不用被测对象自己的返回值拼期望**。
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'drift_test_compat.dart';

import 'package:bookmarkhub_android/data/db/database.dart';
import 'package:bookmarkhub_android/data/db/item_repository.dart';
import 'package:bookmarkhub_android/features/inbox/entry_detail_models.dart';
import 'package:bookmarkhub_android/features/inbox/entry_detail_page.dart';
import 'package:bookmarkhub_android/features/inbox/link_add_strings.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/features/inbox/collect_home_page.dart';

Future<AppDatabase> _openDb() async {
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

/// 用固定条目列表起一个收藏箱页面。
Future<void> _pumpHome(
  WidgetTester tester,
  List<FavEntry> entries, {
  Size size = const Size(900, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    FluentApp(
      theme: buildFluentLightTheme(),
      home: CollectHomePage(loadEntries: () async => entries),
    ),
  );
  await tester.pumpAndSettle();
}

/// 新收藏流为单一简洁列表，不再有卡片/表格切换；保留空实现兼容旧用例的
/// 「再检查一次列表」步骤。
Future<void> _switchToTable(WidgetTester tester) async {
  await tester.pumpAndSettle();
}

/// 直接起一个详情页（不经过收藏箱——收藏箱里点卡片只是选中，不进详情页；
/// 详情页的真实入口是「添加链接」对话框的「去看看」）。
Future<void> _pumpDetail(WidgetTester tester, EntryDetail entry) async {
  tester.view.physicalSize = const Size(900, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    FluentApp(
      theme: buildFluentLightTheme(),
      home: EntryDetailPage(entry: entry),
    ),
  );
  // 详情页里有 TabBar，pumpAndSettle 会等不到「完全静止」；用固定几次 pump。
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  group('列表两套版式不显示标题催办标记', () {
    testWidgets('占位条目在卡片视图与表格视图都不显示「标题待补」', (WidgetTester tester) async {
      await _pumpHome(tester, <FavEntry>[
        const FavEntry(
          id: 'p1',
          title: itemPlaceholderTitle,
          platform: 'B站',
          titleMissing: true,
        ),
      ]);
      // 卡片视图：标题仍显示占位，但不出现催办标记。
      expect(find.text(itemPlaceholderTitle), findsOneWidget);
      expect(find.textContaining(linkAddPendingTitle), findsNothing);
      // 表格视图
      await _switchToTable(tester);
      expect(find.text(itemPlaceholderTitle), findsOneWidget);
      expect(find.textContaining(linkAddPendingTitle), findsNothing);
    });

    testWidgets('有真标题的条目，列表两套版式都没有标记', (WidgetTester tester) async {
      await _pumpHome(tester, <FavEntry>[
        const FavEntry(id: 'r1', title: '真标题条目', platform: 'B站'),
      ]);
      expect(find.text('真标题条目'), findsOneWidget);
      expect(find.textContaining(linkAddPendingTitle), findsNothing);
      await _switchToTable(tester);
      expect(find.text('真标题条目'), findsOneWidget);
      expect(find.textContaining(linkAddPendingTitle), findsNothing);
    });
  });

  group('详情页不显示标题催办标记', () {
    testWidgets('详情页只显示占位标题，与列表一致不显示催办标记', (WidgetTester tester) async {
      const FavEntry entry = FavEntry(
        id: 'p1',
        rowId: 'row-1',
        title: itemPlaceholderTitle,
        platform: 'B站',
        titleMissing: true,
      );
      // 列表一侧：卡片视图不显示催办标记。
      await _pumpHome(tester, <FavEntry>[entry]);
      expect(find.textContaining(linkAddPendingTitle), findsNothing);

      // 详情页一侧：不显示催办标记。
      await _pumpDetail(
        tester,
        EntryDetail(
          title: entry.title,
          platform: entry.platform,
          titleMissing: entry.titleMissing,
          rowId: entry.rowId,
        ),
      );
      // 详情页里占位标题出现两处：AppBar 标题 + 正文标题。
      expect(find.text(itemPlaceholderTitle), findsNWidgets(2));
      expect(find.textContaining(linkAddPendingTitle), findsNothing);
    });
  });

  group('两种缺失情形都不催办', () {
    testWidgets('占位与猜的标题都只展示自身文字，不显示催办标记', (WidgetTester tester) async {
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
      // 两条都不显示催办标记。
      expect(find.textContaining(linkAddPendingTitle), findsNothing);
      // 标题段一个显示占位、一个显示猜到的文字（写死具体值）。
      expect(find.text(itemPlaceholderTitle), findsOneWidget);
      expect(find.text('从分享文本猜的标题'), findsOneWidget);
      // 两者完整文案不同：占位段与猜的那段不是同一串。
      expect(itemPlaceholderTitle == '从分享文本猜的标题', isFalse);
    });
  });

  group('超长占位标题也不显示催办标记', () {
    testWidgets('超长标题被省略时，不出现催办标记', (WidgetTester tester) async {
      final String longTitle = '很长的标题' * 30;
      await _pumpHome(tester, <FavEntry>[
        FavEntry(
          id: 'l1',
          title: longTitle,
          platform: 'B站',
          titleMissing: true,
        ),
      ]);
      expect(find.textContaining(linkAddPendingTitle), findsNothing);
      await _switchToTable(tester);
      expect(find.textContaining(linkAddPendingTitle), findsNothing);
    });
  });

  group('TM-06 详情页主动改标题与数据清理', () {
    // ── 数据层（真库）：库里真的改了、标记真的清了 ──────────────────
    //
    // 这几条**不放进组件测试**：组件测试跑在假时钟里，真实数据库 I/O 不会完成，
    // `pumpAndSettle` 会一直挂着（实测 10 分钟超时）。与 #221 那次同一个教训。
    test('真库：updateItemTitle 改标题并清掉 extra.titleMissing，从库里读回来验证', () async {
      final AppDatabase db = await _openDb();
      await db.insert('items', _row(id: 'row-1', title: itemPlaceholderTitle));

      // 前置：造出来的这条确实是「标题待补」。
      final List<Map<String, Object?>> before = await db.query('items');
      expect(favEntryFromRow(before.single).titleMissing, isTrue);

      final int affected = await SqliteItemRepository(
        db,
      ).updateItemTitle('row-1', '用户改过的标题');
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
      final AppDatabase db = await _openDb();
      await db.insert('items', _row(id: 'row-1', title: itemPlaceholderTitle));
      final int affected = await SqliteItemRepository(
        db,
      ).updateItemTitle('不存在的主键', '新标题');
      expect(affected, 0);
      // 原行没被动过。
      final List<Map<String, Object?>> rows = await db.query('items');
      expect(rows.single['title'], itemPlaceholderTitle);
      expect(favEntryFromRow(rows.single).titleMissing, isTrue);
      await db.close();
    });

    test('真库：extra 里的其余字段原样保留，只去掉 titleMissing', () async {
      final AppDatabase db = await _openDb();
      final Map<String, Object?> row = _row(
        id: 'row-2',
        title: itemPlaceholderTitle,
      );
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

    // ── 界面层：所有平台不再提供改标题入口 ────────────────────────────
    testWidgets('详情页不出现改标题入口', (WidgetTester tester) async {
      await _pumpDetail(
        tester,
        const EntryDetail(
          title: itemPlaceholderTitle,
          platform: 'B站',
          titleMissing: true,
          rowId: 'row-1',
        ),
      );
      expect(
        find.byKey(const ValueKey<String>('detail-rename-title')),
        findsNothing,
      );
      expect(find.text('改标题'), findsNothing);
      expect(find.textContaining(linkAddPendingTitle), findsNothing);
    });
  });

  group('detail 模块的文案常量与登记值', () {
    test('占位与标题待补常量保留用于文案库对齐', () {
      expect(itemPlaceholderTitle, '（无标题）');
      expect(linkAddPendingTitle, '标题待补');
    });
  });
}
