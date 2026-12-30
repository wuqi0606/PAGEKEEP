import 'dart:async';
import 'package:bookmarkhub_android/data/platform/adapters.dart';
import 'package:bookmarkhub_android/core/http_transport.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_unit_strings.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_unit_models.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_unit_service.dart';
import 'package:bookmarkhub_android/domain/auth/credential_store.dart';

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

/// 内存态实现：B 站收藏夹走真实接口，其余平台按 #145 的降级表现。
class InMemorySyncUnitRepository implements SyncUnitRepository {
  InMemorySyncUnitRepository({
    CredentialStore? credentials,
    PlatformAdapterProvider? adapterProvider,
    HttpTransport? transport,
  })  : _credentials = credentials,
        _adapterProvider = adapterProvider,
        _transport = transport ?? const RealHttpTransport();

  final CredentialStore? _credentials;
  final PlatformAdapterProvider? _adapterProvider;
  final HttpTransport _transport;
  final List<SyncUnit> _units = <SyncUnit>[];
  int _version = 1;
  int _nextId = 1;

  @override
  int get version => _version;

  @override
  Future<List<SyncUnit>> loadUnits() async =>
      List<SyncUnit>.unmodifiable(_units);

  @override
  Future<FolderLoadResult> loadFolders(SyncPlatform platform) =>
      loadFoldersWithAdapters(
        platform,
        credentials: _credentials,
        provider: _provider,
      );

  PlatformAdapter? _provider(SyncPlatform platform, String cookie) =>
      _adapterProvider?.call(platform, cookie) ??
      defaultAdapterProvider(platform, cookie, _transport);

  @override
  Future<SaveUnitsResult> saveUnits(
    List<UnitDraft> drafts, {
    required int expectedVersion,
  }) async {
    if (expectedVersion != _version) {
      return const SaveUnitsResult.lockChanged();
    }
    // 保存前拦截：不可用档一律**不创建单元**（#195 §4.2）。
    for (final UnitDraft draft in drafts) {
      if (!draft.platform.selectable) {
        return SaveUnitsResult.unavailable(draft.platform);
      }
    }
    final List<UniqueConflict> conflicts = <UniqueConflict>[];
    for (final UnitDraft draft in drafts) {
      for (final SyncUnit unit in _units) {
        if (unit.platform == draft.platform &&
            unit.folderId == draft.folderId) {
          conflicts.add(UniqueConflict(
            folderName: draft.folderName,
            unitName: unit.name,
          ));
          break;
        }
      }
    }
    if (conflicts.isNotEmpty) {
      return SaveUnitsResult.conflicts(conflicts);
    }
    final List<SyncUnit> created = <SyncUnit>[];
    for (final UnitDraft draft in drafts) {
      created.add(SyncUnit(
        id: 'unit-${_nextId++}',
        platform: draft.platform,
        folderId: draft.folderId,
        folderName: draft.folderName,
        name: _uniqueName(draft.name),
      ));
    }
    _units.addAll(created);
    _version++;
    return SaveUnitsResult.saved(created);
  }

  String _uniqueName(String name) {
    String candidate = name;
    int suffix = 2;
    while (_units.any((SyncUnit unit) => unit.name == candidate)) {
      candidate = unitNameWithSuffix
          .replaceAll('{name}', name)
          .replaceAll('{suffix}', '$suffix');
      suffix++;
    }
    return candidate;
  }

  @override
  Future<void> deleteUnit(String unitId) async {
    _units.removeWhere((SyncUnit unit) => unit.id == unitId);
    _version++;
  }

  @override
  Future<SyncUnit> renameUnit(String unitId, String name) async {
    final int index = _units.indexWhere((SyncUnit unit) => unit.id == unitId);
    if (index < 0) throw StateError('unit not found');
    final SyncUnit renamed = SyncUnit(
      id: _units[index].id,
      platform: _units[index].platform,
      folderId: _units[index].folderId,
      folderName: _units[index].folderName,
      name: name,
      itemCount: _units[index].itemCount,
      status: _units[index].status,
    );
    _units[index] = renamed;
    _version++;
    return renamed;
  }

  @override
  Future<SyncUnit> syncUnit(SyncUnit unit) async {
    final int index = _units.indexWhere((SyncUnit item) => item.id == unit.id);
    if (index < 0) return unit;
    final SyncUnit synced = _units[index].copyWith(
      itemCount: _units[index].itemCount,
      status: SyncUnitStatus.normal,
    );
    _units[index] = synced;
    return synced;
  }
}
