import 'package:bookmarkhub_android/domain/sync/sync_unit.dart';

/// 同步单元的纯持久化端口；网络/自动补登记等编排在 SyncUnitService。
abstract class SyncUnitStore {
  int get version;

  Future<void> reconcileLibrary();

  Future<void> refreshCounts();

  Future<List<SyncUnit>> loadUnits();

  Future<SaveUnitsResult> saveUnits(
    List<UnitDraft> drafts, {
    required int expectedVersion,
  });

  Future<void> deleteUnit(String unitId);

  Future<SyncUnit> renameUnit(String unitId, String name);

  Future<SyncUnit?> findUnit(String id);

  Future<void> markSyncStatus(
    String unitId,
    SyncUnitStatus status, {
    int? itemCount,
  });

  Future<int> countFolderItems(String platform, String folderId);
}
