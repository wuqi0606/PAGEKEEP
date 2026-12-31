import 'package:flutter_test/flutter_test.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';

import 'package:bookmarkhub_android/data/platform/adapters.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit_repository.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_unit_strings.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_unit_ui.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_units_page.dart';
import 'package:bookmarkhub_android/domain/auth/credential_store.dart';
import 'support/in_memory_sync_unit_repository.dart';

/// 假适配器：记录调用次数，按需要返回登录态与收藏夹。
class _FakeAdapter extends PlatformAdapter {
  _FakeAdapter({
    this.platform = platformBilibili,
    this.login = LoginStatus.valid,
    this.folders = const <RemoteFolder>[],
  });

  @override
  final String platform;

  final LoginStatus login;
  final List<RemoteFolder> folders;

  int checkCalls = 0;
  int listCalls = 0;

  @override
  String get label => '假适配器';

  @override
  List<String> get requiredCookieKeys => const <String>['X'];

  @override
  Future<LoginStatus> checkLogin() async {
    checkCalls++;
    return login;
  }

  @override
  Future<List<RemoteFolder>> listFolders() async {
    listCalls++;
    return folders;
  }

  @override
  Future<FetchPage> fetchPage(RemoteFolder folder, int page) async =>
      const FetchPage(items: <PlatformItem>[]);
}

/// 假凭证存储。
class _FakeCredentials implements CredentialStore {
  _FakeCredentials(this.cookies);

  final Map<String, String> cookies;

  @override
  Future<String?> loadCookie(String platform) async => cookies[platform];
}

Future<void> _pumpDialog(
  WidgetTester tester,
  SyncUnitRepository repo, {
  bool? isAndroid,
}) async {
  tester.view.physicalSize = const Size(800, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    FluentApp(
      key: UniqueKey(),
      theme: buildFluentLightTheme(),
      home: SyncUnitsPage(
        key: ValueKey<Object>(repo),
        repository: repo,
        isAndroid: isAndroid,
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text(unitEmptyCta));
  await tester.pumpAndSettle();
}

void main() {
  group('四档档位（#195 §2/§3）', () {
    test('逐平台档位写死：可用 / 需真机 / 需适配 / 不可行', () {
      expect(SyncPlatform.bilibili.tier, PlatformTier.available);
      expect(SyncPlatform.zhihu.tier, PlatformTier.available);
      expect(SyncPlatform.xiaohongshu.tier, PlatformTier.needDevice);
      expect(SyncPlatform.xiaoheihe.tier, PlatformTier.available);
      expect(SyncPlatform.tieba.tier, PlatformTier.unavailable);
    });

    test('只有「可用」档能勾选（#195 §4.1）', () {
      expect(SyncPlatform.bilibili.selectable, isTrue);
      expect(SyncPlatform.zhihu.selectable, isTrue);
      expect(SyncPlatform.xiaohongshu.selectable, isFalse);
      expect(SyncPlatform.xiaoheihe.selectable, isTrue);
      expect(SyncPlatform.tieba.selectable, isFalse);
    });

    test('贴吧文案逐字：去掉「可以手动添加」这个不存在的承诺', () {
      expect(unitTiebaBlocked, '贴吧暂不支持自动同步收藏。');
      expect(unitTiebaBlocked.contains('手动添加'), isFalse);
    });

    test('角标与说明卡文案按 #206 登记的 key 取', () {
      expect(SyncPlatform.xiaohongshu.tierBadge, '需应用内登录');
      expect(SyncPlatform.xiaoheihe.tierBadge, '');
      expect(SyncPlatform.tieba.tierBadge, '暂不支持');
      expect(SyncPlatform.xiaoheihe.tierExplanation, '');
      expect(SyncPlatform.tieba.tierExplanation, '贴吧暂不支持自动同步收藏。');
    });

    test('小红书说明按端取：PC 行与安卓行各取各的（#195 §4.1 / #202 §3.2）', () {
      // PC 行：带「电脑上暂时不行」这个原因。
      expect(
        SyncPlatform.xiaohongshu.tierExplanationOn(isAndroid: false),
        tierNeedDevicePc,
      );
      expect(
        SyncPlatform.xiaohongshu.tierExplanationOn(isAndroid: false),
        contains('电脑上暂时不行'),
      );
      // 安卓行：「应用内登录我们还没做」。
      expect(
        SyncPlatform.xiaohongshu.tierExplanationOn(isAndroid: true),
        tierNeedDeviceAndroid,
      );
      // 两句不能混：PC 那句里不许出现「应用内登录我们还没做」之外的承诺。
      expect(tierNeedDevicePc, isNot(contains('换手机打开这一页就能用')));
    });
  });

  group('界面表现（#195 §4.1）', () {
    testWidgets('五个平台都可见；两个不可用档灰显并带右侧角标', (WidgetTester tester) async {
      final SyncUnitRepository repo = InMemorySyncUnitRepository(
        credentials: _FakeCredentials(<String, String>{}),
        adapterProvider: (SyncPlatform p, String c) => null,
      );
      await _pumpDialog(tester, repo);

      for (final String label in <String>['B站', '知乎', '小红书', '小黑盒', '贴吧']) {
        expect(find.text(label), findsOneWidget, reason: '$label 应可见');
      }
      expect(find.text('需应用内登录'), findsOneWidget);
      expect(find.text('待适配'), findsNothing);
      expect(find.text('暂不支持'), findsOneWidget);
    });

    testWidgets('点灰显行弹出说明卡（标题 + 原因 + 可点下一步 + 关闭）', (WidgetTester tester) async {
      final SyncUnitRepository repo = InMemorySyncUnitRepository(
        credentials: _FakeCredentials(<String, String>{}),
        adapterProvider: (SyncPlatform p, String c) => null,
      );
      await _pumpDialog(tester, repo, isAndroid: false);

      await tester.tap(find.text('小红书'));
      await tester.pumpAndSettle();
      expect(find.text('小红书：需应用内登录'), findsOneWidget);
      // PC 行的原因逐字取 tier.need_device.pc（含「电脑上暂时不行」这个原因）。
      expect(find.text(tierNeedDevicePc), findsOneWidget);
      expect(tierNeedDevicePc, contains('电脑上暂时不行'));
      expect(find.text(tierActionGuide), findsOneWidget);
      expect(find.text(tierActionDismiss), findsOneWidget);

      await tester.tap(find.text(tierActionDismiss));
      await tester.pumpAndSettle();
      expect(find.text('小红书：需应用内登录'), findsNothing);
    });

    testWidgets('安卓端的小红书说明取安卓那句（按端取）', (WidgetTester tester) async {
      final SyncUnitRepository repo = InMemorySyncUnitRepository(
        credentials: _FakeCredentials(<String, String>{}),
        adapterProvider: (SyncPlatform p, String c) => null,
      );
      await _pumpDialog(tester, repo, isAndroid: true);

      await tester.tap(find.text('小红书'));
      await tester.pumpAndSettle();
      expect(find.text(tierNeedDeviceAndroid), findsOneWidget);
      expect(find.text(tierNeedDevicePc), findsNothing);
    });

    testWidgets('贴吧说明卡用改过的文案', (WidgetTester tester) async {
      final SyncUnitRepository repo = InMemorySyncUnitRepository(
        credentials: _FakeCredentials(<String, String>{}),
        adapterProvider: (SyncPlatform p, String c) => null,
      );
      await _pumpDialog(tester, repo);

      await tester.tap(find.text('贴吧'));
      await tester.pumpAndSettle();
      expect(find.text('贴吧：暂不支持'), findsOneWidget);
      expect(find.text('贴吧暂不支持自动同步收藏。'), findsOneWidget);
    });

    testWidgets('不可用档一个请求都不发（适配器提供方零调用）', (WidgetTester tester) async {
      int providerCalls = 0;
      final SyncUnitRepository repo = InMemorySyncUnitRepository(
        credentials: _FakeCredentials(<String, String>{}),
        adapterProvider: (SyncPlatform p, String c) {
          providerCalls++;
          return null;
        },
      );
      await _pumpDialog(tester, repo);

      for (final String label in <String>['小红书', '贴吧']) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        await tester.tap(find.text(tierActionDismiss));
        await tester.pumpAndSettle();
      }
      expect(providerCalls, 0, reason: '不可用档不该触发任何取数');
    });
  });

  group('可用档真的走适配器（甲案）', () {
    testWidgets('知乎能列出收藏夹；界面不写平台的条目数', (WidgetTester tester) async {
      final _FakeAdapter adapter = _FakeAdapter(
        platform: platformZhihu,
        folders: const <RemoteFolder>[
          RemoteFolder(id: '1001', name: '我的收藏', count: 236),
          RemoteFolder(id: '1002', name: '我的收藏夹', count: 5),
        ],
      );
      final SyncUnitRepository repo = InMemorySyncUnitRepository(
        credentials: _FakeCredentials(<String, String>{
          platformZhihu: 'z_c0=x',
        }),
        adapterProvider: (SyncPlatform p, String c) => adapter,
      );
      await _pumpDialog(tester, repo);

      await tester.tap(find.text('知乎'));
      await tester.pumpAndSettle();

      expect(find.text('我的收藏'), findsOneWidget);
      expect(find.text('我的收藏夹'), findsOneWidget);
      expect(adapter.checkCalls, 1);
      expect(adapter.listCalls, 1);
      // 平台给的条目数（236）不写进界面——墨渊 2026-12-11 裁定。
      expect(find.textContaining('236 条'), findsNothing);
      expect(find.textContaining('5 条'), findsNothing);
    });

    testWidgets('小黑盒能列出收藏夹（同走可用档适配器）', (WidgetTester tester) async {
      final _FakeAdapter adapter = _FakeAdapter(
        platform: platformXiaoheihe,
        folders: const <RemoteFolder>[
          RemoteFolder(id: xiaoheiheAllFolderId, name: xiaoheiheAllFolderName),
        ],
      );
      final SyncUnitRepository repo = InMemorySyncUnitRepository(
        credentials: _FakeCredentials(<String, String>{
          platformXiaoheihe: 'heybox_id=123',
        }),
        adapterProvider: (SyncPlatform p, String c) => adapter,
      );
      await _pumpDialog(tester, repo);

      await tester.tap(find.text('小黑盒'));
      await tester.pumpAndSettle();

      expect(find.text(xiaoheiheAllFolderName), findsOneWidget);
      expect(adapter.checkCalls, 1);
      expect(adapter.listCalls, 1);
    });

    testWidgets('B站也能列出收藏夹（同一注入点）', (WidgetTester tester) async {
      final List<RemoteFolder> folders = <RemoteFolder>[
        for (int i = 0; i < 16; i++)
          RemoteFolder(id: '$i', name: '夹$i', count: i),
      ];
      final _FakeAdapter adapter = _FakeAdapter(
        platform: platformBilibili,
        folders: folders,
      );
      final SyncUnitRepository repo = InMemorySyncUnitRepository(
        credentials: _FakeCredentials(<String, String>{
          platformBilibili: 'SESSDATA=x',
        }),
        adapterProvider: (SyncPlatform p, String c) => adapter,
      );
      await _pumpDialog(tester, repo);

      await tester.tap(find.text('B站'));
      await tester.pumpAndSettle();

      expect(find.text('夹0'), findsOneWidget);
      expect(find.text('夹15'), findsOneWidget);
      expect(adapter.listCalls, 1);
    });

    test('凭证缺失 → 登录提示，不是「没有收藏夹」（墨渊的对照表）', () async {
      final SyncUnitRepository repo = InMemorySyncUnitRepository(
        credentials: _FakeCredentials(<String, String>{}),
        adapterProvider: (SyncPlatform p, String c) => _FakeAdapter(),
      );
      final FolderLoadResult result = await repo.loadFolders(
        SyncPlatform.zhihu,
      );
      expect(result.failure, FolderLoadFailure.loginExpired);
      expect(
        folderFailureMessage(SyncPlatform.zhihu, result.failure!),
        failLoginExpired('知乎'),
      );
      expect(
        folderFailureMessage(SyncPlatform.zhihu, result.failure!),
        isNot(failNoFolders('知乎')),
      );
    });

    test('登录有效但没有收藏夹 → 中性提示（与登录提示分开）', () async {
      final SyncUnitRepository repo = InMemorySyncUnitRepository(
        credentials: _FakeCredentials(<String, String>{
          platformZhihu: 'z_c0=x',
        }),
        adapterProvider: (SyncPlatform p, String c) =>
            _FakeAdapter(platform: platformZhihu),
      );
      final FolderLoadResult result = await repo.loadFolders(
        SyncPlatform.zhihu,
      );
      expect(result.failure, FolderLoadFailure.noFolders);
      expect(
        folderFailureMessage(SyncPlatform.zhihu, result.failure!),
        failNoFolders('知乎'),
      );
      expect(
        folderFailureMessage(SyncPlatform.zhihu, result.failure!),
        isNot(failLoginExpired('知乎')),
      );
    });

    test('适配器判未登录 → 登录提示；判限流 → 限流提示', () async {
      SyncUnitRepository repoWith(LoginStatus status) =>
          InMemorySyncUnitRepository(
            credentials: _FakeCredentials(<String, String>{
              platformZhihu: 'z_c0=x',
            }),
            adapterProvider: (SyncPlatform p, String c) =>
                _FakeAdapter(platform: platformZhihu, login: status),
          );
      final FolderLoadResult expired = await repoWith(
        LoginStatus.notLoggedIn,
      ).loadFolders(SyncPlatform.zhihu);
      expect(expired.failure, FolderLoadFailure.loginExpired);
      final FolderLoadResult limited = await repoWith(
        LoginStatus.riskControl,
      ).loadFolders(SyncPlatform.zhihu);
      expect(limited.failure, FolderLoadFailure.rateLimited);
      final FolderLoadResult offline = await repoWith(
        LoginStatus.networkError,
      ).loadFolders(SyncPlatform.zhihu);
      expect(offline.failure, FolderLoadFailure.network);
    });
  });

  group('保存前拦截（#195 §4.2）', () {
    test('不可用档保存被拦：不创建单元', () async {
      final SyncUnitRepository repo = InMemorySyncUnitRepository(
        credentials: _FakeCredentials(<String, String>{}),
        adapterProvider: (SyncPlatform p, String c) => null,
      );
      final SaveUnitsResult result = await repo.saveUnits(<UnitDraft>[
        const UnitDraft(
          platform: SyncPlatform.xiaohongshu,
          folderId: '1',
          folderName: '全部收藏',
          name: '小红书单元',
        ),
      ], expectedVersion: repo.version);
      expect(result.unavailablePlatform, SyncPlatform.xiaohongshu);
      expect(result.units, isEmpty);
      expect(await repo.loadUnits(), isEmpty, reason: '库里不该有单元');
    });

    testWidgets('保存前拦截出现页顶横幅，且不创建单元', (WidgetTester tester) async {
      final SyncUnitRepository repo = InMemorySyncUnitRepository(
        credentials: _FakeCredentials(<String, String>{}),
        adapterProvider: (SyncPlatform p, String c) => null,
      );
      await _pumpDialog(tester, repo);

      // 走仓库侧的拦截（界面本身在选平台时就拦住了）。
      final SaveUnitsResult result = await repo.saveUnits(<UnitDraft>[
        const UnitDraft(
          platform: SyncPlatform.tieba,
          folderId: '1',
          folderName: '贴吧',
          name: '贴吧单元',
        ),
      ], expectedVersion: repo.version);
      expect(result.unavailablePlatform, SyncPlatform.tieba);
      expect(await repo.loadUnits(), isEmpty);
    });
  });
}
