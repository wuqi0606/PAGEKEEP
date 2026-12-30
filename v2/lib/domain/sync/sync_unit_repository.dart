import 'package:bookmarkhub_android/domain/sync/sync_unit.dart';

abstract class SyncUnitRepository {
  /// 乐观锁版本：打开弹窗时读到，保存时带回。
  int get version;

  Future<List<SyncUnit>> loadUnits();

  Future<FolderLoadResult> loadFolders(SyncPlatform platform);

  Future<SaveUnitsResult> saveUnits(
    List<UnitDraft> drafts, {
    required int expectedVersion,
  });

  Future<void> deleteUnit(String unitId);

  Future<SyncUnit> renameUnit(String unitId, String name);

  Future<SyncUnit> syncUnit(SyncUnit unit);
}
