import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_icons.dart';

import 'package:bookmarkhub_android/domain/sync/sync_unit.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit_repository.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_unit_strings.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_units_page.dart';

class _FakeRepo implements SyncUnitRepository {
  _FakeRepo({List<SyncUnit>? units})
    : units = List<SyncUnit>.of(units ?? <SyncUnit>[]);

  List<SyncUnit> units;
  final int _version = 1;
  int syncCalls = 0;
  Completer<void>? syncGate;

  @override
  int get version => _version;

  @override
  Future<List<SyncUnit>> loadUnits() async => List<SyncUnit>.of(units);

  @override
  Future<FolderLoadResult> loadFolders(SyncPlatform platform) async =>
      const FolderLoadResult.failed(FolderLoadFailure.network);

  @override
  Future<SaveUnitsResult> saveUnits(
    List<UnitDraft> drafts, {
    required int expectedVersion,
  }) async => throw UnimplementedError('同步单元应为自动生成，不应调用新建');

  @override
  Future<void> deleteUnit(String unitId) async =>
      throw UnimplementedError('同步单元不支持删除');

  @override
  Future<SyncUnit> renameUnit(String unitId, String name) async =>
      throw UnimplementedError('同步单元不支持重命名');

  @override
  Future<SyncUnit> syncUnit(SyncUnit unit) async {
    syncCalls++;
    if (syncGate != null) await syncGate!.future;
    final int index = units.indexWhere((SyncUnit item) => item.id == unit.id);
    if (index < 0) return unit;
    units[index] = units[index].copyWith(
      itemCount: units[index].itemCount + 1,
      status: SyncUnitStatus.normal,
    );
    return units[index];
  }
}

Future<void> _pumpPage(WidgetTester tester, _FakeRepo repo) async {
  tester.view.physicalSize = const Size(800, 700);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    FluentApp(
      key: UniqueKey(),
      theme: buildFluentLightTheme(),
      home: SyncUnitsPage(key: ValueKey<Object>(repo), repository: repo),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('同步单元自动生成：空态无新建按钮，列表行无编辑/删除', (WidgetTester tester) async {
    final _FakeRepo empty = _FakeRepo();
    await _pumpPage(tester, empty);
    expect(find.text(unitEmptyTitle), findsOneWidget);
    expect(find.text(unitEmptyDesc), findsOneWidget);
    expect(find.text('新建同步单元'), findsNothing);
    expect(find.byKey(const ValueKey<String>('new-sync-unit-button')), findsNothing);

    final _FakeRepo repo = _FakeRepo(
      units: <SyncUnit>[
        const SyncUnit(
          id: 'u1',
          platform: SyncPlatform.bilibili,
          folderId: '101',
          folderName: '学习夹',
          name: '学习单元',
          itemCount: 12,
        ),
      ],
    );
    await _pumpPage(tester, repo);
    expect(find.text('学习单元'), findsOneWidget);
    expect(find.text('B站 · 学习夹 · 12 条'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('new-sync-unit-button')), findsNothing);
    expect(find.byIcon(V2Icons.edit), findsNothing);
    expect(find.byIcon(V2Icons.delete), findsNothing);
  });

  testWidgets('单元行同步：进行中显示状态与进度条，完成后刷新条目数', (WidgetTester tester) async {
    final _FakeRepo repo = _FakeRepo(
      units: <SyncUnit>[
        const SyncUnit(
          id: 'u1',
          platform: SyncPlatform.bilibili,
          folderId: 'f1',
          folderName: '学习夹',
          name: '学习夹',
          itemCount: 0,
        ),
      ],
    );
    repo.syncGate = Completer<void>();
    await _pumpPage(tester, repo);

    await tester.tap(find.byKey(const ValueKey<String>('sync-unit-u1')));
    await tester.pump();
    expect(repo.syncCalls, 1);
    expect(find.text(statusSyncingNow), findsOneWidget);
    expect(find.byType(ProgressBar), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('sync-unit-u1')), findsNothing);

    repo.syncGate!.complete();
    await tester.pumpAndSettle();
    expect(find.text(statusSyncingNow), findsNothing);
    expect(find.text('B站 · 学习夹 · 1 条'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('sync-unit-u1')), findsOneWidget);
  });
}
