/// P-09 条目详情页（v0.1）。
///
/// 依据 `docs/implement/pages/P-09-detail.md`：
/// - 详情字段复用 CMP-13 / CMP-05（封面占位、字段两列、操作行 CMP-19）；
/// - 操作：收藏 / 点赞（按状态、按平台写能力出现，D9 默认开启 + 按平台开关）、
///   分享（PC 复制链接、安卓系统分享）、打开原平台（失效条目改为平台搜索）；
/// - 状态：写失败滚动回原状态并在页内横幅提示（不用全屏弹窗）；结果未知不当作
///   成功，显示「待确认 + 重新检查」；失效条目顶部给「已失效」角标；
/// - 离线：横幅说明，收藏/点赞禁用给轻提示，复制链接与编辑标签仍可用；
/// - 安卓形态：`asDrawer = true` 时渲染 70% 高、可上拉全屏的底部抽屉（上拉 /
///   收起各给一次轻提示），PC 形态直接铺满页面。
///
/// 「加备注」「删除本地」两个次级入口按 P-09 规格补齐：备注走
/// `ItemRepository.updateNote`（空备注 = 清空，超过 2000 字拒绝写入），删除本地
/// 走 `CmpConfirmDialog`（dialog.delete.* 文案）+ `ItemRepository.deleteLocal`，
/// 成功后通过 `deps.onDeleted` 通知宿主从列表移除（删除本地 ≠ 平台取消收藏）。
library;

import 'dart:async';

import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/ui/cmp_ui.dart';
import 'package:bookmark_hub/write/write.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart' show MaxLengthEnforcement;
import 'package:material_ui/material_ui.dart';

import 'collect_copy.dart';
import 'collect_widgets.dart';

/// 条目详情页。
class P09ItemDetailPage extends StatefulWidget {
  /// 创建详情页。
  const P09ItemDetailPage({
    super.key,
    required this.deps,
    required this.itemId,
    this.asDrawer = false,
    this.editTagsRequests,
    this.reloadRequests,
  });

  /// 页面依赖。
  final CollectDeps deps;

  /// 要展示的条目 id。
  final String itemId;

  /// 是否按安卓底部抽屉形态渲染（70% 高、可上拉全屏）。
  final bool asDrawer;

  /// 宿主触发「编辑标签」的请求计数：外壳的 T 快捷键把值 +1，页面收到后
  /// 打开与页内按钮同一个弹窗（标签编辑只有这一处实现，不复制一份 UI）。
  /// 为空表示宿主不接快捷键（页面行为与之前一致）。
  final ValueListenable<int>? editTagsRequests;

  /// 宿主通知「当前条目的数据已变」的请求计数（#83：在 P-08 列表对同一条
  /// 加标签后，右栏详情要立刻刷新）。收到后原地重载，保留选中条目与滚动位置。
  /// 为空表示宿主没有跨页失效来源（页面行为与之前一致）。
  final ValueListenable<int>? reloadRequests;

  @override
  State<P09ItemDetailPage> createState() => _P09ItemDetailPageState();
}

class _P09ItemDetailPageState extends State<P09ItemDetailPage> {
  CollectCopy get _copy => widget.deps.copy;
  CollectDeps get _deps => widget.deps;

  bool _loading = true;
  bool _writeFailed = false;
  String _failedActionLabel = '';
  Item? _item;
  List<Item> _siblings = const <Item>[];
  Map<String, WriteJob> _pendingByItem = const <String, WriteJob>{};
  bool _expanded = false;
  final Set<String> _busyActions = <String>{};

  /// 编辑标签弹窗的输入控制器：随页面创建/销毁，避免弹窗关闭动画还在重建
  /// 输入框时控制器已被释放（「used after being disposed」）。
  final TextEditingController _tagInput = TextEditingController();

  /// 备注编辑控制器（就地编辑，不弹窗）：随页面创建/销毁。
  final TextEditingController _noteInput = TextEditingController();

  /// 是否正在编辑备注。
  bool _editingNote = false;

  /// 备注是否超过上限（保存被拒绝时置 true，输入变化后复位）。
  bool _noteTooLong = false;

  /// 宿主发来、还没机会弹的「编辑标签」请求（页面或条目尚未就绪）。
  bool _pendingEditTags = false;

  @override
  void initState() {
    super.initState();
    _reload();
    widget.editTagsRequests?.addListener(_onEditTagsRequested);
    widget.reloadRequests?.addListener(_onReloadRequested);
  }

  @override
  void dispose() {
    widget.editTagsRequests?.removeListener(_onEditTagsRequested);
    widget.reloadRequests?.removeListener(_onReloadRequested);
    _tagInput.dispose();
    _noteInput.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant P09ItemDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.editTagsRequests != widget.editTagsRequests) {
      oldWidget.editTagsRequests?.removeListener(_onEditTagsRequested);
      widget.editTagsRequests?.addListener(_onEditTagsRequested);
    }
    if (oldWidget.reloadRequests != widget.reloadRequests) {
      oldWidget.reloadRequests?.removeListener(_onReloadRequested);
      widget.reloadRequests?.addListener(_onReloadRequested);
    }
    if (oldWidget.itemId != widget.itemId) {
      // 宿主在同一个详情面板里切换条目时，State 会被复用；不重置就还显示
      // 上一条的字段/待确认状态。
      _pendingEditTags = false;
      _writeFailed = false;
      _failedActionLabel = '';
      _editingNote = false;
      _noteTooLong = false;
      setState(() {
        _loading = true;
        _item = null;
        _siblings = const <Item>[];
        _pendingByItem = const <String, WriteJob>{};
      });
      _reload();
    }
  }

  /// 宿主通知「当前条目数据已变」（#83，P-08 列表加标签等）：原地重载。
  /// 不动 itemId 与详情状态，滚动位置由同一 State 保持。
  void _onReloadRequested() {
    unawaited(_reload());
  }

  /// 宿主请求编辑标签（外壳 T 快捷键）：走与页内按钮同一个弹窗。
  ///
  /// 请求可能早于条目加载完成（例如窄屏刚打开抽屉就按 T），此时先记下，
  /// 等 [_reload] 拿到条目后再弹。
  void _onEditTagsRequested() {
    _pendingEditTags = true;
    _maybeOpenTagEditor();
  }

  void _maybeOpenTagEditor() {
    if (!_pendingEditTags || _item == null) {
      return;
    }
    _pendingEditTags = false;
    unawaited(_editTags());
  }

  Future<void> _reload() async {
    final Item? item = await _deps.graph.items.getById(widget.itemId);
    if (!mounted) {
      return;
    }
    if (item == null) {
      _pendingEditTags = false;
      setState(() {
        _item = null;
        _siblings = const <Item>[];
        _loading = false;
      });
      return;
    }
    final List<Item> siblings = await _deps.graph.items.getByContentKeyAll(
      item.contentKey,
    );
    final List<WriteJob> jobs = await _deps.graph.jobs.pendingOrUnknown(
      limit: 200,
    );
    if (!mounted) {
      return;
    }
    final Map<String, WriteJob> pending = <String, WriteJob>{};
    for (final WriteJob job in jobs) {
      if (job.status == WriteJobStatus.unknown) {
        pending[job.itemId] = job;
      }
    }
    setState(() {
      _loading = false;
      _item = item;
      _siblings = siblings;
      _pendingByItem = pending;
    });
    _maybeOpenTagEditor();
  }

  Set<WriteAction> get _pendingActions {
    final Set<WriteAction> actions = <WriteAction>{};
    for (final Item item in _siblings) {
      final WriteJob? job = _pendingByItem[item.id];
      if (job != null) {
        actions.add(job.action);
      }
    }
    return actions;
  }

  String _toastForAction(WriteAction action) {
    switch (action) {
      case WriteAction.favoriteOn:
        return _copy.text('toast.fav_on');
      case WriteAction.favoriteOff:
        return _copy.text('toast.fav_off');
      case WriteAction.likeOn:
        return _copy.text('toast.like_on');
      case WriteAction.likeOff:
        return _copy.text('toast.like_off');
    }
  }

  /// 失败横幅里的动作名（与列表页同口径：收藏动作说「收藏」，点赞说「点赞」）。
  String _actionLabel(WriteAction action) {
    switch (action) {
      case WriteAction.favoriteOn:
      case WriteAction.favoriteOff:
        return _copy.text('status.fav');
      case WriteAction.likeOn:
      case WriteAction.likeOff:
        return _copy.text('status.like');
    }
  }

  Future<void> _write(Item item, WriteAction action) async {
    if (_deps.offline) {
      CmpToast.show(context, _copy.text('toast.offline_write'));
      return;
    }
    final String busyKey = '${item.contentKey}:${action.wire}';
    if (_busyActions.contains(busyKey)) {
      return;
    }
    setState(() {
      _busyActions.add(busyKey);
      _writeFailed = false;
    });
    final WriteRouteResult result = await _deps.graph.writeRouter.route(
      action,
      item,
    );
    if (!mounted) {
      return;
    }
    setState(() => _busyActions.remove(busyKey));
    switch (result.status) {
      case WriteRouteStatus.succeeded:
        CmpToast.show(context, _toastForAction(action));
      case WriteRouteStatus.unknown:
        CmpToast.show(context, _copy.text('toast.unknown'));
      case WriteRouteStatus.failed:
      case WriteRouteStatus.unsupported:
      case WriteRouteStatus.disabled:
        setState(() {
          _writeFailed = true;
          _failedActionLabel = _actionLabel(action);
        });
        CmpToast.show(context, _copy.text('fail.write_retry_hint'));
      case WriteRouteStatus.debounced:
        break;
    }
    await _reload();
  }

  Future<void> _recheck(Item item, WriteAction action) async {
    final WriteRouteResult result = await _deps.graph.writeRouter
        .rerouteUnknown(item, action);
    if (!mounted) {
      return;
    }
    if (result.status == WriteRouteStatus.succeeded) {
      CmpToast.show(context, _copy.text('toast.recheck_ok'));
    }
    await _reload();
  }

  /// 待确认动作的批量重新检查：收藏、点赞都还在断言里时逐个回读，
  /// 不再只取第一个动作。
  Future<void> _recheckAll() async {
    final List<(Item, WriteAction)> calls = <(Item, WriteAction)>[];
    for (final Item sibling in _siblings) {
      final WriteJob? job = _pendingByItem[sibling.id];
      if (job != null && job.status == WriteJobStatus.unknown) {
        calls.add((sibling, job.action));
      }
    }
    for (final (Item, WriteAction) call in calls) {
      await _deps.graph.writeRouter.rerouteUnknown(call.$1, call.$2);
    }
    if (!mounted) {
      return;
    }
    await _reload();
  }

  void _copyLink(Item item) {
    _deps.onCopyLink?.call(item.url);
    CmpToast.show(
      context,
      _copy.text('toast.link_copied', <String, Object?>{'title': item.title}),
    );
  }

  void _share(Item item) {
    if (_deps.onShare != null) {
      _deps.onShare!(item);
      return;
    }
    _copyLink(item);
  }

  void _openPlatform(Item item) {
    if (item.status == ItemStatus.gone) {
      _deps.onOpenItemSearchUrl?.call(item);
      return;
    }
    _deps.onOpenItemUrl?.call(item);
  }

  Future<void> _editTags() async {
    final Item? item = _item;
    if (item == null) {
      return;
    }
    final TextEditingController controller = _tagInput;
    controller.clear();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        backgroundColor: cmpPaletteOf(context).surface,
        title: Text(_copy.text('btn.edit_tags')),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: _copy.text('guide.field_tags')),
          onSubmitted: (String _) => Navigator.of(context).pop(true),
        ),
        actions: <Widget>[
          CmpButton(
            label: _copy.text('btn.cancel'),
            variant: CmpButtonVariant.ghost,
            onPressed: () => Navigator.of(context).pop(false),
          ),
          CmpButton(
            label: _copy.text('btn.edit_tags'),
            variant: CmpButtonVariant.primary,
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    final String name = controller.text.trim();
    if (confirmed != true || name.isEmpty) {
      return;
    }
    await _deps.graph.tags.attach(item.id, name);
    await _reload();
  }

  /// 打开备注编辑：带回已保存的备注；空备注即清空。
  void _startEditNote() {
    final Item? item = _item;
    if (item == null) {
      return;
    }
    setState(() {
      _editingNote = true;
      _noteTooLong = false;
      _noteInput.text = item.note ?? '';
    });
  }

  /// 取消编辑备注：不改数据。
  void _cancelEditNote() {
    setState(() {
      _editingNote = false;
      _noteTooLong = false;
      _noteInput.clear();
    });
  }

  /// 保存备注：空 = 清空；超过 2000 字拒绝写入（与数据层同口径，按 UTF-16 长度）。
  Future<void> _saveNote() async {
    final Item? item = _item;
    if (item == null) {
      return;
    }
    final String note = _noteInput.text;
    if (note.length > kMaxNoteLength) {
      setState(() => _noteTooLong = true);
      return;
    }
    final NoteUpdateResult result = await _deps.graph.items.updateNote(
      item.id,
      note,
    );
    if (!mounted) {
      return;
    }
    if (result.status == NoteUpdateStatus.tooLong) {
      setState(() => _noteTooLong = true);
      return;
    }
    if (result.status != NoteUpdateStatus.updated) {
      return;
    }
    setState(() {
      _editingNote = false;
      _noteTooLong = false;
    });
    await _reload();
  }

  /// 删除本地：二次确认后调数据层软删；成功通知宿主移除（不动平台数据）。
  Future<void> _confirmDeleteLocal() async {
    final Item? item = _item;
    if (item == null) {
      return;
    }
    bool confirmed = false;
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => CmpConfirmDialog(
        title: _copy.text('dialog.delete.title'),
        body: _copy.text('dialog.delete.body'),
        confirmLabel: _copy.text('dialog.delete.confirm'),
        cancelLabel: _copy.text('dialog.delete.cancel'),
        danger: true,
        onConfirm: () => confirmed = true,
        onCancel: () {},
      ),
    );
    if (!confirmed || !mounted) {
      return;
    }
    final LocalDeleteResult result = await _deps.graph.items.deleteLocal(
      item.id,
    );
    if (!mounted) {
      return;
    }
    if (result.isSuccess) {
      setState(() {
        _item = null;
        _siblings = const <Item>[];
        _editingNote = false;
      });
      // 幂等重删（alreadyDeleted）不重复通知宿主。
      if (result.status == LocalDeleteStatus.deleted) {
        _deps.onDeleted?.call(item.id);
      }
    }
  }

  void _toggleDrawer() {
    setState(() => _expanded = !_expanded);
    CmpToast.show(
      context,
      _copy.text(_expanded ? 'toast.drawer_open' : 'toast.drawer_close'),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.asDrawer) {
      return _content();
    }
    final CmpPalette palette = cmpPaletteOf(context);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double full = constraints.maxHeight;
        final double height = _expanded ? full : full * 0.7;
        return Align(
          alignment: Alignment.bottomCenter,
          child: AnimatedContainer(
            duration: AppMotion.normalMs,
            height: height,
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadius.xl),
              ),
              border: Border(top: BorderSide(color: palette.line)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _toggleDrawer,
                  child: Semantics(
                    button: true,
                    onTap: _toggleDrawer,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.s2,
                      ),
                      child: Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: palette.line,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(child: _content()),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _content() {
    final CollectCopy copy = _copy;
    final Item? item = _item;
    if (_loading) {
      return const CollectSkeletonList();
    }
    if (item == null) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: CmpEmptyState(
          title: copy.text('empty.search.title'),
          description: copy.text('empty.search.desc'),
          actionLabel: copy.text('btn.back'),
          onAction: () => Navigator.of(context).maybePop(),
        ),
      );
    }

    final List<Widget> blocks = <Widget>[
      if (_deps.offline)
        CmpBanner(
          tone: CmpBannerTone.warn,
          message: copy.text('offline.detail'),
        ),
      if (_deps.offline)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.s2),
          child: CmpNote(text: copy.text('offline.inbox_note')),
        ),
      if (_writeFailed)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.s2),
          child: CmpBanner(
            tone: CmpBannerTone.error,
            message: copy.text('fail.write_rollback', <String, Object?>{
              'action': _failedActionLabel,
            }),
          ),
        ),
      if (_pendingActions.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.s2),
          child: Wrap(
            spacing: AppSpacing.s2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              CmpStatusChip(
                tone: CmpChipTone.pending,
                text: copy.text('status.detail_pending'),
              ),
              CmpButton(
                key: const ValueKey<String>('p09_recheck_all'),
                label: copy.text('fail.recheck'),
                variant: CmpButtonVariant.ghost,
                onPressed: _recheckAll,
              ),
            ],
          ),
        ),
      if (item.status == ItemStatus.gone)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.s2),
          child: Align(
            alignment: Alignment.centerLeft,
            child: CmpStatusChip(
              tone: CmpChipTone.gone,
              text: copy.text('status.gone'),
            ),
          ),
        ),
      if ((item.summary ?? '').trim().isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.s3),
          child: Text(
            item.summary!.trim(),
            key: const ValueKey<String>('p09_summary'),
            style: TextStyle(
              fontSize: AppTextSize.body,
              height: AppLineHeight.body / AppTextSize.body,
              color: cmpPaletteOf(context).text,
            ),
          ),
        ),
      Padding(
        padding: const EdgeInsets.only(top: AppSpacing.s3),
        child: CmpDetail(
          title: item.title,
          coverUrl: item.coverUrl,
          metaText: <String?>[
            item.authorName,
            cmpPlatformOf(item.platform).label,
            collectSourceLabel(copy, item.sourceType),
          ].whereType<String>().join(' · '),
          fields: CmpFieldGroup(rows: _fieldRows(copy, item)),
          ops: CollectEntryOps(
            copy: copy,
            items: _siblings.isEmpty ? <Item>[item] : _siblings,
            offline: _deps.offline,
            writeCapable: _deps.canWrite(item.platform),
            pendingActions: _pendingActions,
            onWrite: _write,
            onShare: () => _share(item),
            onRecheck: _recheck,
          ),
        ),
      ),
      if (_editingNote)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.s3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              TextField(
                key: const ValueKey<String>('p09_note_input'),
                controller: _noteInput,
                autofocus: true,
                minLines: 3,
                maxLines: 6,
                maxLength: kMaxNoteLength,
                maxLengthEnforcement: MaxLengthEnforcement.none,
                onChanged: (_) {
                  if (_noteTooLong) {
                    setState(() => _noteTooLong = false);
                  }
                },
                decoration: InputDecoration(
                  hintText: copy.text('guide.field_note'),
                ),
              ),
              const SizedBox(height: AppSpacing.s2),
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  spacing: AppSpacing.s2,
                  children: <Widget>[
                    CmpButton(
                      key: const ValueKey<String>('p09_note_cancel'),
                      label: copy.text('btn.cancel'),
                      variant: CmpButtonVariant.ghost,
                      onPressed: _cancelEditNote,
                    ),
                    CmpButton(
                      key: const ValueKey<String>('p09_note_save'),
                      label: copy.text('btn.edit_note'),
                      variant: CmpButtonVariant.primary,
                      onPressed: _saveNote,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      Padding(
        padding: const EdgeInsets.only(top: AppSpacing.s3),
        child: Text(
          item.status == ItemStatus.gone ? item.url : item.jumpUrl,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: AppTextSize.sm,
            color: cmpPaletteOf(context).muted,
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: AppSpacing.s3),
        child: Wrap(
          spacing: AppSpacing.s2,
          runSpacing: AppSpacing.s1,
          children: <Widget>[
            CmpButton(
              label: copy.text(
                item.status == ItemStatus.gone
                    ? 'btn.open_search'
                    : 'btn.open_platform',
              ),
              variant: CmpButtonVariant.primary,
              onPressed: () => _openPlatform(item),
            ),
            CmpButton(
              label: copy.text('btn.copy_link'),
              variant: CmpButtonVariant.ghost,
              onPressed: () => _copyLink(item),
            ),
            CmpButton(
              label: copy.text('btn.edit_tags'),
              variant: CmpButtonVariant.ghost,
              onPressed: _editTags,
            ),
            CmpButton(
              key: const ValueKey<String>('p09_note_entry'),
              label: copy.text('btn.edit_note'),
              variant: CmpButtonVariant.ghost,
              onPressed: _startEditNote,
            ),
            CmpButton(
              key: const ValueKey<String>('p09_delete_local'),
              label: copy.text('btn.delete_local_item'),
              variant: CmpButtonVariant.danger,
              onPressed: _confirmDeleteLocal,
            ),
          ],
        ),
      ),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: blocks,
      ),
    );
  }

  List<CmpFieldRow> _fieldRows(CollectCopy copy, Item item) {
    final String source = <String?>[
      collectSourceLabel(copy, item.sourceType),
      item.sourceFolderName,
    ].whereType<String>().join(' · ');
    final String time = <String?>[
      formatCollectMoment(item.collectedAt),
      collectTimeConfidenceLabel(copy, item.timeConfidence),
    ].whereType<String>().join(' · ');
    final String tags = item.tags.join(' / ');
    final List<CmpFieldRow> rows = <CmpFieldRow>[
      CmpFieldRow(
        label: copy.text('guide.field_platform'),
        value: cmpPlatformOf(item.platform).label,
      ),
      CmpFieldRow(label: copy.text('guide.field_source'), value: source),
      if (time.isNotEmpty)
        CmpFieldRow(label: copy.text('guide.field_time'), value: time),
      if (item.authorName != null)
        CmpFieldRow(
          label: copy.text('guide.field_author'),
          value: item.authorName!,
        ),
      if (item.sourceFolderName != null)
        CmpFieldRow(
          label: copy.text('guide.field_folder'),
          value: item.sourceFolderName!,
        ),
      if (tags.isNotEmpty)
        CmpFieldRow(label: copy.text('guide.field_tags'), value: tags),
      if ((item.note ?? '').trim().isNotEmpty)
        CmpFieldRow(
          label: copy.text('guide.field_note'),
          value: item.note!.trim(),
        ),
    ];
    // 待确认写入：收藏/点赞的状态字段值写「待确认：平台未返回结果」，
    // 与列表角标同口径，不再只给一个 chip。
    final Set<WriteAction> pending = _pendingActions;
    final bool favoritePending =
        pending.contains(WriteAction.favoriteOn) ||
        pending.contains(WriteAction.favoriteOff);
    final bool likePending =
        pending.contains(WriteAction.likeOn) ||
        pending.contains(WriteAction.likeOff);
    if (favoritePending) {
      rows.add(
        CmpFieldRow(
          label: copy.text('status.fav'),
          value: copy.text('status.detail_pending'),
        ),
      );
    }
    if (likePending) {
      rows.add(
        CmpFieldRow(
          label: copy.text('status.like'),
          value: copy.text('status.detail_pending'),
        ),
      );
    }
    return rows;
  }
}
