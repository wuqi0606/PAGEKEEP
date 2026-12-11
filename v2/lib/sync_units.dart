import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'models.dart';

// ── 文案（逐字照 #145《同步单元业务口径与失败文案》）────────────────

const String unitEmptyTitle = '还没有同步单元';
const String unitEmptyCta = '新建同步单元';
const String unitPickOne = '先选一个收藏夹';
const String unitBatchConfirm = '确认创建';
const String unitBatchBack = '返回修改';
const String unitBindTaken = '该收藏夹已绑定';
const String unitBindKnow = '知道了';
const String unitBindGo = '去看看那个单元';
const String unitLockTitle = '同步单元刚被改过';
const String unitLockRetry = '刷新并重试';
const String unitLockCancel = '取消';
const String unitDelTitle = '删除同步单元？';
const String unitDelConfirm = '删除';
const String unitDelCancel = '取消';
const String unitTiebaBlocked = '贴吧暂时不能自动同步收藏，可以先把帖子链接手动添加到收藏箱。';
const String unitStatusOk = '正常';
const String unitStatusFailed = '同步失败';
const String unitEmptyFolder = '这个收藏夹里还没有内容';
const String unitAllFavoriteSuffix = '全部收藏';
const String unitRenameTitle = '重命名同步单元';
const String unitRenameSave = '保存';

String unitBatchTitle(int count) => '将创建 $count 个同步单元';

String unitBatchBody(List<String> folderNames) =>
    '这次会创建：${folderNames.join('、')}。确认后开始创建，重复的收藏夹会提示「该收藏夹已绑定」并跳过。';

String unitBindBody(String folderName, String unitName) =>
    '「$folderName」已经有一个同步单元了：$unitName。换个收藏夹，或者直接去那个单元看。';

String unitLockBody(String change) =>
    '你打开这个窗口之后，同步单元在别处有变动（$change）。这次保存没有生效，刷新后再试一次。';

String unitDelBody(
        String unitName, String platform, String folderName, int count) =>
    '「$unitName」会从同步单元列表移除，之后不再自动同步$platform的「$folderName」。'
    '已经导入收藏箱的 $count 条内容仍留在收藏箱，不会跟着删除。';

String unitDelDone(int count) => '已删除同步单元；已导入的 $count 条内容仍在收藏箱';

String unitBoundSummary(int count) => '有 $count 个收藏夹已绑定，已跳过';

String failNetwork(String platform) => '$platform响应太慢或连不上，请检查网络后再试。';

String failLoginExpired(String platform) => '$platform的登录已过期，需要重新登录才能读收藏夹。';

String failRateLimited(String platform) => '$platform暂时限制了访问，请过 30 分钟再试，别连着重试。';

String failNoFolders(String platform) => '这个账号在$platform还没有收藏夹，先去平台上建一个吧。';

// ── 数据模型 ───────────────────────────────────────────────────────

enum SyncPlatform { bilibili, zhihu, xiaohongshu, xiaoheihe, tieba }

extension SyncPlatformInfo on SyncPlatform {
  String get label {
    switch (this) {
      case SyncPlatform.bilibili:
        return 'B站';
      case SyncPlatform.zhihu:
        return '知乎';
      case SyncPlatform.xiaohongshu:
        return '小红书';
      case SyncPlatform.xiaoheihe:
        return '小黑盒';
      case SyncPlatform.tieba:
        return '贴吧';
    }
  }

  /// 贴吧采集档位为「不可行」，不可选。
  bool get selectable => this != SyncPlatform.tieba;

  /// 小红书 / 小黑盒只有一条「全部收藏」，默认选中且不可取消。
  bool get singleAllOnly =>
      this == SyncPlatform.xiaohongshu || this == SyncPlatform.xiaoheihe;
}

class PlatformFolder {
  const PlatformFolder({required this.id, required this.name, this.count = 0});

  /// 「全部收藏」的 id 为空字符串，按空值参与唯一判定。
  final String id;
  final String name;
  final int count;
}

enum FolderLoadFailure { network, loginExpired, rateLimited, noFolders }

String folderFailureMessage(SyncPlatform platform, FolderLoadFailure failure) {
  switch (failure) {
    case FolderLoadFailure.network:
      return failNetwork(platform.label);
    case FolderLoadFailure.loginExpired:
      return failLoginExpired(platform.label);
    case FolderLoadFailure.rateLimited:
      return failRateLimited(platform.label);
    case FolderLoadFailure.noFolders:
      return failNoFolders(platform.label);
  }
}

class FolderLoadResult {
  const FolderLoadResult.folders(this.folders) : failure = null;

  const FolderLoadResult.failed(this.failure) : folders = null;

  final List<PlatformFolder>? folders;
  final FolderLoadFailure? failure;
}

enum SyncUnitStatus { normal, syncing, failed }

class SyncUnit {
  const SyncUnit({
    required this.id,
    required this.platform,
    required this.folderId,
    required this.folderName,
    required this.name,
    this.itemCount = 0,
    this.status = SyncUnitStatus.normal,
  });

  final String id;
  final SyncPlatform platform;
  final String folderId;
  final String folderName;
  final String name;
  final int itemCount;
  final SyncUnitStatus status;

  String get rowSubtitle => '${platform.label} · $folderName · $itemCount 条';

  SyncUnit copyWith({int? itemCount, SyncUnitStatus? status}) => SyncUnit(
        id: id,
        platform: platform,
        folderId: folderId,
        folderName: folderName,
        name: name,
        itemCount: itemCount ?? this.itemCount,
        status: status ?? this.status,
      );
}

class UnitDraft {
  const UnitDraft({
    required this.platform,
    required this.folderId,
    required this.folderName,
    required this.name,
  });

  final SyncPlatform platform;
  final String folderId;
  final String folderName;
  final String name;
}

class UniqueConflict {
  const UniqueConflict({required this.folderName, required this.unitName});

  final String folderName;
  final String unitName;
}

class SaveUnitsResult {
  const SaveUnitsResult.saved(this.units)
      : conflicts = const <UniqueConflict>[],
        lockChanged = false;

  const SaveUnitsResult.conflicts(this.conflicts)
      : units = const <SyncUnit>[],
        lockChanged = false;

  const SaveUnitsResult.lockChanged()
      : units = const <SyncUnit>[],
        conflicts = const <UniqueConflict>[],
        lockChanged = true;

  final List<SyncUnit> units;
  final List<UniqueConflict> conflicts;
  final bool lockChanged;
}

// ── 仓库（内存态；测试可注入假实现）────────────────────────────────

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
  InMemorySyncUnitRepository({ApiClient? client}) : _client = client;

  final ApiClient? _client;
  final List<SyncUnit> _units = <SyncUnit>[];
  int _version = 1;
  int _nextId = 1;

  @override
  int get version => _version;

  @override
  Future<List<SyncUnit>> loadUnits() async =>
      List<SyncUnit>.unmodifiable(_units);

  @override
  Future<FolderLoadResult> loadFolders(SyncPlatform platform) async {
    if (platform == SyncPlatform.tieba) {
      return const FolderLoadResult.failed(FolderLoadFailure.noFolders);
    }
    if (platform.singleAllOnly) {
      return FolderLoadResult.folders(<PlatformFolder>[
        PlatformFolder(
            id: '', name: '${platform.label} $unitAllFavoriteSuffix'),
      ]);
    }
    if (platform != SyncPlatform.bilibili) {
      return const FolderLoadResult.failed(FolderLoadFailure.noFolders);
    }
    final ApiClient? client = _client;
    if (client == null) {
      return const FolderLoadResult.failed(FolderLoadFailure.network);
    }
    try {
      final List<Folder> folders =
          await client.folders().timeout(const Duration(seconds: 15));
      return FolderLoadResult.folders(folders
          .map((Folder folder) => PlatformFolder(
                id: '${folder.id}',
                name: folder.title,
                count: folder.mediaCount,
              ))
          .toList());
    } on TimeoutException {
      return const FolderLoadResult.failed(FolderLoadFailure.network);
    } catch (_) {
      return const FolderLoadResult.failed(FolderLoadFailure.network);
    }
  }

  @override
  Future<SaveUnitsResult> saveUnits(
    List<UnitDraft> drafts, {
    required int expectedVersion,
  }) async {
    if (expectedVersion != _version) {
      return const SaveUnitsResult.lockChanged();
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
      candidate = '$name（$suffix）';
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

// ── 同步单元页 ─────────────────────────────────────────────────────

class SyncUnitsPage extends StatefulWidget {
  const SyncUnitsPage({super.key, required this.client, this.repository});

  final ApiClient client;

  /// 测试可注入；默认走内存仓库（B 站收藏夹拉真实接口）。
  final SyncUnitRepository? repository;

  @override
  State<SyncUnitsPage> createState() => _SyncUnitsPageState();
}

class _SyncUnitsPageState extends State<SyncUnitsPage> {
  late final SyncUnitRepository _repository =
      widget.repository ?? InMemorySyncUnitRepository(client: widget.client);

  List<SyncUnit> _units = <SyncUnit>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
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
      builder: (BuildContext context) =>
          NewSyncUnitDialog(repository: _repository),
    );
    if (created == null || created.isEmpty || !mounted) return;
    // 保存后立即触发一次同步，再刷新列表。
    for (final SyncUnit unit in created) {
      await _repository.syncUnit(unit);
    }
    await _reload();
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
    return Scaffold(
      appBar: AppBar(title: const Text('同步单元')),
      floatingActionButton: FloatingActionButton(
        onPressed: _openNewUnitDialog,
        child: const Icon(Icons.add),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _units.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(Icons.repeat, size: 48),
                      const SizedBox(height: 12),
                      const Text(unitEmptyTitle),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: _openNewUnitDialog,
                        child: const Text(unitEmptyCta),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  itemCount: _units.length,
                  separatorBuilder: (BuildContext context, int index) =>
                      const Divider(height: 1),
                  itemBuilder: (BuildContext context, int index) {
                    final SyncUnit unit = _units[index];
                    return ListTile(
                      title: Text(unit.name),
                      subtitle: Text(unit.rowSubtitle),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          IconButton(
                            tooltip: '编辑',
                            icon: const Icon(Icons.edit),
                            onPressed: () => _rename(unit),
                          ),
                          IconButton(
                            tooltip: '删除',
                            icon: const Icon(Icons.delete),
                            onPressed: () => _delete(unit),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}

// ── 新建同步单元（五步）──────────────────────────────────────────

enum _NewUnitStep { platform, folders, select, name }

class NewSyncUnitDialog extends StatefulWidget {
  const NewSyncUnitDialog({super.key, required this.repository});

  final SyncUnitRepository repository;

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

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _choosePlatform(SyncPlatform platform) async {
    if (!platform.selectable) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(unitTiebaBlocked)),
      );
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
      // 受限平台只有「全部收藏」，默认选中且不可取消。
      if (platform.singleAllOnly) {
        _selected = <String>{folders.first.id};
      }
    });
  }

  void _toggleFolder(PlatformFolder folder) {
    if (_platform?.singleAllOnly ?? false) return;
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
    setState(() => _saving = true);
    final SaveUnitsResult result = await widget.repository
        .saveUnits(drafts, expectedVersion: _expectedVersion);
    if (!mounted) return;
    setState(() => _saving = false);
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
      title: const Text('新建同步单元'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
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
          child: const Text('取消'),
        ),
      ];
    }
    if (_step == _NewUnitStep.folders) {
      return <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: () => setState(() => _step = _NewUnitStep.platform),
          child: const Text('返回'),
        ),
      ];
    }
    if (_step == _NewUnitStep.select) {
      return <Widget>[
        TextButton(
          onPressed: () => setState(() => _step = _NewUnitStep.platform),
          child: const Text('返回'),
        ),
        FilledButton(
          onPressed: _next,
          child: const Text('下一步'),
        ),
      ];
    }
    final bool nameValid = _nameController.text.trim().isNotEmpty &&
        _nameController.text.trim().length <= 24;
    return <Widget>[
      TextButton(
        onPressed: () => setState(() => _step = _NewUnitStep.select),
        child: const Text('返回'),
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
            : const Text('保存'),
      ),
    ];
  }

  Widget _buildPlatformStep() {
    if (_step != _NewUnitStep.platform) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: SyncPlatform.values.map((SyncPlatform platform) {
        return ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(platform.label),
          subtitle: platform.selectable ? null : const Text('暂不支持'),
          enabled: platform.selectable,
          onTap: () => _choosePlatform(platform),
        );
      }).toList(),
    );
  }

  Widget _buildFoldersStep() {
    if (_step != _NewUnitStep.folders) return const SizedBox.shrink();
    if (_loadingFolders) {
      return const Padding(
        padding: EdgeInsets.all(24),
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
        const SizedBox(height: 12),
        if (failure == FolderLoadFailure.network)
          TextButton(
            onPressed: () => _choosePlatform(platform),
            child: const Text('重试'),
          ),
        if (failure == FolderLoadFailure.loginExpired)
          TextButton(
            onPressed: () => _choosePlatform(platform),
            child: const Text('重新登录'),
          ),
        // 平台限流：等待，不提供「立刻重试」按钮。
        // 收藏夹为空：中性提示，换平台（返回上一步即可）。
      ],
    );
  }

  Widget _buildSelectStep() {
    if (_step != _NewUnitStep.select) return const SizedBox.shrink();
    final bool limited = _platform?.singleAllOnly ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (!limited)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _selected.length == _folders.length,
            onChanged: (bool? _) => _toggleAll(),
            title: const Text('全选'),
          ),
        for (final PlatformFolder folder in _folders)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _selected.contains(folder.id),
            onChanged: (bool? _) => _toggleFolder(folder),
            title: Text(folder.name),
            subtitle: folder.count > 0 ? Text('${folder.count} 条') : null,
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
