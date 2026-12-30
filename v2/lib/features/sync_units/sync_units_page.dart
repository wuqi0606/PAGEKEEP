import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:bookmarkhub_android/api.dart';
import 'package:bookmarkhub_android/ui/theme/app_theme.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/widgets/cmp.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_unit_strings.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_unit_models.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_unit_repository.dart';
import 'package:bookmarkhub_android/features/sync_units/new_sync_unit_dialog.dart';
import 'package:bookmarkhub_android/domain/auth/credential_store.dart';

// ── 同步单元页 ─────────────────────────────────────────────────────

class SyncUnitsPage extends StatefulWidget {
  const SyncUnitsPage({
    super.key,
    required this.client,
    this.repository,
    this.credentials,
    this.adapterProvider,
    this.isAndroid,
    this.refreshSignal,
  });

  final ApiClient client;

  /// 切到本页时由外壳递增，页面收到信号后重新读库里的单元与条目数。
  final ValueNotifier<int>? refreshSignal;

  /// 测试可注入；默认走内存仓库（收藏夹按 #192 的适配器拉）。
  final SyncUnitRepository? repository;

  /// 应用自己的凭证存储（默认仓库用它读各平台的 Cookie）。
  final CredentialStore? credentials;

  /// 适配器提供方（测试注入假适配器，不打真人账号）。
  final PlatformAdapterProvider? adapterProvider;

  /// 当前是否安卓端：小红书的说明文案**按端取**（#195 §4.1）。
  /// 不填按运行平台判定；测试可注入。
  final bool? isAndroid;

  @override
  State<SyncUnitsPage> createState() => _SyncUnitsPageState();
}

class _SyncUnitsPageState extends State<SyncUnitsPage> {
  late final SyncUnitRepository _repository = widget.repository ??
      InMemorySyncUnitRepository(
        credentials: widget.credentials,
        adapterProvider: widget.adapterProvider,
      );

  List<SyncUnit> _units = <SyncUnit>[];
  bool _loading = true;
  final Set<String> _syncingIds = <String>{};
  int _batchTotal = 0;
  int _batchDone = 0;

  @override
  void initState() {
    super.initState();
    widget.refreshSignal?.addListener(_onRefreshSignal);
    _reload();
  }

  @override
  void dispose() {
    widget.refreshSignal?.removeListener(_onRefreshSignal);
    super.dispose();
  }

  void _onRefreshSignal() {
    if (!mounted) return;
    _reload();
  }

  Future<void> _reload() async {
    final List<SyncUnit> units = await _repository.loadUnits();
    if (!mounted) return;
    setState(() {
      _units = units;
      _loading = false;
    });
  }

  Future<void> _openNewUnitDialog() async {
    final List<SyncUnit>? created = await showDialog<List<SyncUnit>>(
      context: context,
      builder: (BuildContext context) => NewSyncUnitDialog(
        repository: _repository,
        isAndroid: widget.isAndroid,
      ),
    );
    if (created == null || created.isEmpty || !mounted) return;
    // 先把新行显示出来再逐个跑真实同步，让进度可见。
    setState(() {
      _batchTotal = created.length;
      _batchDone = 0;
    });
    await _reload();
    for (final SyncUnit unit in created) {
      if (!mounted) return;
      await _syncOne(unit);
      if (!mounted) return;
      setState(() => _batchDone++);
    }
    if (!mounted) return;
    setState(() {
      _batchTotal = 0;
      _batchDone = 0;
    });
    await _reload();
  }

  Future<void> _syncOne(SyncUnit unit) async {
    if (_syncingIds.contains(unit.id)) return;
    setState(() {
      _syncingIds.add(unit.id);
      _replaceUnit(unit.copyWith(status: SyncUnitStatus.syncing));
    });
    try {
      final SyncUnit updated = await _repository.syncUnit(unit);
      if (!mounted) return;
      setState(() => _replaceUnit(updated));
    } catch (_) {
      if (!mounted) return;
      setState(() => _replaceUnit(unit.copyWith(status: SyncUnitStatus.failed)));
    } finally {
      if (mounted) {
        setState(() => _syncingIds.remove(unit.id));
      }
    }
  }

  void _replaceUnit(SyncUnit unit) {
    final int index = _units.indexWhere((SyncUnit item) => item.id == unit.id);
    if (index >= 0) _units[index] = unit;
  }

  Future<void> _rename(SyncUnit unit) async {
    final TextEditingController controller =
        TextEditingController(text: unit.name);
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text(unitRenameTitle),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: '单元名称'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(unitDelCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text(unitRenameSave),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty || !mounted) return;
    await _repository.renameUnit(unit.id, name);
    await _reload();
  }

  Future<void> _delete(SyncUnit unit) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text(unitDelTitle),
        content: Text(unitDelBody(
          unit.name,
          unit.platform.label,
          unit.folderName,
          unit.itemCount,
        )),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(unitDelCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(unitDelConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _repository.deleteUnit(unit.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(unitDelDone(unit.itemCount))),
    );
    await _reload();
  }

@override
  Widget build(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    final Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_units.isEmpty) {
      body = CmpEmptyState(
        icon: Icons.repeat_rounded,
        title: unitEmptyTitle,
        primary: FilledButton(
          onPressed: _openNewUnitDialog,
          child: const Text(unitEmptyCta),
        ),
      );
    } else {
      body = ListView.separated(
        padding: const EdgeInsets.only(bottom: AppSpacing.s6),
        itemCount: _units.length,
        separatorBuilder: (BuildContext context, int index) =>
            const SizedBox(height: AppSpacing.s2),
        itemBuilder: (BuildContext context, int index) {
          final SyncUnit unit = _units[index];
          final bool syncing = _syncingIds.contains(unit.id);
          final bool failed =
              !syncing && unit.status == SyncUnitStatus.failed;
          return CmpSurface(
            padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
            child: Row(
              children: <Widget>[
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: CmpPlatformBadge.colorOf(
                            unit.platform.label,
                            Theme.of(context).brightness == Brightness.dark)
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadius.xl),
                  ),
                  child: Icon(
                    Icons.folder_rounded,
                    size: 20,
                    color: CmpPlatformBadge.colorOf(
                        unit.platform.label,
                        Theme.of(context).brightness == Brightness.dark),
                  ),
                ),
                const SizedBox(width: AppSpacing.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              unit.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: AppTextSize.body,
                                fontWeight: FontWeight.w600,
                                color: p.text,
                              ),
                            ),
                          ),
                          if (syncing) ...<Widget>[
                            const SizedBox(width: 8),
                            const CmpStatusChip(
                              label: statusSyncingNow,
                              tone: CmpTone.info,
                            ),
                          ] else if (failed) ...<Widget>[
                            const SizedBox(width: 8),
                            const CmpStatusChip(
                              label: unitStatusFailed,
                              tone: CmpTone.danger,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        unit.rowSubtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: AppTextSize.sm, color: p.muted),
                      ),
                      if (syncing) ...<Widget>[
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          child: const LinearProgressIndicator(minHeight: 3),
                        ),
                      ],
                    ],
                  ),
                ),
                if (syncing)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else
                  IconButton(
                    key: ValueKey<String>('sync-unit-${unit.id}'),
                    tooltip: unitSyncAction,
                    icon: Icon(
                      failed ? Icons.sync_problem_rounded : Icons.sync_rounded,
                      size: 19,
                    ),
                    onPressed: () => _syncOne(unit),
                  ),
                IconButton(
                  tooltip: btnEdit,
                  icon: const Icon(Icons.edit, size: 19),
                  onPressed: syncing ? null : () => _rename(unit),
                ),
                IconButton(
                  tooltip: btnDelete,
                  icon: const Icon(Icons.delete, size: 19),
                  onPressed: syncing ? null : () => _delete(unit),
                ),
              ],
            ),
          );
        },
      );
    }
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CmpPageBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              CmpPageHeader(
                title: navSyncUnits,
                actions: <Widget>[
                  FilledButton.icon(
                    key: const ValueKey<String>('new-sync-unit-button'),
                    onPressed: _openNewUnitDialog,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text(unitNewActionLabel),
                  ),
                ],
              ),
              if (_batchTotal > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.s3),
                  child: CmpSurface(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    borderColor: p.info.withValues(alpha: 0.25),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Icon(Icons.sync_rounded, size: 16, color: p.info),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                unitSyncProgressText(_batchDone, _batchTotal),
                                style: TextStyle(
                                  fontSize: AppTextSize.sm,
                                  fontWeight: FontWeight.w600,
                                  color: p.info,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          child: LinearProgressIndicator(
                            value: _batchTotal == 0
                                ? null
                                : _batchDone / _batchTotal,
                            minHeight: 4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }
}

/// 档位角标（#202 §2：列表行右侧角标）。
class TierBadge extends StatelessWidget {
  const TierBadge(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return CmpStatusChip(label: text, tone: CmpTone.neutral);
  }
}
