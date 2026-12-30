import 'dart:async';
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:bookmarkhub_android/ui/theme/app_theme.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_unit_strings.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit_repository.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_units_page.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_unit_ui.dart';

enum _NewUnitStep { platform, folders, select, name }

class NewSyncUnitDialog extends StatefulWidget {
  const NewSyncUnitDialog({
    super.key,
    required this.repository,
    this.isAndroid,
  });

  final SyncUnitRepository repository;

  /// 当前是否安卓端：小红书的说明文案**按端取**（#195 §4.1）。
  final bool? isAndroid;

  @override
  State<NewSyncUnitDialog> createState() => _NewSyncUnitDialogState();
}

class _NewSyncUnitDialogState extends State<NewSyncUnitDialog> {
  final TextEditingController _nameController = TextEditingController();

  late int _expectedVersion = widget.repository.version;
  _NewUnitStep _step = _NewUnitStep.platform;
  SyncPlatform? _platform;
  bool _loadingFolders = false;
  FolderLoadFailure? _folderFailure;
  List<PlatformFolder> _folders = <PlatformFolder>[];
  Set<String> _selected = <String>{};
  bool _saving = false;

  /// 保存前被拦下的平台（页顶横幅，#202 §4）。
  SyncPlatform? _blockedPlatform;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _choosePlatform(SyncPlatform platform) async {
    if (!platform.selectable) {
      // 不可用档：点开说明卡（#202 §3）。不进收藏夹步骤、**不发任何请求**。
      await _showTierCard(platform);
      return;
    }
    setState(() {
      _platform = platform;
      _step = _NewUnitStep.folders;
      _loadingFolders = true;
      _folderFailure = null;
      _folders = <PlatformFolder>[];
      _selected = <String>{};
    });
    final FolderLoadResult result =
        await widget.repository.loadFolders(platform);
    if (!mounted) return;
    setState(() {
      _loadingFolders = false;
      if (result.failure != null) {
        _folderFailure = result.failure;
        return;
      }
      final List<PlatformFolder> folders =
          result.folders ?? const <PlatformFolder>[];
      if (folders.isEmpty) {
        _folderFailure = FolderLoadFailure.noFolders;
        return;
      }
      _folders = folders;
      _step = _NewUnitStep.select;
    });
  }

  /// 不可用档的说明卡（#202 §3.1：标题 + 原因 + 可点的下一步 + 关闭）。
  Future<void> _showTierCard(SyncPlatform platform) async {
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(tierCardTitle
            .replaceAll('{platform}', platform.label)
            .replaceAll('{condition}', platform.tierCondition)),
        content: Text(
          platform.tierExplanationOn(
            isAndroid: widget.isAndroid ?? Platform.isAndroid,
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(tierActionGuide),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(tierActionDismiss),
          ),
        ],
      ),
    );
  }

  void _toggleFolder(PlatformFolder folder) {
    setState(() {
      if (_selected.contains(folder.id)) {
        _selected.remove(folder.id);
      } else {
        _selected.add(folder.id);
      }
    });
  }

  void _toggleAll() {
    setState(() {
      if (_selected.length == _folders.length) {
        _selected = <String>{};
      } else {
        _selected = _folders.map((PlatformFolder f) => f.id).toSet();
      }
    });
  }

  List<PlatformFolder> get _selectedFolders =>
      _folders.where((PlatformFolder f) => _selected.contains(f.id)).toList();

  Future<void> _next() async {
    final List<PlatformFolder> selected = _selectedFolders;
    if (selected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(unitPickOne)),
      );
      return;
    }
    if (selected.length == 1) {
      _nameController.text = selected.first.name;
      setState(() => _step = _NewUnitStep.name);
      return;
    }
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(unitBatchTitle(selected.length)),
        content: Text(unitBatchBody(
          selected.map((PlatformFolder f) => f.name).toList(),
        )),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(unitBatchBack),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(unitBatchConfirm),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _save(_draftsFor(selected));
    }
  }

  List<UnitDraft> _draftsFor(List<PlatformFolder> folders) {
    final SyncPlatform platform = _platform!;
    final String singleName = _nameController.text.trim();
    return folders
        .map((PlatformFolder folder) => UnitDraft(
              platform: platform,
              folderId: folder.id,
              folderName: folder.name,
              name: folders.length == 1 ? singleName : folder.name,
            ))
        .toList();
  }

  Future<void> _save(List<UnitDraft> drafts) async {
    if (_saving) return;
    // 保存前拦截（#202 §4）：不可用档一律**不创建单元**，页顶横幅说明原因。
    final List<SyncPlatform> blocked = drafts
        .map((UnitDraft draft) => draft.platform)
        .where((SyncPlatform platform) => !platform.selectable)
        .toSet()
        .toList();
    if (blocked.isNotEmpty) {
      setState(() => _blockedPlatform = blocked.first);
      return;
    }
    setState(() => _saving = true);
    final SaveUnitsResult result = await widget.repository
        .saveUnits(drafts, expectedVersion: _expectedVersion);
    if (!mounted) return;
    setState(() => _saving = false);
    if (result.unavailablePlatform != null) {
      // 仓库侧也兜了一道（不可用档不建单元）。
      setState(() => _blockedPlatform = result.unavailablePlatform);
      return;
    }
    if (result.lockChanged) {
      await _showLockConflict(drafts);
      return;
    }
    if (result.conflicts.isNotEmpty) {
      await _showUniqueConflict(result.conflicts);
      return;
    }
    Navigator.of(context).pop(result.units);
  }

  Future<void> _showUniqueConflict(List<UniqueConflict> conflicts) async {
    final UniqueConflict first = conflicts.first;
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text(unitBindTaken),
        content: Text(
          conflicts.length == 1
              ? unitBindBody(first.folderName, first.unitName)
              : '${unitBindBody(first.folderName, first.unitName)}\n'
                  '${unitBoundSummary(conflicts.length)}',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(unitBindKnow),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).pop();
            },
            child: const Text(unitBindGo),
          ),
        ],
      ),
    );
  }

  Future<void> _showLockConflict(List<UnitDraft> drafts) async {
    final bool? retry = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text(unitLockTitle),
        content: Text(unitLockBody('有变动')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(unitLockCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(unitLockRetry),
          ),
        ],
      ),
    );
    if (retry == true && mounted) {
      _expectedVersion = widget.repository.version;
      await _save(drafts);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(unitEmptyCta),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _buildStepIndicator(context),
              _buildBlockedBanner(),
              _buildPlatformStep(),
              _buildFoldersStep(),
              _buildSelectStep(),
              _buildNameStep(),
            ],
          ),
        ),
      ),
      actions: _buildActions(),
    );
  }

  List<Widget> _buildActions() {
    if (_step == _NewUnitStep.platform) {
      return <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(btnCancel),
        ),
      ];
    }
    if (_step == _NewUnitStep.folders) {
      return <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(btnCancel),
        ),
        TextButton(
          onPressed: () => setState(() => _step = _NewUnitStep.platform),
          child: const Text(btnBack),
        ),
      ];
    }
    if (_step == _NewUnitStep.select) {
      return <Widget>[
        TextButton(
          onPressed: () => setState(() => _step = _NewUnitStep.platform),
          child: const Text(btnBack),
        ),
        FilledButton(
          onPressed: _next,
          child: const Text(btnNext),
        ),
      ];
    }
    final bool nameValid = _nameController.text.trim().isNotEmpty &&
        _nameController.text.trim().length <= 24;
    return <Widget>[
      TextButton(
        onPressed: () => setState(() => _step = _NewUnitStep.select),
        child: const Text(btnBack),
      ),
      FilledButton(
        onPressed: _saving || !nameValid
            ? null
            : () => _save(_draftsFor(_selectedFolders)),
        child: _saving
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text(unitRenameSave),
      ),
    ];
  }

  /// 四步进度条：已完成/当前步骤用主色，未到步骤用线色。
  Widget _buildStepIndicator(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    final int current = _step.index;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s3),
      child: Row(
        children: List<Widget>.generate(_NewUnitStep.values.length, (int i) {
          return Expanded(
            child: Container(
              height: 4,
              margin: EdgeInsets.only(right: i == _NewUnitStep.values.length - 1 ? 0 : 4),
              decoration: BoxDecoration(
                color: i <= current ? p.primary : p.line,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildBlockedBanner() {
    final SyncPlatform? blocked = _blockedPlatform;
    if (blocked == null) return const SizedBox.shrink();
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey<String>('tier-blocked-banner'),
      margin: const EdgeInsets.only(bottom: AppSpacing.s3),
      padding: const EdgeInsets.all(AppSpacing.s3),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border(left: BorderSide(color: scheme.tertiary, width: 4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(
              tierBlockedBatch
                  .replaceAll('{n}', '1')
                  .replaceAll('{list}', blocked.label),
              style: TextStyle(color: scheme.onTertiaryContainer),
            ),
          ),
          IconButton(
            tooltip: btnClose,
            icon: const Icon(Icons.close),
            onPressed: () => setState(() => _blockedPlatform = null),
          ),
        ],
      ),
    );
  }

  Widget _buildPlatformStep() {
    if (_step != _NewUnitStep.platform) return const SizedBox.shrink();
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: SyncPlatform.values.map((SyncPlatform platform) {
        final bool enabled = platform.selectable;
        return ListTile(
          contentPadding: EdgeInsets.zero,
          // 不可用档仍可点：点了弹说明卡（#202 §3.1「点它会看到说明卡」）。
          enabled: true,
          title: Text(
            platform.label,
            // 灰显（#195 §4.1）：不可用档标题用弱化色。
            style: enabled ? null : TextStyle(color: scheme.onSurfaceVariant),
          ),
          trailing: enabled ? null : TierBadge(platform.tierBadge),
          onTap: () => _choosePlatform(platform),
        );
      }).toList(),
    );
  }

  Widget _buildFoldersStep() {
    if (_step != _NewUnitStep.folders) return const SizedBox.shrink();
    if (_loadingFolders) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.s6),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final FolderLoadFailure? failure = _folderFailure;
    if (failure == null) return const SizedBox.shrink();
    final SyncPlatform platform = _platform!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(folderFailureMessage(platform, failure)),
        const SizedBox(height: AppSpacing.s3),
        if (failure == FolderLoadFailure.network)
          TextButton(
            onPressed: () => _choosePlatform(platform),
            child: const Text(btnRetryFolders),
          ),
        if (failure == FolderLoadFailure.loginExpired)
          TextButton(
            onPressed: () => _choosePlatform(platform),
            child: const Text(btnRelogin),
          ),
        // 平台限流：等待，不提供「立刻重试」按钮。
        // 收藏夹为空：中性提示，换平台（返回上一步即可）。
      ],
    );
  }

  Widget _buildSelectStep() {
    if (_step != _NewUnitStep.select) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _selected.length == _folders.length,
          onChanged: (bool? _) => _toggleAll(),
          title: const Text(btnSelectAll),
        ),
        for (final PlatformFolder folder in _folders)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _selected.contains(folder.id),
            onChanged: (bool? _) => _toggleFolder(folder),
            title: Text(folder.name),
            subtitle: folder.count > 0
                ? Text(syncCountItems.replaceAll('{count}', '${folder.count}'))
                : null,
          ),
      ],
    );
  }

  Widget _buildNameStep() {
    if (_step != _NewUnitStep.name) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        TextField(
          controller: _nameController,
          autofocus: true,
          maxLength: 24,
          decoration: const InputDecoration(labelText: '单元名称'),
          onChanged: (String _) => setState(() {}),
        ),
      ],
    );
  }
}
