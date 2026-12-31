import 'package:flutter_test/flutter_test.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';

import 'package:bookmarkhub_android/data/platform/adapters.dart';
import 'support/legacy_api.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/domain/notifications/notification_models.dart';
import 'package:bookmarkhub_android/features/settings/storage_card.dart';
import 'package:bookmarkhub_android/data/auth/account_storage.dart';
import 'package:bookmarkhub_android/features/trash/recycle_bin_page.dart';
import 'package:bookmarkhub_android/ui/strings.dart';
import 'package:bookmarkhub_android/app/home_shell.dart';
import 'package:bookmarkhub_android/features/auth/login_page.dart';
import 'package:bookmarkhub_android/domain/trash/trash_models.dart';
import 'package:bookmarkhub_android/domain/settings/storage_settings.dart';
import 'support/in_memory_storage_settings_repository.dart';
import 'support/test_app.dart';
import 'support/in_memory_notifications.dart';

class _FakeStorage extends AccountStorage {
  _FakeStorage({this.saved});

  SavedAccount? saved;
  String? zhihuCookie;
  bool cleared = false;

  @override
  Future<SavedAccount?> load() async => saved;

  @override
  Future<void> save(SavedAccount account) async {
    saved = account;
  }

  @override
  Future<void> clear() async {
    saved = null;
    cleared = true;
  }

  @override
  Future<String?> loadCookie(String platform) async {
    if (platform == platformBilibili) return saved?.cookie;
    if (platform == platformZhihu) return zhihuCookie;
    return null;
  }

  @override
  Future<void> saveCookie(String platform, String cookie) async {
    if (platform == platformBilibili) {
      saved = SavedAccount(cookie: cookie, displayName: '已登录');
    }
    if (platform == platformZhihu) zhihuCookie = cookie;
  }

  @override
  Future<void> clearCookie(String platform) async {
    if (platform == platformBilibili) saved = null;
    if (platform == platformZhihu) zhihuCookie = null;
  }

  @override
  Future<String?> loadDisplayName(String platform) async => null;

  @override
  Future<void> saveDisplayName(String platform, String name) async {}
}

class _FakeClient extends ApiClient {
  _FakeClient(this.kind);

  final ProbeKind kind;

  @override
  Future<ProbeResult> probe() async => ProbeResult(kind);
}

class _FakeTrash implements TrashRepository {
  _FakeTrash({required List<TrashItem> items, required this.fixedNow})
    : items = List<TrashItem>.of(items);

  final List<TrashItem> items;
  final DateTime fixedNow;
  final List<TrashItem> restored = <TrashItem>[];
  int cleanupCalls = 0;

  @override
  DateTime now() => fixedNow;

  @override
  Future<List<TrashItem>> loadItems() async {
    final List<TrashItem> sorted = List<TrashItem>.of(items)
      ..sort((TrashItem a, TrashItem b) => b.deletedAt.compareTo(a.deletedAt));
    return sorted;
  }

  @override
  Future<int> cleanupExpired() async {
    cleanupCalls++;
    final int before = items.length;
    items.removeWhere((TrashItem item) => !item.expiresAt.isAfter(fixedNow));
    return before - items.length;
  }

  @override
  Future<TrashItem?> restore(String id) async {
    final int index = items.indexWhere((TrashItem item) => item.id == id);
    if (index < 0) return null;
    final TrashItem item = items.removeAt(index);
    restored.add(item);
    return item;
  }

  @override
  Future<void> purge(String id) async {
    items.removeWhere((TrashItem item) => item.id == id);
  }

  @override
  Future<void> empty() async {
    items.clear();
  }
}

Future<void> _pumpRecycle(WidgetTester tester, _FakeTrash trash) async {
  tester.view.physicalSize = const Size(900, 700);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    FluentApp(
      key: UniqueKey(),
      theme: buildFluentLightTheme(),
      home: RecycleBinPage(repository: trash),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpSettings(
  WidgetTester tester, {
  required _FakeStorage storage,
  required _FakeTrash trash,
  required StorageSettingsRepository settings,
  VoidCallback? onLoggedOut,
}) async {
  tester.view.physicalSize = const Size(900, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    FluentApp(
      key: UniqueKey(),
      theme: buildFluentLightTheme(),
      home: testSettingsPage(
        storage: storage,
        trashRepository: trash,
        storageSettings: settings,
        notificationSettings: InMemoryNotificationSettingsRepository(),
        permissionGateway: const NoopNotificationPermissionGateway(),
        onLoggedOut: onLoggedOut,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _dialogText(String text) =>
    find.descendant(of: find.byType(ContentDialog), matching: find.text(text));

TrashItem _item(
  String id,
  String title, {
  required DateTime deletedAt,
  List<String> tags = const <String>[],
  String note = '',
  String collectionName = '学习夹',
  bool collectionAvailable = true,
}) {
  return TrashItem(
    id: id,
    title: title,
    platform: 'B站',
    deletedAt: deletedAt,
    expiresAt: deletedAt.add(const Duration(days: 30)),
    tags: tags,
    note: note,
    collectionName: collectionName,
    collectionAvailable: collectionAvailable,
  );
}

void main() {
  final DateTime now = DateTime(2026, 12, 11, 10);

  testWidgets('回收站：最后一天显示「剩余 1 天（今天到期）」，到期项进页面被清除', (
    WidgetTester tester,
  ) async {
    final _FakeTrash trash = _FakeTrash(
      fixedNow: now,
      items: <TrashItem>[
        _item(
          'last-day',
          '最后一天条目',
          deletedAt: now.subtract(const Duration(days: 29)),
        ),
        _item(
          'normal',
          '还有五天',
          deletedAt: now.subtract(const Duration(days: 25)),
        ),
        _item(
          'expired',
          '已到期条目',
          deletedAt: now.subtract(const Duration(days: 31)),
        ),
      ],
    );
    await _pumpRecycle(tester, trash);

    expect(trash.cleanupCalls, 1);
    expect(find.text('已到期条目'), findsNothing);
    expect(find.text('剩余 1 天（今天到期）'), findsOneWidget);
    expect(find.text('剩余 5 天'), findsOneWidget);
    expect(find.text(trashCountLabel(2)), findsOneWidget);
  });

  testWidgets('恢复：标签与备注保留、原集合可用时回原集合', (WidgetTester tester) async {
    final _FakeTrash trash = _FakeTrash(
      fixedNow: now,
      items: <TrashItem>[
        _item(
          't1',
          '带标签条目',
          deletedAt: now.subtract(const Duration(days: 2)),
          tags: <String>['标签A', '标签B'],
          note: '我的备注',
        ),
      ],
    );
    await _pumpRecycle(tester, trash);

    await tester.tap(find.text(btnRestore));
    await tester.pumpAndSettle();

    expect(find.text(toastRestored), findsOneWidget);
    expect(trash.restored, hasLength(1));
    expect(trash.restored.single.tags, <String>['标签A', '标签B']);
    expect(trash.restored.single.note, '我的备注');
    expect(trash.restored.single.collectionName, '学习夹');
    expect(find.text('带标签条目'), findsNothing);
  });

  testWidgets('恢复：原集合不可用时追加「已放回收藏箱」提示', (WidgetTester tester) async {
    final _FakeTrash trash = _FakeTrash(
      fixedNow: now,
      items: <TrashItem>[
        _item(
          't1',
          '无集合条目',
          deletedAt: now.subtract(const Duration(days: 2)),
          collectionAvailable: false,
        ),
      ],
    );
    await _pumpRecycle(tester, trash);
    await tester.tap(find.text(btnRestore));
    await tester.pumpAndSettle();
    expect(find.textContaining('原集合已不存在，已放回收藏箱'), findsOneWidget);
  });

  testWidgets('彻底删除：轻确认（无输入框），确认后从列表移除', (WidgetTester tester) async {
    final _FakeTrash trash = _FakeTrash(
      fixedNow: now,
      items: <TrashItem>[
        _item('t1', '要删的条目', deletedAt: now.subtract(const Duration(days: 2))),
      ],
    );
    await _pumpRecycle(tester, trash);

    await tester.tap(find.text(btnPurge));
    await tester.pumpAndSettle();
    expect(_dialogText(dialogPurgeTitle), findsOneWidget);
    expect(find.text(dialogPurgeBody), findsOneWidget);
    expect(find.byType(TextBox), findsNothing);

    await tester.tap(_dialogText(btnPurge));
    await tester.pumpAndSettle();
    expect(find.text('要删的条目'), findsNothing);
    expect(find.text(recycleEmptyTitle), findsOneWidget);
  });

  testWidgets('清空回收站：轻确认，正文含条数与「删除后无法恢复」', (WidgetTester tester) async {
    final _FakeTrash trash = _FakeTrash(
      fixedNow: now,
      items: <TrashItem>[
        _item('t1', '条目一', deletedAt: now.subtract(const Duration(days: 1))),
        _item('t2', '条目二', deletedAt: now.subtract(const Duration(days: 2))),
      ],
    );
    await _pumpRecycle(tester, trash);

    await tester.tap(find.text(btnEmptyRecycle));
    await tester.pumpAndSettle();
    expect(find.byType(ContentDialog), findsOneWidget);
    expect(find.text('将永久删除 2 条内容，删除后无法恢复。'), findsOneWidget);
    expect(find.byType(TextBox), findsNothing);

    await tester.tap(
      find.descendant(
        of: find.byType(ContentDialog),
        matching: find.widgetWithText(FilledButton, btnEmptyRecycle),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(recycleEmptyTitle), findsOneWidget);
    expect(trash.items, isEmpty);
  });

  testWidgets('设置存储：显示完整路径、重新检测成功/失败、D5 下隐藏更改位置', (WidgetTester tester) async {
    const String path = r'D:\BookmarkHub\library';
    final _FakeTrash trash = _FakeTrash(fixedNow: now, items: <TrashItem>[]);
    final InMemoryStorageSettingsRepository settings =
        InMemoryStorageSettingsRepository(
          currentPath: path,
          detection: const StorageDetection.failed('目录不可写'),
        );
    await _pumpSettings(
      tester,
      storage: _FakeStorage(),
      trash: trash,
      settings: settings,
    );

    expect(find.text(path), findsOneWidget);
    // D5：数据层不支持迁移时，入口必须隐藏。
    expect(find.text('更改位置'), findsNothing);

    await tester.tap(find.text(btnRedetect));
    await tester.pumpAndSettle();
    expect(find.textContaining('检测失败：目录不可写'), findsOneWidget);

    settings.detection = const StorageDetection.ok();
    await tester.tap(find.text(btnRedetect));
    await tester.pumpAndSettle();
    expect(find.textContaining('检测正常 · 上次检测'), findsOneWidget);
  });

  testWidgets('退出登录：正文写明只清凭证；确认后凭证清空、数据保留', (WidgetTester tester) async {
    final _FakeStorage storage = _FakeStorage(
      saved: const SavedAccount(cookie: 'SESSDATA=x', displayName: '已登录'),
    );
    storage.zhihuCookie = 'z_c0=KEEP';
    final _FakeTrash trash = _FakeTrash(
      fixedNow: now,
      items: <TrashItem>[
        _item('t1', '条目一', deletedAt: now.subtract(const Duration(days: 1))),
      ],
    );
    final InMemoryStorageSettingsRepository settings =
        InMemoryStorageSettingsRepository();
    bool loggedOut = false;
    await _pumpSettings(
      tester,
      storage: storage,
      trash: trash,
      settings: settings,
      onLoggedOut: () => loggedOut = true,
    );

    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.tap(find.text('退出登录'));
    await tester.pumpAndSettle();

    expect(_dialogText(dialogLogoutTitle), findsOneWidget);
    expect(find.text(dialogLogoutBody('B站')), findsOneWidget);
    expect(find.textContaining('只清本机登录凭证，本地收藏、标签与设置保留'), findsOneWidget);

    await tester.tap(_dialogText(btnLogoutConfirm));
    await tester.pumpAndSettle();

    expect(storage.cleared, isTrue);
    expect(storage.zhihuCookie, isNull);
    expect(loggedOut, isTrue);
    // 数据保留：回收站条目与存储设置路径不受影响。
    expect(trash.items, hasLength(1));
    expect(settings.currentPath, isNotEmpty);
  });

  testWidgets('设置页提供登录其他平台入口，点击进入登录页', (WidgetTester tester) async {
    final _FakeStorage storage = _FakeStorage();
    final _FakeTrash trash = _FakeTrash(fixedNow: now, items: <TrashItem>[]);
    final InMemoryStorageSettingsRepository settings =
        InMemoryStorageSettingsRepository();
    await _pumpSettings(
      tester,
      storage: storage,
      trash: trash,
      settings: settings,
    );

    expect(find.text(settingsAddPlatformLogin), findsOneWidget);
    await tester.tap(find.text(settingsAddPlatformLogin));
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.text(platformXiaoheiheLabel), findsOneWidget);
  });

  testWidgets('设置页不再重复放置同步单元入口', (WidgetTester tester) async {
    await _pumpSettings(
      tester,
      storage: _FakeStorage(),
      trash: _FakeTrash(fixedNow: now, items: <TrashItem>[]),
      settings: InMemoryStorageSettingsRepository(),
    );

    expect(find.text(navSyncUnitsManage), findsNothing);
  });

  testWidgets('设置子页有返回按钮，按 Esc 可返回设置页', (WidgetTester tester) async {
    await _pumpSettings(
      tester,
      storage: _FakeStorage(),
      trash: _FakeTrash(fixedNow: now, items: <TrashItem>[]),
      settings: InMemoryStorageSettingsRepository(),
    );

    await tester.tap(find.text(settingsAddPlatformLogin));
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('app-bar-back')), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsNothing);
    expect(find.text(settingsAddPlatformLogin), findsOneWidget);
  });
  testWidgets('应用启动时清理回收站到期项一次', (WidgetTester tester) async {
    final _FakeTrash trash = _FakeTrash(
      fixedNow: now,
      items: <TrashItem>[
        _item(
          'expired',
          '已到期',
          deletedAt: now.subtract(const Duration(days: 31)),
        ),
      ],
    );
    final _FakeStorage storage = _FakeStorage(
      saved: const SavedAccount(cookie: 'SESSDATA=x', displayName: '已登录'),
    );

    await tester.pumpWidget(
      FluentApp(
        home: testStartupGate(
          storage: storage,
          client: _FakeClient(ProbeKind.valid),
          loadEntries: () async => <FavEntry>[],
          trashRepository: trash,
          storageSettings: InMemoryStorageSettingsRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(trash.cleanupCalls, 1);
    expect(trash.items, isEmpty);
    expect(find.byType(HomePage), findsOneWidget);
  });
}

String trashCountLabel(int count) => '共 $count 条';
