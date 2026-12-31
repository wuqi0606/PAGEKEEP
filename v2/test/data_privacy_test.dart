import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';

import 'package:bookmarkhub_android/features/privacy/privacy_strings.dart';
import 'package:bookmarkhub_android/domain/backup/backup_models.dart';
import 'package:bookmarkhub_android/data/backup/backup_service.dart';
import 'package:bookmarkhub_android/features/privacy/data_privacy_page.dart';
import 'support/in_memory_backup.dart';
import 'package:bookmarkhub_android/domain/backup/data_privacy_controller.dart';

class _StringReader implements FileReader {
  _StringReader(this.content);

  final String content;

  @override
  Future<String> read() async => content;
}

class _MemorySink implements ImportSink {
  final Set<String> ids = <String>{};

  @override
  Future<ImportSummary> merge(Map<String, dynamic> backup) async {
    int added = 0;
    int skipped = 0;
    for (final Object? raw in backup['items'] as List<dynamic>) {
      final Map<String, dynamic> item = raw as Map<String, dynamic>;
      final String id = item['id'] as String;
      if (ids.contains(id)) {
        skipped++;
      } else {
        ids.add(id);
        added++;
      }
    }
    return ImportSummary(added: added, skipped: skipped);
  }
}

Future<void> _pumpPage(
  WidgetTester tester,
  DataPrivacyController controller, {
  VoidCallback? onRelogin,
}) async {
  await tester.pumpWidget(
    FluentApp(
      key: UniqueKey(),
      theme: buildFluentLightTheme(),
      home: DataPrivacyPage(controller: controller, onRelogin: onRelogin),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('千分位格式：1,234', () {
    expect(formatStat(0), '0');
    expect(formatStat(999), '999');
    expect(formatStat(1234), '1,234');
    expect(formatStat(1234567), '1,234,567');
  });

  test('导出：按 #169 生成文件，文件里没有任何凭证字段', () async {
    final Directory dir = await Directory.systemTemp.createTemp(
      'bh_backup_test',
    );
    final BackupService service = BackupService(
      snapshot: () async => const BackupSnapshot(
        items: <Map<String, Object?>>[
          <String, Object?>{'id': 'bilibili:BV1:favorite', 'title': '条目一'},
          <String, Object?>{'id': 'bilibili:BV2:favorite', 'title': '条目二'},
        ],
        tags: <Map<String, Object?>>[
          <String, Object?>{'name': '标签A', 'color': '#E57373'},
        ],
        trashCount: 3,
      ),
    );

    final ExportResult result = await service.exportTo(dir);
    final File file = File(result.path);
    expect(await file.exists(), isTrue);
    final String text = await file.readAsString();
    for (final String forbidden in <String>[
      'cookie',
      'Cookie',
      'SESSDATA',
      'token',
      'password',
      'BDUSS',
    ]) {
      expect(text.contains(forbidden), isFalse, reason: '不得出现 $forbidden');
    }
    expect(text.contains('"schemaVersion": 1'), isTrue);
    expect(text.contains('"generator": "bookmark_hub"'), isTrue);
    expect(text.contains('"items": 2'), isTrue);
    expect(result.itemCount, 2);
    expect(result.trashCount, 3);
    expect(result.bytes, greaterThan(0));
    await dir.delete(recursive: true);
  });

  test('导出失败：目录不可写走目录类文案', () async {
    final String badPath =
        '${Directory.systemTemp.path}${Platform.pathSeparator}'
        'bh_missing_${DateTime.now().microsecondsSinceEpoch}';
    final BackupService service = BackupService(
      snapshot: () async =>
          const BackupSnapshot(items: <Map<String, Object?>>[]),
    );
    await expectLater(
      service.exportTo(Directory(badPath)),
      throwsA(
        isA<ExportFailure>().having(
          (ExportFailure e) => e.reason,
          'reason',
          exportFailNotWritable,
        ),
      ),
    );
  });

  test('导入：合法备份合并，重复导入全部跳过', () async {
    // 这一份备份必须是**合法的**（#169 §7.1 的 E6：条目不能缺必填字段）。
    // 原来的夹具只写了 `{'id': 'a'}`，那是**非法**备份——#201 补上 E6 校验后
    // 它会被正确拒绝。这里补齐必填字段，测试的意图（合法备份 → 合并 →
    // 再导一次全部跳过）保持不变。
    Map<String, Object?> legalItem(String id) => <String, Object?>{
      'id': id,
      'contentKey': 'platform:$id',
      'sourceType': 'favorite',
      'platform': 'bilibili',
      'nativeId': id,
      'title': '标题 $id',
      'summary': null,
      'url': 'https://www.bilibili.com/video/$id',
      'jumpUrl': 'https://www.bilibili.com/video/$id',
      'coverUrl': null,
      'authorName': null,
      'authorUrl': null,
      'collectedAt': null,
      'timeConfidence': 'unknown',
      'sourceFolderId': null,
      'sourceFolderName': null,
      'tags': <String>[],
      'note': null,
      'status': 'available',
      'favoriteState': 'on',
      'likeState': 'unknown',
      'importedAt': '2026-12-11T15:40:00+08:00',
      'lastSeenAt': '2026-12-11T15:40:00+08:00',
    };

    final Map<String, Object?> doc = <String, Object?>{
      'schemaVersion': 1,
      'appVersion': '2.0.10',
      'exportedAt': DateTime.now().toIso8601String(),
      'generator': 'bookmark_hub',
      'counts': <String, Object?>{
        'items': 2,
        'tags': 0,
        'collections': 0,
        'collectionItems': 0,
        'syncUnits': 0,
      },
      'items': <Map<String, Object?>>[legalItem('a'), legalItem('b')],
      'tags': <dynamic>[],
      'collections': <dynamic>[],
      'collectionItems': <dynamic>[],
      'syncUnits': <dynamic>[],
      'settings': <String, Object?>{},
    };
    final String json = const JsonEncoder().convert(doc);
    final BackupService service = BackupService(
      snapshot: () async => const BackupSnapshot(),
    );
    final _MemorySink sink = _MemorySink();

    final ImportSummary first = await service.importFrom(
      _StringReader(json),
      sink,
    );
    expect(first.added, 2);
    expect(first.skipped, 0);

    final ImportSummary second = await service.importFrom(
      _StringReader(json),
      sink,
    );
    expect(second.added, 0);
    expect(second.skipped, 2);
  });

  test('导入拒绝：新版本文件明确拒绝，不静默忽略字段', () async {
    final BackupService service = BackupService(
      snapshot: () async => const BackupSnapshot(),
    );
    final String json = const JsonEncoder().convert(<String, Object?>{
      'schemaVersion': backupSchemaVersion + 1,
      'generator': backupGenerator,
    });
    await expectLater(
      service.importFrom(_StringReader(json), _MemorySink()),
      throwsA(isA<BackupTooNewException>()),
    );
  });

  test('导入拒绝：损坏/非本应用备份整份拒绝', () async {
    final BackupService service = BackupService(
      snapshot: () async => const BackupSnapshot(),
    );
    await expectLater(
      service.importFrom(_StringReader('不是一个 JSON'), _MemorySink()),
      throwsA(isA<InvalidBackupException>()),
    );

    final String wrongGenerator = const JsonEncoder().convert(<String, Object?>{
      'schemaVersion': 1,
      'generator': 'other_app',
    });
    await expectLater(
      service.importFrom(_StringReader(wrongGenerator), _MemorySink()),
      throwsA(isA<InvalidBackupException>()),
    );

    // counts 与数组长度不一致 → 判损坏。
    final String mismatch = const JsonEncoder().convert(<String, Object?>{
      'schemaVersion': 1,
      'appVersion': '2.0.10',
      'exportedAt': '2026-12-11T00:00:00+08:00',
      'generator': 'bookmark_hub',
      'counts': <String, Object?>{
        'items': 2,
        'tags': 0,
        'collections': 0,
        'collectionItems': 0,
        'syncUnits': 0,
      },
      'items': <dynamic>[],
      'tags': <dynamic>[],
      'collections': <dynamic>[],
      'collectionItems': <dynamic>[],
      'syncUnits': <dynamic>[],
      'settings': <String, Object?>{},
    });
    await expectLater(
      service.importFrom(_StringReader(mismatch), _MemorySink()),
      throwsA(isA<InvalidBackupException>()),
    );
  });

  test('合并语义：同 id 跳过、标签同名复用、集合重名加后缀、设置不覆盖', () async {
    final InMemoryImportSink sink = InMemoryImportSink(
      itemIds: <String>{'a'},
      tagNames: <String>{'已有标签'},
      collectionNames: <String>{'学习'},
      settings: <String, Object?>{'theme': 'dark'},
    );
    final Map<String, dynamic> backup = <String, dynamic>{
      'items': <Map<String, Object?>>[
        <String, Object?>{'id': 'a'},
        <String, Object?>{'id': 'b'},
      ],
      'tags': <Map<String, Object?>>[
        <String, Object?>{'name': '已有标签'},
        <String, Object?>{'name': '新标签'},
      ],
      'collections': <Map<String, Object?>>[
        <String, Object?>{'name': '学习'},
      ],
      'syncUnits': <Map<String, Object?>>[
        <String, Object?>{'platform': 'bilibili', 'folderId': '101'},
      ],
      'settings': <String, Object?>{'theme': 'light', 'notifications': true},
    };

    final ImportSummary summary = await sink.merge(backup);
    expect(summary.added, 1);
    expect(summary.skipped, 1);
    expect(sink.tagNames, containsAll(<String>['已有标签', '新标签']));
    expect(sink.collectionNames, contains('学习（导入）'));
    expect(sink.settings['theme'], 'dark', reason: '已有设置不被覆盖');
    expect(sink.settings['notifications'], isTrue);
    expect(sink.unitKeys, contains('bilibili:101'));
  });

  testWidgets('四格统计：显示千分位数字，回收站单独一格', (WidgetTester tester) async {
    await _pumpPage(
      tester,
      InMemoryDataPrivacyController(
        stats: const LibraryStats(
          items: 1234,
          tags: 12,
          collections: 3,
          trash: 5,
        ),
      ),
    );
    expect(find.text('1,234'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text(dataStatItems), findsOneWidget);
    expect(find.text(dataStatRecycle), findsOneWidget);
  });

  testWidgets('无条目时导出按钮禁用并提示还没有可导出的条目', (WidgetTester tester) async {
    await _pumpPage(
      tester,
      InMemoryDataPrivacyController(
        stats: const LibraryStats(items: 0, tags: 0, collections: 0, trash: 2),
      ),
    );
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, btnExportData),
          )
          .onPressed,
      isNull,
    );
    expect(find.text(exportEmpty), findsOneWidget);
  });

  testWidgets('导出成功：toast 报路径与条数，并提示隐私与回收站说明', (WidgetTester tester) async {
    await _pumpPage(
      tester,
      InMemoryDataPrivacyController(
        stats: const LibraryStats(items: 2, tags: 1, collections: 0, trash: 3),
        exportResult: const ExportResult(
          path: 'D:/backup.json',
          bytes: 100,
          itemCount: 2,
          trashCount: 3,
        ),
      ),
    );
    await tester.tap(find.text(btnExportData));
    await tester.pumpAndSettle();

    expect(find.text(exportDone(2, 'D:/backup.json')), findsOneWidget);
    expect(find.text(exportPrivacyNote), findsOneWidget);
    expect(find.text(exportRecycleNote(3)), findsOneWidget);
  });

  testWidgets('导出失败：显示目录不可写文案', (WidgetTester tester) async {
    await _pumpPage(
      tester,
      InMemoryDataPrivacyController(
        stats: const LibraryStats(items: 1, tags: 0, collections: 0, trash: 0),
        exportError: const ExportFailure(exportFailNotWritable),
      ),
    );
    await tester.tap(find.text(btnExportData));
    await tester.pumpAndSettle();
    expect(find.text(failExport(exportFailNotWritable)), findsOneWidget);
  });

  testWidgets('导入成功：摘要 + 需重新登录说明 + 重新登录按钮', (WidgetTester tester) async {
    bool relogin = false;
    await _pumpPage(
      tester,
      InMemoryDataPrivacyController(
        stats: const LibraryStats(items: 0, tags: 0, collections: 0, trash: 0),
        importResult: const ImportSummary(added: 2, skipped: 1),
      ),
      onRelogin: () => relogin = true,
    );
    await tester.tap(find.text(btnImportBackup));
    await tester.pumpAndSettle();

    expect(find.textContaining('不会删除你现有的数据'), findsOneWidget);
    await tester.tap(find.text('开始导入'));
    await tester.pumpAndSettle();

    expect(
      find.text(importResultSummary(added: 2, skipped: 1)),
      findsOneWidget,
    );
    expect(find.text(importReloginNote), findsOneWidget);
    await tester.tap(find.widgetWithText(Button, btnRelogin));
    await tester.pump(const Duration(milliseconds: 200));
    expect(relogin, isTrue);
  });

  testWidgets('导入拒绝：新版本与损坏文件各有明确提示', (WidgetTester tester) async {
    await _pumpPage(
      tester,
      InMemoryDataPrivacyController(
        stats: const LibraryStats(items: 0, tags: 0, collections: 0, trash: 0),
        importError: const BackupTooNewException(),
      ),
    );
    await tester.tap(find.text(btnImportBackup));
    await tester.pumpAndSettle();
    await tester.tap(find.text('开始导入'));
    await tester.pumpAndSettle();
    expect(find.text(importTooNew), findsOneWidget);

    await _pumpPage(
      tester,
      InMemoryDataPrivacyController(
        stats: const LibraryStats(items: 0, tags: 0, collections: 0, trash: 0),
        importError: const InvalidBackupException(importOtherBackup),
      ),
    );
    await tester.tap(find.text(btnImportBackup));
    await tester.pumpAndSettle();
    await tester.tap(find.text('开始导入'));
    await tester.pumpAndSettle();
    expect(find.text(importOtherBackup), findsOneWidget);
  });
}
