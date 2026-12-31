import 'package:drift/drift.dart';
import 'package:sqflite/sqflite.dart' show DatabaseException;

import 'package:bookmarkhub_android/data/db/database.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit_store.dart';

// ── 同步单元持久化仓库（只读写库，不碰网络/凭证）─────────────────────

class SqliteSyncUnitStore implements SyncUnitStore {
  SqliteSyncUnitStore(this.db);

  final AppDatabase db;
  static const String _versionKey = 'sync_units.version';
  int _version = 1;
  bool _versionLoaded = false;

  @override
  int get version => _version;

  Future<void> _ensureVersion() async {
    if (_versionLoaded) return;
    final SettingRow? row =
        await (db.select(db.settings)
              ..where((Settings t) => t.key.equals(_versionKey))
              ..limit(1))
            .getSingleOrNull();
    _version = int.tryParse(row?.value ?? '') ?? 1;
    _versionLoaded = true;
  }

  Future<void> _persistVersion() async {
    await db
        .into(db.settings)
        .insertOnConflictUpdate(
          SettingsCompanion(
            key: const Value<String>(_versionKey),
            value: Value<String>('$_version'),
          ),
        );
  }

  SyncUnit _fromRow(SyncUnitRow row) => SyncUnit(
    id: row.id,
    platform: SyncPlatform.values.firstWhere(
      (SyncPlatform value) => value.name == row.platform,
      orElse: () => SyncPlatform.bilibili,
    ),
    folderId: row.folderId,
    folderName: row.folderName,
    name: row.name,
    itemCount: row.itemCount,
    status: SyncUnitStatus.values.firstWhere(
      (SyncUnitStatus value) => value.name == row.status,
      orElse: () => SyncUnitStatus.normal,
    ),
  );

  @override
  Future<List<SyncUnit>> loadUnits() async {
    await _ensureVersion();
    final List<SyncUnitRow> rows =
        await (db.select(db.syncUnits)
              ..orderBy(<OrderClauseGenerator<SyncUnits>>[
                (SyncUnits t) => OrderingTerm.asc(t.createdAt),
              ]))
            .get();
    return rows.map(_fromRow).toList();
  }

  /// 把已经同步进库的收藏夹补登记为同步单元（显式维护动作，不在纯读接口里做）。
  @override
  Future<void> reconcileLibrary() async {
    await _ensureVersion();
    final List<QueryRow> rows = await db
        .customSelect(
          'SELECT platform, sourceFolderId AS folderId, '
          'MAX(sourceFolderName) AS folderName, COUNT(*) AS itemCount '
          'FROM items '
          "WHERE sourceFolderId IS NOT NULL AND sourceFolderId != '' "
          'GROUP BY platform, sourceFolderId',
        )
        .get();
    for (final QueryRow row in rows) {
      final String platform = row.read<String>('platform');
      final String folderId = row.read<String>('folderId');
      if (platform.isEmpty || folderId.isEmpty) continue;
      final DismissedSyncFolderRow? dismissed =
          await (db.select(db.dismissedSyncFolders)
                ..where(
                  (DismissedSyncFolders t) =>
                      t.platform.equals(platform) & t.folderId.equals(folderId),
                )
                ..limit(1))
              .getSingleOrNull();
      if (dismissed != null) continue;
      final SyncUnitRow? existing =
          await (db.select(db.syncUnits)
                ..where(
                  (SyncUnits t) =>
                      t.platform.equals(platform) & t.folderId.equals(folderId),
                )
                ..limit(1))
              .getSingleOrNull();
      if (existing != null) continue;
      final String folderName = (row.readNullable<String>('folderName') ?? '')
          .trim();
      final String name = folderName.isNotEmpty ? folderName : folderId;
      await db
          .into(db.syncUnits)
          .insert(
            SyncUnitsCompanion(
              id: Value<String>(
                'unit-auto-$platform-$folderId-'
                '${DateTime.now().microsecondsSinceEpoch}',
              ),
              platform: Value<String>(platform),
              folderId: Value<String>(folderId),
              folderName: Value<String>(
                folderName.isNotEmpty ? folderName : folderId,
              ),
              name: Value<String>(name),
              itemCount: Value<int>(row.readNullable<int>('itemCount') ?? 0),
              status: Value<String>(SyncUnitStatus.normal.name),
              createdAt: Value<String>(DateTime.now().toIso8601String()),
            ),
          );
    }
  }

  /// 按条目表真实来源回写同步单元条目数。
  @override
  Future<void> refreshCounts() async {
    final List<SyncUnitRow> units = await db.select(db.syncUnits).get();
    for (final SyncUnitRow unit in units) {
      final int count = await countFolderItems(unit.platform, unit.folderId);
      if (count == unit.itemCount) continue;
      await (db.update(db.syncUnits)
            ..where((SyncUnits t) => t.id.equals(unit.id)))
          .write(SyncUnitsCompanion(itemCount: Value<int>(count)));
    }
  }

  @override
  Future<int> countFolderItems(String platform, String folderId) async {
    final Expression<int> countExpr = db.items.id.count();
    final TypedResult row =
        await (db.selectOnly(db.items)
              ..addColumns(<Expression<Object>>[countExpr])
              ..where(
                db.items.platform.equals(platform) &
                    db.items.sourceFolderId.equals(folderId),
              ))
            .getSingle();
    return row.read(countExpr) ?? 0;
  }

  @override
  Future<SyncUnit?> findUnit(String id) async {
    await _ensureVersion();
    final SyncUnitRow? row =
        await (db.select(db.syncUnits)
              ..where((SyncUnits t) => t.id.equals(id))
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : _fromRow(row);
  }

  @override
  Future<void> markSyncStatus(
    String unitId,
    SyncUnitStatus status, {
    int? itemCount,
  }) async {
    await (db.update(
      db.syncUnits,
    )..where((SyncUnits t) => t.id.equals(unitId))).write(
      SyncUnitsCompanion(
        status: Value<String>(status.name),
        itemCount: itemCount == null
            ? const Value<int>.absent()
            : Value<int>(itemCount),
      ),
    );
  }

  @override
  Future<SaveUnitsResult> saveUnits(
    List<UnitDraft> drafts, {
    required int expectedVersion,
  }) async {
    await _ensureVersion();
    if (expectedVersion != _version) {
      return const SaveUnitsResult.lockChanged();
    }
    for (final UnitDraft draft in drafts) {
      if (!draft.platform.selectable) {
        return SaveUnitsResult.unavailable(draft.platform);
      }
    }
    final List<UniqueConflict> conflicts = <UniqueConflict>[];
    for (final UnitDraft draft in drafts) {
      final SyncUnitRow? row =
          await (db.select(db.syncUnits)
                ..where(
                  (SyncUnits t) =>
                      t.platform.equals(draft.platform.name) &
                      t.folderId.equals(draft.folderId),
                )
                ..limit(1))
              .getSingleOrNull();
      if (row != null) {
        conflicts.add(
          UniqueConflict(folderName: draft.folderName, unitName: row.name),
        );
      }
    }
    if (conflicts.isNotEmpty) {
      return SaveUnitsResult.conflicts(conflicts);
    }
    final List<SyncUnit> created = <SyncUnit>[];
    try {
      await db.transaction(() async {
        for (final UnitDraft draft in drafts) {
          final String id =
              'unit-${DateTime.now().microsecondsSinceEpoch}-${created.length}';
          final SyncUnit unit = SyncUnit(
            id: id,
            platform: draft.platform,
            folderId: draft.folderId,
            folderName: draft.folderName,
            name: draft.name,
          );
          await (db.delete(db.dismissedSyncFolders)..where(
                (DismissedSyncFolders t) =>
                    t.platform.equals(draft.platform.name) &
                    t.folderId.equals(draft.folderId),
              ))
              .go();
          await db
              .into(db.syncUnits)
              .insert(
                SyncUnitsCompanion(
                  id: Value<String>(id),
                  platform: Value<String>(draft.platform.name),
                  folderId: Value<String>(draft.folderId),
                  folderName: Value<String>(draft.folderName),
                  name: Value<String>(draft.name),
                  itemCount: const Value<int>(0),
                  status: Value<String>(SyncUnitStatus.normal.name),
                  createdAt: Value<String>(DateTime.now().toIso8601String()),
                ),
              );
          created.add(unit);
        }
        _version++;
        await _persistVersion();
      });
    } on DatabaseException {
      return SaveUnitsResult.conflicts(<UniqueConflict>[
        for (final UnitDraft draft in drafts)
          UniqueConflict(folderName: draft.folderName, unitName: ''),
      ]);
    }
    return SaveUnitsResult.saved(created);
  }

  @override
  Future<void> deleteUnit(String unitId) async {
    await _ensureVersion();
    final SyncUnitRow? row =
        await (db.select(db.syncUnits)
              ..where((SyncUnits t) => t.id.equals(unitId))
              ..limit(1))
            .getSingleOrNull();
    if (row != null) {
      await db
          .into(db.dismissedSyncFolders)
          .insert(
            DismissedSyncFoldersCompanion(
              platform: Value<String>(row.platform),
              folderId: Value<String>(row.folderId),
            ),
            mode: InsertMode.insertOrIgnore,
          );
    }
    await (db.delete(
      db.syncUnits,
    )..where((SyncUnits t) => t.id.equals(unitId))).go();
    _version++;
    await _persistVersion();
  }

  @override
  Future<SyncUnit> renameUnit(String unitId, String name) async {
    await _ensureVersion();
    await (db.update(db.syncUnits)..where((SyncUnits t) => t.id.equals(unitId)))
        .write(SyncUnitsCompanion(name: Value<String>(name)));
    _version++;
    await _persistVersion();
    final SyncUnitRow row =
        await (db.select(db.syncUnits)
              ..where((SyncUnits t) => t.id.equals(unitId))
              ..limit(1))
            .getSingle();
    return _fromRow(row);
  }
}
