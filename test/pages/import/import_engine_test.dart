/// 导入引擎：分桶四分支、无效条目、文件内重复、文件夹勾选、分批入库、
/// 批次号与失败汇总（纯 Dart 测试，内存库）。
library;

import 'package:bookmark_hub/bootstrap/bootstrap.dart';
import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/importers/bookmarks_importer.dart';
import 'package:bookmark_hub/pages/import/import.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' show sqfliteFfiInit;

import 'import_fixtures.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  group('planImport 分桶', () {
    test('空库全新增：allNew，按文件夹分组', () async {
      final AppGraph graph = await openEmptyGraph();
      final BookmarkParseResult parsed = parseSeeds(const <SeedBookmark>[
        SeedBookmark('https://example.com/a', 'A', folder: '技术'),
        SeedBookmark('https://example.com/b', 'B', folder: '技术'),
        SeedBookmark('https://example.com/c', 'C', folder: '灵感'),
      ]);
      final ImportPlan plan = await planImport(
        entries: parsed.entries,
        issues: parsed.issues,
        items: graph.items,
      );
      expect(plan.mode, ImportPreviewMode.allNew);
      expect(plan.addCount, 3);
      expect(plan.duplicateCount, 0);
      expect(plan.invalidCount, 0);
      expect(plan.folders.map((ImportFolderGroup g) => g.label), <String>[
        '技术',
        '灵感',
      ]);
      expect(plan.folders.first.importable, 2);
    });

    test('部分重复：partiallyDuplicate，重复不写', () async {
      final AppGraph graph = await openEmptyGraph();
      await seedExisting(graph, const <SeedBookmark>[
        SeedBookmark('https://example.com/a', 'A', folder: '技术'),
      ]);
      final BookmarkParseResult parsed = parseSeeds(const <SeedBookmark>[
        SeedBookmark('https://example.com/a', 'A', folder: '技术'),
        SeedBookmark('https://example.com/b', 'B', folder: '技术'),
      ]);
      final ImportPlan plan = await planImport(
        entries: parsed.entries,
        issues: parsed.issues,
        items: graph.items,
      );
      expect(plan.mode, ImportPreviewMode.partiallyDuplicate);
      expect(plan.addCount, 1);
      expect(plan.duplicateCount, 1);
      expect(plan.folders.single.importable, 1);
    });

    test('全部重复：allDuplicate', () async {
      final AppGraph graph = await openEmptyGraph();
      await seedExisting(graph, const <SeedBookmark>[
        SeedBookmark('https://example.com/a', 'A'),
        SeedBookmark('https://example.com/b', 'B'),
      ]);
      final BookmarkParseResult parsed = parseSeeds(const <SeedBookmark>[
        SeedBookmark('https://example.com/a', 'A'),
        SeedBookmark('https://example.com/b', 'B'),
      ]);
      final ImportPlan plan = await planImport(
        entries: parsed.entries,
        issues: parsed.issues,
        items: graph.items,
      );
      expect(plan.mode, ImportPreviewMode.allDuplicate);
      expect(plan.addCount, 0);
      expect(plan.duplicateCount, 2);
    });

    test('内容有变化：contentUpdate（v0.1 不覆盖）', () async {
      final AppGraph graph = await openEmptyGraph();
      await seedExisting(graph, const <SeedBookmark>[
        SeedBookmark('https://example.com/a', 'A'),
      ]);
      final Item existing = (await graph.items.getByContentKey(
        parseSeeds(const <SeedBookmark>[
          SeedBookmark('https://example.com/a', 'A'),
        ]).entries.single.contentKey,
        SourceType.bookmark,
      ))!;
      await graph.items.upsert(existing.copyWith(title: '本地改过的标题'));
      final BookmarkParseResult parsed = parseSeeds(const <SeedBookmark>[
        SeedBookmark('https://example.com/a', 'A'),
      ]);
      final ImportPlan plan = await planImport(
        entries: parsed.entries,
        issues: parsed.issues,
        items: graph.items,
      );
      expect(plan.mode, ImportPreviewMode.contentUpdate);
      expect(plan.addCount, 0);
      expect(plan.changed.length, 1);
    });

    test('无效 URL 计入 issues、不进预览', () async {
      final AppGraph graph = await openEmptyGraph();
      final BookmarkParseResult parsed = BookmarkImporter.parse(
        '<!DOCTYPE NETSCAPE-Bookmark-file-1>\n<DL><p>'
        '<DT><A HREF="javascript:alert(1)" ADD_DATE="1700000000">坏链接</A>'
        '<DT><A HREF="https://example.com/a" ADD_DATE="1700000000">A</A>'
        '</DL><p>',
      );
      final ImportPlan plan = await planImport(
        entries: parsed.entries,
        issues: parsed.issues,
        items: graph.items,
        inFileDuplicates: parsed.duplicateCount,
      );
      expect(plan.invalidCount, 1);
      expect(plan.addCount, 1);
    });

    test('文件内重复：计入重复总数', () async {
      final AppGraph graph = await openEmptyGraph();
      final BookmarkParseResult parsed = parseSeeds(const <SeedBookmark>[
        SeedBookmark('https://example.com/a', 'A'),
        SeedBookmark('https://example.com/a', 'A 副本'),
      ]);
      expect(parsed.entries.length, 1);
      expect(parsed.duplicateCount, 1);
      final ImportPlan plan = await planImport(
        entries: parsed.entries,
        issues: parsed.issues,
        items: graph.items,
        inFileDuplicates: parsed.duplicateCount,
      );
      expect(plan.addCount, 1);
      expect(plan.duplicateCount, 1);
      expect(plan.mode, ImportPreviewMode.partiallyDuplicate);
    });
  });

  group('runImport 入库', () {
    test('写入批次号、导入时间与来源字段', () async {
      final AppGraph graph = await openEmptyGraph();
      final BookmarkParseResult parsed = parseSeeds(const <SeedBookmark>[
        SeedBookmark('https://example.com/a', 'A', folder: '技术'),
      ]);
      final ImportPlan plan = await planImport(
        entries: parsed.entries,
        issues: parsed.issues,
        items: graph.items,
      );
      final DateTime importedAt = DateTime.utc(2026, 12, 9, 4);
      final ImportOutcome outcome = await runImport(
        plan: plan,
        items: graph.items,
        batchId: 'import-test-1',
        importedAt: importedAt,
      );
      expect(outcome.added, 1);
      expect(outcome.failed, 0);
      final Item item = (await graph.items.getByContentKey(
        parsed.entries.single.contentKey,
        SourceType.bookmark,
      ))!;
      expect(item.importBatchId, 'import-test-1');
      expect(item.importedAt.toUtc(), importedAt);
      expect(item.sourceType, SourceType.bookmark);
      expect(item.platform, Platform.browser);
      expect(item.status, ItemStatus.available);
      expect(item.sourceFolderName, '技术');
    });

    test('只写勾选文件夹下的条目', () async {
      final AppGraph graph = await openEmptyGraph();
      final BookmarkParseResult parsed = parseSeeds(const <SeedBookmark>[
        SeedBookmark('https://example.com/a', 'A', folder: '技术'),
        SeedBookmark('https://example.com/b', 'B', folder: '灵感'),
      ]);
      final ImportPlan plan = await planImport(
        entries: parsed.entries,
        issues: parsed.issues,
        items: graph.items,
      );
      expect(plan.folders.length, 2);
      final String selected = plan.folders.first.id;
      final ImportOutcome outcome = await runImport(
        plan: plan,
        items: graph.items,
        batchId: 'import-test-2',
        importedAt: DateTime.utc(2026, 12, 9),
        selectedFolderIds: <String>{selected},
      );
      expect(outcome.added, 1);
      final ItemPage page = await graph.items.query(
        const ItemQuery(sourceTypes: <SourceType>[SourceType.bookmark]),
      );
      expect(page.items.length, 1);
      expect(page.items.single.sourceFolderName, '技术');
    });

    test('重复条目不重复写', () async {
      final AppGraph graph = await openEmptyGraph();
      await seedExisting(graph, const <SeedBookmark>[
        SeedBookmark('https://example.com/a', 'A'),
      ]);
      final BookmarkParseResult parsed = parseSeeds(const <SeedBookmark>[
        SeedBookmark('https://example.com/a', 'A'),
        SeedBookmark('https://example.com/b', 'B'),
      ]);
      final ImportPlan plan = await planImport(
        entries: parsed.entries,
        issues: parsed.issues,
        items: graph.items,
      );
      final ImportOutcome outcome = await runImport(
        plan: plan,
        items: graph.items,
        batchId: 'import-test-3',
        importedAt: DateTime.utc(2026, 12, 9),
      );
      expect(outcome.added, 1);
      expect(outcome.skipped, 1);
      final ItemPage page = await graph.items.query(
        const ItemQuery(sourceTypes: <SourceType>[SourceType.bookmark]),
      );
      expect(page.items.length, 2);
    });

    test('单条写入失败不中断整体，失败计入明细', () async {
      final AppGraph graph = await openEmptyGraph();
      final BookmarkParseResult parsed = parseSeeds(const <SeedBookmark>[
        SeedBookmark('https://example.com/a', 'A'),
        SeedBookmark('https://example.com/b', 'B'),
        SeedBookmark('https://example.com/c', 'C'),
      ]);
      final ImportPlan plan = await planImport(
        entries: parsed.entries,
        issues: parsed.issues,
        items: graph.items,
      );
      final ImportOutcome outcome = await runImport(
        plan: plan,
        items: graph.items,
        batchId: 'import-test-4',
        importedAt: DateTime.utc(2026, 12, 9),
        upsert: (Item item) async {
          if (item.url.contains('/b')) {
            throw Exception('磁盘写入失败（测试注入）');
          }
          return graph.items.upsert(item);
        },
      );
      expect(outcome.added, 2);
      expect(outcome.failed, 1);
      expect(outcome.failures.single.entry.url, contains('/b'));
      expect(outcome.failures.single.message, contains('磁盘写入失败'));
    });

    test('批次号可指定，未指定时按时间生成', () {
      final String id = newImportBatchId(DateTime.utc(2026, 12, 9, 4));
      expect(id, startsWith('import-'));
      final String id2 = newImportBatchId(DateTime.utc(2026, 12, 9, 4));
      expect(id, id2);
    });
  });
}
