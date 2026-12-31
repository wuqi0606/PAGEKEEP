import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_icons.dart';

import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit_repository.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_unit_strings.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_units_page.dart';

class _FakeRepo implements SyncUnitRepository {
  _FakeRepo({
    List<SyncUnit>? units,
    this.folderResults = const <SyncPlatform, FolderLoadResult>{},
    List<SaveUnitsResult>? saveResults,
  }) : units = List<SyncUnit>.of(units ?? <SyncUnit>[]),
       saveResults = List<SaveUnitsResult>.of(
         saveResults ?? <SaveUnitsResult>[],
       );

  List<SyncUnit> units;
  final Map<SyncPlatform, FolderLoadResult> folderResults;
  final List<SaveUnitsResult> saveResults;
  List<FavEntry> items = <FavEntry>[
    const FavEntry(id: 'e1', title: '条目一', platform: 'B站'),
  ];
  int _version = 1;
  int _nextId = 1;
  int syncCalls = 0;
  Completer<void>? syncGate;

  @override
  int get version => _version;

  @override
  Future<List<SyncUnit>> loadUnits() async => List<SyncUnit>.of(units);

  @override
  Future<FolderLoadResult> loadFolders(SyncPlatform platform) async {
    return folderResults[platform] ??
        const FolderLoadResult.failed(FolderLoadFailure.network);
  }

  @override
  Future<SaveUnitsResult> saveUnits(
    List<UnitDraft> drafts, {
    required int expectedVersion,
  }) async {
    if (saveResults.isNotEmpty) {
      return saveResults.removeAt(0);
    }
    final List<SyncUnit> created = drafts
        .map(
          (UnitDraft draft) => SyncUnit(
            id: 'u${_nextId++}',
            platform: draft.platform,
            folderId: draft.folderId,
            folderName: draft.folderName,
            name: draft.name,
          ),
        )
        .toList();
    units.addAll(created);
    _version++;
    return SaveUnitsResult.saved(created);
  }

  @override
  Future<void> deleteUnit(String unitId) async {
    units.removeWhere((SyncUnit unit) => unit.id == unitId);
    _version++;
  }

  @override
  Future<SyncUnit> renameUnit(String unitId, String name) async {
    final int index = units.indexWhere((SyncUnit unit) => unit.id == unitId);
    final SyncUnit renamed = units[index].copyWith();
    units[index] = SyncUnit(
      id: renamed.id,
      platform: renamed.platform,
      folderId: renamed.folderId,
      folderName: renamed.folderName,
      name: name,
      itemCount: renamed.itemCount,
      status: renamed.status,
    );
    _version++;
    return units[index];
  }

  @override
  Future<SyncUnit> syncUnit(SyncUnit unit) async {
    syncCalls++;
    if (syncGate != null) await syncGate!.future;
    final int index = units.indexWhere((SyncUnit item) => item.id == unit.id);
    if (index < 0) return unit;
    // 同步成功：条目数 +1，状态回正常，用于观察「保存后立即同步」。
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

Finder _dialogText(String text) =>
    find.descendant(of: find.byType(ContentDialog), matching: find.text(text));

Future<void> _openNew(WidgetTester tester) async {
  await tester.tap(find.text(unitEmptyCta));
  await tester.pumpAndSettle();
}

Future<void> _choosePlatform(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('单元行同步：进行中显示状态与进度条，完成后刷新条目数', (WidgetTester tester) async {
    final _FakeRepo repo = _FakeRepo();
    repo.units.add(
      const SyncUnit(
        id: 'u1',
        platform: SyncPlatform.bilibili,
        folderId: 'f1',
        folderName: '学习夹',
        name: '学习夹',
        itemCount: 0,
      ),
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

  testWidgets('空态显示 CTA，列表行显示「平台 · 收藏夹名 · N 条」与编辑/删除', (
    WidgetTester tester,
  ) async {
    final _FakeRepo empty = _FakeRepo();
    await _pumpPage(tester, empty);
    expect(find.text(unitEmptyTitle), findsOneWidget);
    expect(find.widgetWithText(FilledButton, unitEmptyCta), findsOneWidget);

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
    expect(find.byIcon(V2Icons.edit), findsOneWidget);
    expect(find.byIcon(V2Icons.delete), findsOneWidget);
  });

  testWidgets('新建五步：单选带命名，保存后立即同步并出现列表行', (WidgetTester tester) async {
    final _FakeRepo repo = _FakeRepo(
      folderResults: <SyncPlatform, FolderLoadResult>{
        SyncPlatform.bilibili: const FolderLoadResult.folders(<PlatformFolder>[
          PlatformFolder(id: '101', name: '学习夹', count: 5),
        ]),
      },
    );
    await _pumpPage(tester, repo);
    await _openNew(tester);
    expect(_dialogText('新建同步单元'), findsOneWidget);

    // 第一步：平台列表，贴吧不可选。
    expect(find.text('贴吧'), findsOneWidget);
    expect(find.text('暂不支持'), findsOneWidget);
    await _choosePlatform(tester, 'B站');

    // 第三步：勾选收藏夹。
    expect(find.text('学习夹'), findsOneWidget);
    await tester.tap(find.text('学习夹'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('下一步'));
    await tester.pumpAndSettle();

    // 第四步：仅单选时出现命名，默认名为收藏夹名。
    final TextBox nameField = tester.widget<TextBox>(find.byType(TextBox));
    expect(nameField.controller?.text, '学习夹');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    // 保存后立即触发一次同步：列表行出现且条目数从 0 变 1。
    expect(repo.syncCalls, 1);
    expect(find.text('学习单元'), findsNothing);
    expect(find.text('学习夹'), findsOneWidget);
    expect(find.text('B站 · 学习夹 · 1 条'), findsOneWidget);
  });

  testWidgets('多选时不进命名步，先出现「将创建 N 个单元」确认并列出夹名', (WidgetTester tester) async {
    final _FakeRepo repo = _FakeRepo(
      folderResults: <SyncPlatform, FolderLoadResult>{
        SyncPlatform.bilibili: const FolderLoadResult.folders(<PlatformFolder>[
          PlatformFolder(id: '101', name: '夹A'),
          PlatformFolder(id: '102', name: '夹B'),
        ]),
      },
    );
    await _pumpPage(tester, repo);
    await _openNew(tester);
    await _choosePlatform(tester, 'B站');

    await tester.tap(find.text('全选'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('下一步'));
    await tester.pumpAndSettle();

    expect(_dialogText(unitBatchTitle(2)), findsOneWidget);
    expect(find.textContaining('这次会创建：夹A、夹B'), findsOneWidget);

    await tester.tap(find.text(unitBatchConfirm));
    await tester.pumpAndSettle();

    expect(repo.syncCalls, 2);
    expect(find.text('B站 · 夹A · 1 条'), findsOneWidget);
    expect(find.text('B站 · 夹B · 1 条'), findsOneWidget);
  });

  testWidgets('唯一约束冲突与乐观锁冲突各自独立提示', (WidgetTester tester) async {
    // 唯一约束
    final _FakeRepo repo = _FakeRepo(
      folderResults: <SyncPlatform, FolderLoadResult>{
        SyncPlatform.bilibili: const FolderLoadResult.folders(<PlatformFolder>[
          PlatformFolder(id: '101', name: '学习夹'),
        ]),
      },
      saveResults: <SaveUnitsResult>[
        const SaveUnitsResult.conflicts(<UniqueConflict>[
          UniqueConflict(folderName: '学习夹', unitName: '已有单元'),
        ]),
      ],
    );
    await _pumpPage(tester, repo);
    await _openNew(tester);
    await _choosePlatform(tester, 'B站');
    await tester.tap(find.text('学习夹'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('下一步'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(_dialogText(unitBindTaken), findsOneWidget);
    expect(find.textContaining('已经有一个同步单元了：已有单元'), findsOneWidget);
    await tester.tap(find.text(unitBindKnow));
    await tester.pumpAndSettle();

    // 乐观锁
    final _FakeRepo locked = _FakeRepo(
      folderResults: <SyncPlatform, FolderLoadResult>{
        SyncPlatform.bilibili: const FolderLoadResult.folders(<PlatformFolder>[
          PlatformFolder(id: '101', name: '学习夹'),
        ]),
      },
      saveResults: <SaveUnitsResult>[const SaveUnitsResult.lockChanged()],
    );
    await _pumpPage(tester, locked);
    await _openNew(tester);
    await _choosePlatform(tester, 'B站');
    await tester.tap(find.text('学习夹'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('下一步'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(_dialogText(unitLockTitle), findsOneWidget);
    expect(find.text(unitLockBody('有变动')), findsOneWidget);
    expect(find.text(unitLockRetry), findsOneWidget);
    expect(find.text(unitLockCancel), findsOneWidget);
  });

  testWidgets('删除二次确认：正文写明条目仍留在收藏箱，删除后条目仍在', (WidgetTester tester) async {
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
    final List<FavEntry> before = List<FavEntry>.of(repo.items);

    await tester.tap(find.byIcon(V2Icons.delete));
    await tester.pumpAndSettle();

    expect(_dialogText(unitDelTitle), findsOneWidget);
    expect(find.text(unitDelBody('学习单元', 'B站', '学习夹', 12)), findsOneWidget);
    await tester.tap(find.text(unitDelConfirm));
    await tester.pumpAndSettle();

    expect(find.text(unitDelDone(12)), findsOneWidget);
    expect(find.text('学习单元'), findsNothing);
    expect(repo.units, isEmpty);
    // 删除同步单元不删条目。
    expect(repo.items, before);
    expect(repo.items, isNotEmpty);
  });

  testWidgets('拉取失败四档文案各自独立，限流档不给重试按钮', (WidgetTester tester) async {
    Future<void> openWith(FolderLoadResult result) async {
      final _FakeRepo repo = _FakeRepo(
        folderResults: <SyncPlatform, FolderLoadResult>{
          SyncPlatform.bilibili: result,
        },
      );
      await _pumpPage(tester, repo);
      await _openNew(tester);
      await _choosePlatform(tester, 'B站');
    }

    await openWith(const FolderLoadResult.failed(FolderLoadFailure.network));
    expect(find.text(failNetwork('B站')), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    await openWith(
      const FolderLoadResult.failed(FolderLoadFailure.loginExpired),
    );
    expect(find.text(failLoginExpired('B站')), findsOneWidget);
    expect(find.text('重新登录'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    await openWith(
      const FolderLoadResult.failed(FolderLoadFailure.rateLimited),
    );
    expect(find.text(failRateLimited('B站')), findsOneWidget);
    // 限流档：等待，不提供立刻重试/重新登录。
    expect(find.text('重试'), findsNothing);
    expect(find.text('重新登录'), findsNothing);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    await openWith(const FolderLoadResult.failed(FolderLoadFailure.noFolders));
    expect(find.text(failNoFolders('B站')), findsOneWidget);
    expect(find.text('重试'), findsNothing);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
  });
}
