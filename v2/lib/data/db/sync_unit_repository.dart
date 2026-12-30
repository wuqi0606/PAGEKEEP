import 'package:drift/drift.dart';
import 'package:sqflite/sqflite.dart' show DatabaseException;

import 'package:bookmarkhub_android/data/platform/adapters.dart';
import 'package:bookmarkhub_android/core/http_transport.dart';
import 'package:bookmarkhub_android/domain/sync/sync_pipeline.dart';
import 'package:bookmarkhub_android/sync_units.dart';
import 'package:bookmarkhub_android/data/db/database.dart';
import 'package:bookmarkhub_android/data/db/sync_item_store.dart';
import 'package:bookmarkhub_android/domain/auth/credential_store.dart';

// ── 同步单元仓库 ───────────────────────────────────────────────────

class SqliteSyncUnitRepository implements SyncUnitRepository {
  SqliteSyncUnitRepository(
    this.db, {
    CredentialStore? credentials,
    PlatformAdapterProvider? adapterProvider,
    HttpTransport? transport,
  })  : _credentials = credentials,
        _adapterProvider = adapterProvider,
        _transport = transport ?? const RealHttpTransport();

  final AppDatabase db;
  final CredentialStore? _credentials;
  final PlatformAdapterProvider? _adapterProvider;
  final HttpTransport _transport;
  int _version = 1;

  @override
  int get version => _version;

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
    await _registerSyncedFolders();
    await _refreshUnitCounts();
    final List<SyncUnitRow> rows = await (db.select(db.syncUnits)
          ..orderBy(<OrderClauseGenerator<SyncUnits>>[
            (SyncUnits t) => OrderingTerm.asc(t.createdAt),
          ]))
        .get();
    return rows.map(_fromRow).toList();
  }

  /// 把已经同步进库的收藏夹补登记为同步单元。
  ///
  /// 登录后收藏箱会自动同步全部收藏夹，但此前不会在同步单元表留痕，
  /// 导致条目详情与同步单元页都看不到真实来源。这里按条目里的
  /// `platform + sourceFolderId` 补建单元（已有则跳过），后续同步、
  /// 条目数与详情展示都以此为同一份事实。
  Future<void> _registerSyncedFolders() async {
    final List<QueryRow> rows = await db.customSelect(
      'SELECT platform, sourceFolderId AS folderId, '
      'MAX(sourceFolderName) AS folderName, COUNT(*) AS itemCount '
      'FROM items '
      "WHERE sourceFolderId IS NOT NULL AND sourceFolderId != '' "
      'GROUP BY platform, sourceFolderId',
    ).get();
    for (final QueryRow row in rows) {
      final String platform = row.read<String>('platform');
      final String folderId = row.read<String>('folderId');
      if (platform.isEmpty || folderId.isEmpty) continue;
      final DismissedSyncFolderRow? dismissed =
          await (db.select(db.dismissedSyncFolders)
                ..where((DismissedSyncFolders t) =>
                    t.platform.equals(platform) &
                    t.folderId.equals(folderId))
                ..limit(1))
              .getSingleOrNull();
      if (dismissed != null) continue;
      final SyncUnitRow? existing = await (db.select(db.syncUnits)
            ..where((SyncUnits t) =>
                t.platform.equals(platform) & t.folderId.equals(folderId))
            ..limit(1))
          .getSingleOrNull();
      if (existing != null) continue;
      final String folderName =
          (row.readNullable<String>('folderName') ?? '').trim();
      final String name = folderName.isNotEmpty ? folderName : folderId;
      await db.into(db.syncUnits).insert(
            SyncUnitsCompanion(
              id: Value<String>('unit-auto-$platform-$folderId-'
                  '${DateTime.now().microsecondsSinceEpoch}'),
              platform: Value<String>(platform),
              folderId: Value<String>(folderId),
              folderName: Value<String>(
                  folderName.isNotEmpty ? folderName : folderId),
              name: Value<String>(name),
              itemCount:
                  Value<int>(row.readNullable<int>('itemCount') ?? 0),
              status: Value<String>(SyncUnitStatus.normal.name),
              createdAt: Value<String>(DateTime.now().toIso8601String()),
            ),
          );
    }
  }

  /// 按条目表里的真实来源夹回写每个同步单元的条目数。
  Future<void> _refreshUnitCounts() async {
    final List<SyncUnitRow> units = await db.select(db.syncUnits).get();
    for (final SyncUnitRow unit in units) {
      final int count = await _countFolderItems(unit.platform, unit.folderId);
      if (count == unit.itemCount) continue;
      await (db.update(db.syncUnits)
            ..where((SyncUnits t) => t.id.equals(unit.id)))
          .write(SyncUnitsCompanion(itemCount: Value<int>(count)));
    }
  }

  Future<int> _countFolderItems(String platform, String folderId) async {
    final Expression<int> countExpr = db.items.id.count();
    final TypedResult row = await (db.selectOnly(db.items)
          ..addColumns(<Expression<Object>>[countExpr])
          ..where(db.items.platform.equals(platform) &
              db.items.sourceFolderId.equals(folderId)))
        .getSingle();
    return row.read(countExpr) ?? 0;
  }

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
      final SyncUnitRow? row = await (db.select(db.syncUnits)
            ..where((SyncUnits t) =>
                t.platform.equals(draft.platform.name) &
                t.folderId.equals(draft.folderId))
            ..limit(1))
          .getSingleOrNull();
      if (row != null) {
        conflicts.add(UniqueConflict(
          folderName: draft.folderName,
          unitName: row.name,
        ));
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
          await (db.delete(db.dismissedSyncFolders)
                ..where((DismissedSyncFolders t) =>
                    t.platform.equals(draft.platform.name) &
                    t.folderId.equals(draft.folderId)))
              .go();
          await db.into(db.syncUnits).insert(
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
      });
    } on DatabaseException {
      // 数据库唯一索引兜底（并发下 query 检查可能漏，靠 UNIQUE 兜住）。
      return SaveUnitsResult.conflicts(<UniqueConflict>[
        for (final UnitDraft draft in drafts)
          UniqueConflict(folderName: draft.folderName, unitName: ''),
      ]);
    }
    _version++;
    return SaveUnitsResult.saved(created);
  }

  @override
  Future<void> deleteUnit(String unitId) async {
    final SyncUnitRow? row = await (db.select(db.syncUnits)
          ..where((SyncUnits t) => t.id.equals(unitId))
          ..limit(1))
        .getSingleOrNull();
    if (row != null) {
      // 用户删掉的收藏夹来源不再自动补回，避免下次刷新又冒出来。
      await db.into(db.dismissedSyncFolders).insert(
            DismissedSyncFoldersCompanion(
              platform: Value<String>(row.platform),
              folderId: Value<String>(row.folderId),
            ),
            mode: InsertMode.insertOrIgnore,
          );
    }
    await (db.delete(db.syncUnits)..where((SyncUnits t) => t.id.equals(unitId)))
        .go();
    _version++;
  }

  @override
  Future<SyncUnit> renameUnit(String unitId, String name) async {
    await (db.update(db.syncUnits)
          ..where((SyncUnits t) => t.id.equals(unitId)))
        .write(SyncUnitsCompanion(name: Value<String>(name)));
    _version++;
    final SyncUnitRow row = await (db.select(db.syncUnits)
          ..where((SyncUnits t) => t.id.equals(unitId))
          ..limit(1))
        .getSingle();
    return _fromRow(row);
  }

  @override
  Future<SyncUnit> syncUnit(SyncUnit unit) async {
    await (db.update(db.syncUnits)
          ..where((SyncUnits t) => t.id.equals(unit.id)))
        .write(SyncUnitsCompanion(
      status: Value<String>(SyncUnitStatus.syncing.name),
    ));
    bool failed = false;
    try {
      final String? cookie = await _credentials?.loadCookie(unit.platform.name);
      if (cookie == null || cookie.isEmpty) {
        failed = true;
      } else {
        final PlatformAdapter? adapter = _provider(unit.platform, cookie);
        if (adapter == null) {
          failed = true;
        } else {
          final SyncPipeline pipeline =
              SyncPipeline(store: SqliteSyncItemStore(db));
          final SyncBatch batch = await pipeline.run(
            sources: <SyncSource>[
              SyncSource(
                adapter: adapter,
                folder: RemoteFolder(
                  id: unit.folderId,
                  name: unit.folderName,
                ),
              ),
            ],
            accountId: unit.platform.name,
          );
          failed = batch.status != BatchStatus.succeeded;
        }
      }
    } catch (_) {
      failed = true;
    }
    final int count = await _countFolderItems(
      unit.platform.name,
      unit.folderId,
    );
    await (db.update(db.syncUnits)
          ..where((SyncUnits t) => t.id.equals(unit.id)))
        .write(
      SyncUnitsCompanion(
        status: Value<String>(
            failed ? SyncUnitStatus.failed.name : SyncUnitStatus.normal.name),
        itemCount: Value<int>(count),
      ),
    );
    final SyncUnitRow? row = await (db.select(db.syncUnits)
          ..where((SyncUnits t) => t.id.equals(unit.id))
          ..limit(1))
        .getSingleOrNull();
    return row == null
        ? unit.copyWith(status: SyncUnitStatus.failed)
        : _fromRow(row);
  }
}
