/// P-08「加入集合」集合选择器（#96 接线）。
///
/// 依据 `design/p1-spec/P-08-加入集合选择器-交互说明.md`（v0.1）与 #96 卡面：
/// - 触发：P-08 多选工具栏点「加入集合」。宿主传进来的是选中条目的 contentKey
///   集合（不是条目 id）：同一内容的收藏行、点赞行各自是独立条目，全部算数，
///   所以打开时先按 contentKey 展开成条目 id 再逐条写入；
/// - 结构：标题、集合单选列表（名称 + 「{n} 条」；选中条目**全部**已在其中时
///   整行禁用并标「已在集合中」）、行内新建（空名禁用创建、撞名行内提示、
///   创建成功自动选中且弹层不关）、空态（还没有集合）、取消 / 加入集合动作栏；
/// - 写入在确认时发生：逐条 `addItem`（幂等，重复加入不报错也不改位置），
///   重复加入与已软删的条目计入「跳过」；集合在确认前被删则整批计入失败；
///   结果随弹层关闭返回页面，页面负责 toast 与失败横幅 + 重试；
/// - 依赖只有两个仓储接口（[CollectionRepository] / [ItemRepository]）+ 文案 +
///   contentKey，不直接吃 [AppGraph]，单测可以直接注入假仓储。
library;

import 'dart:async';

import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/ui/cmp_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'add_to_collection_result.dart';
import 'collect_copy.dart';

/// 集合选择器弹层：PC 居中对话框（CMP-24），安卓底部弹层（DUAL-04）。
///
/// 用 [show] 打开；取消、点遮罩、Esc / 系统返回都返回 null（无写入）。
class AddToCollectionSheet extends StatefulWidget {
  /// 创建选择器。列表与写入全部通过 [collections] / [items] 完成。
  const AddToCollectionSheet({
    super.key,
    required this.copy,
    required this.collections,
    required this.items,
    required this.contentKeys,
  });

  /// 文案表（key 取自 copy/ui-strings.json）。
  final CollectCopy copy;

  /// 集合仓储：列表、计数、新建、加入。
  final CollectionRepository collections;

  /// 条目仓储：把 contentKey 展开成条目 id。
  final ItemRepository items;

  /// 选中条目的 contentKey 集合。
  final Set<String> contentKeys;

  /// 打开选择器：PC 居中对话框、安卓底部弹层；取消返回 null。
  Future<AddToCollectionResult?> show(BuildContext context) {
    if (CmpDensityScope.kindOf(context) == CmpDensityKind.android) {
      return showModalBottomSheet<AddToCollectionResult>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (BuildContext context) => this,
      );
    }
    return showDialog<AddToCollectionResult>(
      context: context,
      barrierColor: cmpPaletteOf(context).overlay,
      builder: (BuildContext context) => this,
    );
  }

  @override
  State<AddToCollectionSheet> createState() => _AddToCollectionSheetState();
}

/// 一行集合的展示与「全部已包含」判定数据。
class _CollectionRowData {
  const _CollectionRowData({
    required this.collection,
    required this.memberIds,
    required this.includesAll,
  });

  final Collection collection;

  /// 集合内现有条目 id（判「已在集合中」并算跳过条数）。
  final Set<String> memberIds;

  /// 选中条目是否全部已在集合中（整行禁用）。
  final bool includesAll;
}

class _AddToCollectionSheetState extends State<AddToCollectionSheet> {
  final TextEditingController _nameController = TextEditingController();
  final FocusNode _nameFocus = FocusNode();

  /// contentKey 展开后的条目 id。
  Set<String> _itemIds = const <String>{};

  List<_CollectionRowData> _rows = const <_CollectionRowData>[];
  String? _selectedId;

  bool _loading = true;
  bool _loadFailed = false;

  /// 新建集合提交中（按钮文案换成 status.creating 并禁用）。
  bool _creating = false;

  /// 确认后写入中（动作栏禁用，页面不再叠遮罩文案）。
  bool _busy = false;

  /// 新建集合的内联错误（撞名 / 存储失败）。
  String? _createError;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  /// 读集合列表与选中条目：一次读齐「条目数 + 已在集合中的条目 id」。
  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final Set<String> ids = <String>{};
      for (final String key in widget.contentKeys) {
        final List<Item> rows = await widget.items.getByContentKeyAll(key);
        ids.addAll(rows.map((Item row) => row.id));
      }
      final List<Collection> collections = await widget.collections.list();
      final List<_CollectionRowData> rows = <_CollectionRowData>[];
      for (final Collection collection in collections) {
        // 上限给得足够大：选择器要判「选中条目是否全部已在集合中」，
        // 只拿前 100 条会漏判。集合是用户手动组织的，量级不会到万级。
        final List<Item> members = await widget.collections.listItems(
          collection.id,
          limit: 100000,
        );
        final Set<String> memberIds = members.map((Item m) => m.id).toSet();
        rows.add(
          _CollectionRowData(
            collection: collection,
            memberIds: memberIds,
            includesAll:
                ids.isNotEmpty &&
                ids.every((String id) => memberIds.contains(id)),
          ),
        );
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _itemIds = ids;
        _rows = rows;
        _loading = false;
        _loadFailed = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  /// 新建集合：撞名行内提示，成功入列并自动选中，弹层不关。
  Future<void> _create() async {
    final String name = _nameController.text.trim();
    if (name.isEmpty || _creating) {
      return;
    }
    setState(() {
      _creating = true;
      _createError = null;
    });
    try {
      final Collection created = await widget.collections.create(name: name);
      if (!mounted) {
        return;
      }
      setState(() {
        _rows = <_CollectionRowData>[
          ..._rows,
          _CollectionRowData(
            collection: created,
            memberIds: const <String>{},
            includesAll: false,
          ),
        ];
        _selectedId = created.id;
        _creating = false;
      });
      _nameController.clear();
    } on CollectionNameConflictException {
      if (!mounted) {
        return;
      }
      setState(() {
        _creating = false;
        _createError = widget.copy.text('fail.collection_name_taken');
      });
    } catch (_) {
      // 本地存储失败：保留输入，允许再点一次重试。
      if (!mounted) {
        return;
      }
      setState(() {
        _creating = false;
        _createError = widget.copy.text('fail.write_retry_hint');
      });
    }
  }

  _CollectionRowData? get _selectedRow {
    final String? id = _selectedId;
    if (id == null) {
      return null;
    }
    for (final _CollectionRowData row in _rows) {
      if (row.collection.id == id) {
        return row;
      }
    }
    return null;
  }

  /// 确认：逐条 addItem；重复加入与已软删条目计入跳过，集合被删整批失败。
  Future<void> _confirm() async {
    final _CollectionRowData? row = _selectedRow;
    if (row == null || _busy) {
      return;
    }
    setState(() => _busy = true);
    int added = 0;
    int skipped = 0;
    final List<String> failed = <String>[];
    bool collectionGone = false;
    for (final String id in _itemIds) {
      if (row.memberIds.contains(id)) {
        // 打开弹层时已在该集合里：幂等，不计成功也不重复计数。
        skipped++;
        continue;
      }
      if (collectionGone) {
        failed.add(id);
        continue;
      }
      try {
        await widget.collections.addItem(row.collection.id, id);
        added++;
      } on ArgumentError {
        // addItem 对「不存在 / 已软删本地」的条目抛 ArgumentError 是仓储的
        // 预期行为：这条按跳过处理，不计失败、不重试（重试也加不回去）。
        skipped++;
      } on CollectionNotFoundException {
        // 弹层开着时集合被删：整批失败，剩下的都算未写入。
        collectionGone = true;
        failed.add(id);
      } catch (_) {
        failed.add(id);
      }
    }
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop(
      AddToCollectionResult(
        collectionId: row.collection.id,
        collectionName: row.collection.name,
        added: added,
        skipped: skipped,
        failedItemIds: failed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    final bool android =
        CmpDensityScope.kindOf(context) == CmpDensityKind.android;
    final Widget content = _panelContent(context);
    if (android) {
      return Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.s4,
          AppSpacing.s3,
          AppSpacing.s4,
          AppSpacing.s4,
        ),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadius.xxl),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _titleRow(context),
            const SizedBox(height: AppSpacing.s2),
            content,
            const SizedBox(height: AppSpacing.s3),
            _actions(context),
          ],
        ),
      );
    }
    return AlertDialog(
      backgroundColor: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        side: BorderSide(color: palette.line),
      ),
      // 文档：PC 居中对话框、宽约 420-480，列表 5 行以上内部滚动。
      contentPadding: const EdgeInsets.fromLTRB(
        AppSpacing.s4,
        AppSpacing.s2,
        AppSpacing.s4,
        AppSpacing.s2,
      ),
      titlePadding: const EdgeInsets.fromLTRB(
        AppSpacing.s4,
        AppSpacing.s3,
        AppSpacing.s2,
        AppSpacing.s1,
      ),
      title: _titleRow(context),
      content: SizedBox(width: 440, child: content),
      actionsPadding: const EdgeInsets.fromLTRB(
        AppSpacing.s4,
        0,
        AppSpacing.s4,
        AppSpacing.s3,
      ),
      actions: <Widget>[_actions(context)],
    );
  }

  Widget _titleRow(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            widget.copy.text('dialog.add_to_collection.title'),
            style: TextStyle(
              fontSize: AppTextSize.titleSm,
              height: AppLineHeight.titleSm / AppTextSize.titleSm,
              fontWeight: FontWeight.w600,
              color: palette.text,
            ),
          ),
        ),
        IconButton(
          tooltip: widget.copy.text('btn.cancel'),
          iconSize: AppTextSize.titleSm,
          color: palette.muted,
          icon: const Icon(Icons.close),
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _panelContent(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (_loading) const LinearProgressIndicator(minHeight: 2),
        if (_loadFailed)
          CmpBanner(
            tone: CmpBannerTone.error,
            message: widget.copy.text('fail.load_retry'),
            actionLabel: widget.copy.text('btn.retry'),
            onAction: () => unawaited(_load()),
          ),
        if (!_loading && !_loadFailed && _rows.isEmpty)
          CmpEmptyState(
            title: widget.copy.text('empty.collections.title'),
            description: widget.copy.text('empty.collections.desc'),
            actionLabel: widget.copy.text('btn.create_collection'),
            onAction: _nameFocus.requestFocus,
          ),
        if (!_loading && !_loadFailed && _rows.isNotEmpty)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 320),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (final _CollectionRowData row in _rows)
                    _CollectionOptionRow(
                      name: row.collection.name,
                      countText: widget.copy.text(
                        'status.item_count',
                        <String, Object?>{'n': row.memberIds.length},
                      ),
                      inCollectionLabel: widget.copy.text(
                        'status.in_collection',
                      ),
                      selected: _selectedId == row.collection.id,
                      enabled: !_busy && !row.includesAll,
                      onTap: () =>
                          setState(() => _selectedId = row.collection.id),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.s2),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Expanded(
              child: TextField(
                controller: _nameController,
                focusNode: _nameFocus,
                enabled: !_busy,
                style: TextStyle(
                  fontSize: AppTextSize.body,
                  color: palette.text,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: widget.copy.text(
                    'dialog.add_to_collection.new_name',
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    borderSide: BorderSide(color: palette.line),
                  ),
                ),
                onChanged: (String _) => setState(() => _createError = null),
                onSubmitted: (String _) => unawaited(_create()),
              ),
            ),
            const SizedBox(width: AppSpacing.s2),
            CmpButton(
              label: _creating
                  ? widget.copy.text('status.creating')
                  : widget.copy.text('btn.create_collection'),
              variant: CmpButtonVariant.secondary,
              onPressed:
                  _busy || _creating || _nameController.text.trim().isEmpty
                  ? null
                  : () => unawaited(_create()),
            ),
          ],
        ),
        if (_createError != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.s1),
            child: Text(
              _createError!,
              style: TextStyle(fontSize: AppTextSize.sm, color: palette.danger),
            ),
          ),
      ],
    );
  }

  Widget _actions(BuildContext context) {
    final bool confirmEnabled =
        !_loading && !_loadFailed && !_busy && _selectedRow != null;
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: <Widget>[
        CmpButton(
          label: widget.copy.text('btn.cancel'),
          variant: CmpButtonVariant.ghost,
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
        ),
        const SizedBox(width: AppSpacing.s2),
        // 写入中：按钮禁用 + 列表顶部进度条表达「处理中」（material_ui 的
        // Semantics 没有 busy 参数，这里用禁用态兜住重复提交）。
        CmpButton(
          label: widget.copy.text('btn.add_to_collection'),
          variant: CmpButtonVariant.primary,
          onPressed: confirmEnabled ? () => unawaited(_confirm()) : null,
        ),
      ],
    );
  }
}

/// 单行集合选项：radio 语义（同一组互斥），禁用时标「已在集合中」。
class _CollectionOptionRow extends StatelessWidget {
  const _CollectionOptionRow({
    required this.name,
    required this.countText,
    required this.inCollectionLabel,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String name;
  final String countText;
  final String inCollectionLabel;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    final bool android =
        CmpDensityScope.kindOf(context) == CmpDensityKind.android;
    final double minHeight = android ? AppHitTarget.android : AppHitTarget.pc;
    return Semantics(
      container: true,
      checked: selected,
      enabled: enabled,
      inMutuallyExclusiveGroup: true,
      label: enabled
          ? '$name $countText'
          : '$name $countText $inCollectionLabel',
      excludeSemantics: true,
      child: CmpFocusable(
        onActivated: enabled ? onTap : null,
        child: InkWell(
          onTap: enabled ? onTap : null,
          canRequestFocus: false,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Row(
              children: <Widget>[
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  size: 20,
                  color: enabled ? palette.primary : palette.muted,
                ),
                const SizedBox(width: AppSpacing.s2),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppTextSize.body,
                      color: enabled ? palette.text : palette.muted,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.s2),
                Text(
                  countText,
                  style: TextStyle(
                    fontSize: AppTextSize.sm,
                    color: palette.muted,
                  ),
                ),
                if (!enabled) ...<Widget>[
                  const SizedBox(width: AppSpacing.s2),
                  Text(
                    inCollectionLabel,
                    style: TextStyle(
                      fontSize: AppTextSize.sm,
                      color: palette.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
