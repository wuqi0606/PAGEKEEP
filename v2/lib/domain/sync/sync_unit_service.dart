import 'package:bookmarkhub_android/domain/auth/credential_store.dart';
import 'package:bookmarkhub_android/domain/platform/platform.dart';
import 'package:bookmarkhub_android/domain/sync/sync_pipeline.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit_repository.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit_store.dart';

/// 同步平台枚举 → 平台标识。
String? platformIdOf(SyncPlatform platform) {
  switch (platform) {
    case SyncPlatform.bilibili:
      return platformBilibili;
    case SyncPlatform.zhihu:
      return platformZhihu;
    case SyncPlatform.xiaoheihe:
      return platformXiaoheihe;
    case SyncPlatform.xiaohongshu:
      return platformXiaohongshu;
    case SyncPlatform.tieba:
      return null;
  }
}

/// 用平台适配器工厂表构造同步单元所需 provider。
PlatformAdapterProvider adapterProviderFromFactories(
  Map<String, AdapterFactory> factories,
) {
  return (SyncPlatform platform, String cookie) {
    final String? id = platformIdOf(platform);
    if (id == null) return null;
    return factories[id]?.call(cookie);
  };
}

/// 按 #192 的适配器列出收藏夹。四种情形严格分开：不可用档零请求；
/// 凭证缺失/过期；限流/网络失败；登录有效但无收藏夹。
Future<FolderLoadResult> loadFoldersWithAdapters(
  SyncPlatform platform, {
  required CredentialStore? credentials,
  required PlatformAdapterProvider? provider,
}) async {
  if (!platform.selectable) {
    return const FolderLoadResult.failed(FolderLoadFailure.unavailable);
  }
  if (credentials == null || provider == null) {
    return const FolderLoadResult.failed(FolderLoadFailure.network);
  }
  final String? cookie = await credentials.loadCookie(platform.name);
  if (cookie == null || cookie.isEmpty) {
    return const FolderLoadResult.failed(FolderLoadFailure.loginExpired);
  }
  final PlatformAdapter? adapter = provider(platform, cookie);
  if (adapter == null) {
    return const FolderLoadResult.failed(FolderLoadFailure.network);
  }
  final LoginStatus login = await adapter.checkLogin();
  switch (login) {
    case LoginStatus.notLoggedIn:
      return const FolderLoadResult.failed(FolderLoadFailure.loginExpired);
    case LoginStatus.riskControl:
      return const FolderLoadResult.failed(FolderLoadFailure.rateLimited);
    case LoginStatus.networkError:
      return const FolderLoadResult.failed(FolderLoadFailure.network);
    case LoginStatus.valid:
      break;
  }
  final List<RemoteFolder> folders = await adapter.listFolders();
  if (folders.isEmpty) {
    return const FolderLoadResult.failed(FolderLoadFailure.noFolders);
  }
  return FolderLoadResult.folders(
    folders
        .map(
          (RemoteFolder folder) =>
              PlatformFolder(id: folder.id, name: folder.name, count: 0),
        )
        .toList(),
  );
}

/// 同步单元应用服务：编排收藏夹读取、同步和仓储写入，
/// 数据库仓储只负责持久化。
class SyncUnitService implements SyncUnitRepository {
  SyncUnitService({
    required this.store,
    required this.credentials,
    required this.adapterFactories,
    required this.pipelineStore,
  });

  final SyncUnitStore store;
  final CredentialStore credentials;
  final Map<String, AdapterFactory> adapterFactories;
  final SyncItemStore pipelineStore;

  @override
  int get version => store.version;

  @override
  Future<List<SyncUnit>> loadUnits() async {
    await store.reconcileLibrary();
    await store.refreshCounts();
    return store.loadUnits();
  }

  @override
  Future<FolderLoadResult> loadFolders(SyncPlatform platform) =>
      loadFoldersWithAdapters(
        platform,
        credentials: credentials,
        provider: adapterProviderFromFactories(adapterFactories),
      );

  @override
  Future<SaveUnitsResult> saveUnits(
    List<UnitDraft> drafts, {
    required int expectedVersion,
  }) => store.saveUnits(drafts, expectedVersion: expectedVersion);

  @override
  Future<void> deleteUnit(String unitId) => store.deleteUnit(unitId);

  @override
  Future<SyncUnit> renameUnit(String unitId, String name) =>
      store.renameUnit(unitId, name);

  @override
  Future<SyncUnit> syncUnit(SyncUnit unit) async {
    await store.markSyncStatus(unit.id, SyncUnitStatus.syncing);
    bool failed = false;
    try {
      final String? cookie = await credentials.loadCookie(unit.platform.name);
      final String? platformId = platformIdOf(unit.platform);
      final PlatformAdapter? adapter =
          cookie == null || cookie.isEmpty || platformId == null
          ? null
          : adapterFactories[platformId]?.call(cookie);
      if (adapter == null) {
        failed = true;
      } else {
        final SyncPipeline pipeline = SyncPipeline(store: pipelineStore);
        final SyncBatch batch = await pipeline.run(
          sources: <SyncSource>[
            SyncSource(
              adapter: adapter,
              folder: RemoteFolder(id: unit.folderId, name: unit.folderName),
            ),
          ],
          accountId: unit.platform.name,
        );
        failed = batch.status != BatchStatus.succeeded;
      }
    } catch (_) {
      failed = true;
    }
    final int count = await store.countFolderItems(
      unit.platform.name,
      unit.folderId,
    );
    await store.markSyncStatus(
      unit.id,
      failed ? SyncUnitStatus.failed : SyncUnitStatus.normal,
      itemCount: count,
    );
    return await store.findUnit(unit.id) ??
        unit.copyWith(
          status: failed ? SyncUnitStatus.failed : SyncUnitStatus.normal,
        );
  }
}
