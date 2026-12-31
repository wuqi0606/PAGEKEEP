import 'package:fluent_ui/fluent_ui.dart' as f;
import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_common.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_unit_strings.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit_repository.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_unit_ui.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_icons.dart';

// ── 同步单元页 ─────────────────────────────────────────────────────

class SyncUnitsPage extends StatefulWidget {
  const SyncUnitsPage({
    super.key,
    required this.repository,
    this.isAndroid,
    this.refreshSignal,
  });

  /// 切到本页时由外壳递增，页面收到信号后重新读库里的单元与条目数。
  final ValueNotifier<int>? refreshSignal;

  /// 同步单元应用服务（组合根注入）；页面不再自行构造内存仓库兜底。
  final SyncUnitRepository repository;

  /// 当前是否安卓端：小红书的说明文案**按端取**（#195 §4.1）。
  /// 不填按运行平台判定；测试可注入。
  final bool? isAndroid;

  @override
  State<SyncUnitsPage> createState() => _SyncUnitsPageState();
}

class _SyncUnitsPageState extends State<SyncUnitsPage> {
  SyncUnitRepository get _repository => widget.repository;

  List<SyncUnit> _units = <SyncUnit>[];
  bool _loading = true;
  final Set<String> _syncingIds = <String>{};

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
      setState(
        () => _replaceUnit(unit.copyWith(status: SyncUnitStatus.failed)),
      );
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

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    final Widget body;
    if (_loading) {
      body = const Center(child: ProgressRing());
    } else if (_units.isEmpty) {
      body = const V2EmptyState(
        icon: V2Icons.repeatAll,
        title: unitEmptyTitle,
        description: unitEmptyDesc,
      );
    } else {
      body = ListView.separated(
        padding: const EdgeInsets.only(bottom: AppSpacing.s6),
        itemCount: _units.length,
        separatorBuilder: (BuildContext context, int index) =>
            const SizedBox(height: 12),
        itemBuilder: (BuildContext context, int index) {
          final SyncUnit unit = _units[index];
          final bool syncing = _syncingIds.contains(unit.id);
          final bool failed = !syncing && unit.status == SyncUnitStatus.failed;
          final String platformKey = unit.platform.name;
          final String platformLabel = unit.platform.label;
          return V2Card(
            key: ValueKey<String>('sync-unit-card-${unit.id}'),
            padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
            child: Row(
              children: <Widget>[
                V2PlatformBadge(
                  platformKey: platformKey,
                  platform: platformLabel,
                  size: 38,
                ),
                const SizedBox(width: 14),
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
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: p.text,
                              ),
                            ),
                          ),
                          if (syncing) ...<Widget>[
                            const SizedBox(width: 8),
                            V2Pill(
                              label: statusSyncingNow,
                              color: p.info,
                              background: p.infoSoft,
                              icon: V2Icons.sync,
                            ),
                          ] else if (failed) ...<Widget>[
                            const SizedBox(width: 8),
                            V2Pill(
                              label: unitStatusFailed,
                              color: p.danger,
                              background: p.dangerSoft,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        unit.rowSubtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: p.muted),
                      ),
                      if (syncing) ...<Widget>[
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: ProgressBar(
                            strokeWidth: 4,
                            activeColor: p.primary,
                            backgroundColor: p.primarySoft,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (syncing)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: ProgressRing(strokeWidth: 2),
                    ),
                  )
                else
                  f.IconButton(
                    key: ValueKey<String>('sync-unit-${unit.id}'),
                    onPressed: () => _syncOne(unit),
                    icon: Icon(
                      failed ? V2Icons.syncError : V2Icons.sync,
                      size: 16,
                      color: failed ? p.danger : p.primary,
                    ),
                  ),
              ],
            ),
          );
        },
      );
    }
    return ensureFluentTheme(
      context,
      V2Scaffold(
        backgroundColor: p.bg,
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  8,
                  20,
                  MediaQuery.of(context).size.width < 900 ? 88 : 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const V2PageHeader(title: navSyncUnits),
                    Expanded(child: body),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
