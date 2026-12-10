/// P-08 收藏箱列表页（v0.2）。
///
/// 依据 `docs/implement/pages/P-08-inbox.md` 与实现规格 P-08：
/// - 顶部：标题 + 上次同步概况；右侧「搜索」入口（P-11）+「筛选与排序」入口（P-10）；
/// - 快捷筛选：全部 / 收藏 / 点赞 / 书签 + 平台，均可多选（再点取消），
///   「全部」一键清空；筛选结果按条件重新查询；
/// - 排序：按收藏时间新→旧 / 旧→新切换（取值复用规格的排序枚举口径），
///   切换后列表重排、筛选与选中状态保持；
/// - 按内容分组开关：默认按 content_key 聚成一张内容卡；切到「平铺」时
///   每个来源行各出一张卡（CMP-16 tabs）；
/// - 多选：长按进多选，顶部显示「已选 N」+ 加标签 / 加入集合 / 取消；
///   加标签复用 P-09 的输入弹窗，加入集合走宿主回调（未接线给轻提示）；
/// - 条目卡片复用 CMP-17（作者、来源夹、按收藏/点赞/书签固定顺序的徽标，
///   徽标最多两个 + N）；操作行复用 CMP-19，写操作与待确认口径沿用 v0.1；
/// - 四态：默认（列表）、空（库为空 → 接入/导入；条件无匹配 → 清除筛选）、
///   失败（写失败滚动回原状态并提示，不用全屏弹窗；结果未知不当作成功）、
///   离线（横幅说明，收藏/点赞禁用并给轻提示，浏览与搜索不受影响）。
///
/// 页面不自己连网络、不读写本机文件、不持有文案字面量：数据全部来自注入的
/// [AppGraph] 与宿主回调，文案全部来自注入的 [CollectCopy]（key 取自
/// copy/ui-strings.json）。
library;

import 'dart:async';

import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/ui/cmp_ui.dart';
import 'package:bookmark_hub/write/write.dart';
import 'package:material_ui/material_ui.dart';

import 'add_to_collection_result.dart';
import 'collect_copy.dart';
import 'collect_widgets.dart';

/// 同一内容的分组：一个 content_key 一张卡片。
class _CollectEntry {
  _CollectEntry(this.contentKey, this.items);

  /// 内容键（同一条内容的多来源行共享）。
  final String contentKey;

  /// 该内容的全部来源行（收藏 / 点赞 / 书签）。
  final List<Item> items;

  /// 代表行（列表展示用第一行）。
  Item get primary => items.first;

  /// 是否有某个来源行。
  bool hasSource(SourceType sourceType) =>
      items.any((Item item) => item.sourceType == sourceType);

  /// 任一行失效即视为失效内容。
  bool get hasGone => items.any((Item item) => item.status == ItemStatus.gone);
}

/// 收藏箱列表页。
class P08InboxPage extends StatefulWidget {
  /// 创建列表页。
  const P08InboxPage({super.key, required this.deps});

  /// 页面依赖（数据层装配图 + 环境 + 宿主回调）。
  final CollectDeps deps;

  @override
  State<P08InboxPage> createState() => _P08InboxPageState();
}

class _P08InboxPageState extends State<P08InboxPage> {
  static const int _pageLimit = 200;

  /// 徽标最多显示两个，其余折叠成 +N。
  static const int _maxBadges = 2;

  CollectCopy get _copy => widget.deps.copy;
  CollectDeps get _deps => widget.deps;

  bool _loading = true;
  bool _loadFailed = false;
  List<_CollectEntry> _entries = const <_CollectEntry>[];
  int _libraryTotal = 0;
  Map<String, WriteJob> _pendingByItem = const <String, WriteJob>{};
  int _unknownCount = 0;
  bool _writeFailed = false;
  String _failedActionLabel = '';

  /// 「加入集合」部分失败的结果（为空 = 没有待重试的失败）。
  ///
  /// 只存 [AddToCollectionResult.failedItemIds]，重试只重发这些条目，
  /// 不重发整批（否则已加入的条目会被再算一遍）。
  AddToCollectionResult? _failedAdd;
  bool _retryingAdd = false;

  /// 多选的来源类型（空 = 不过滤）。
  final Set<SourceType> _sourceTypes = <SourceType>{};

  /// 多选的平台（空 = 不过滤）。
  final Set<Platform> _platforms = <Platform>{};

  /// 是否按收藏时间「新→旧」（true，默认）或「旧→新」。
  bool _newestFirst = true;

  /// 是否按内容分组（true，默认）；false 为平铺（每个来源行一张卡）。
  bool _grouped = true;

  /// 条目区视图：false = 卡片（默认），true = 表格（S13）。
  bool _tableView = false;

  /// 视图切换与表头的新文案 key 一律写成字面量：copy 快照的静态核对（
  /// test/pages/collect/copy_bundle_test.dart）只认字面量，写成常量会绕过那道
  /// 防线（#88 返工教训）。取词仍走 [CollectCopy.has] 兜底，不抛 MissingCopyKey。

  final Set<String> _selectedKeys = <String>{};
  bool _selectionMode = false;

  final Set<String> _busyActions = <String>{};

  /// 多选「加标签」弹窗的输入框（复用 P-09 的做法：由页面持有、随页面释放，
  /// 不在弹窗关闭动画结束前 dispose）。
  final TextEditingController _tagController = TextEditingController();

  @override
  void dispose() {
    _tagController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final CollectDeps deps = _deps;
    try {
      final ItemPage filtered = await deps.graph.items.query(
        ItemQuery(
          sourceTypes: _sourceTypes.isEmpty
              ? null
              : _sourceTypes.toList(growable: false),
          platforms: _platforms.isEmpty
              ? null
              : _platforms.toList(growable: false),
          limit: _pageLimit,
        ),
      );
      final ItemPage all = await deps.graph.items.query(
        const ItemQuery(limit: 1),
      );
      final List<WriteJob> jobs = await deps.graph.jobs.pendingOrUnknown(
        limit: 200,
      );
      if (!mounted) {
        return;
      }
      final Map<String, WriteJob> pendingByItem = <String, WriteJob>{};
      int unknownCount = 0;
      for (final WriteJob job in jobs) {
        if (job.status == WriteJobStatus.unknown) {
          unknownCount++;
          pendingByItem[job.itemId] = job;
        }
      }
      setState(() {
        _loading = false;
        _loadFailed = false;
        _entries = _buildEntries(filtered.items);
        _libraryTotal = all.total;
        _pendingByItem = pendingByItem;
        _unknownCount = unknownCount;
      });
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  /// 按当前分组与排序口径生成列表条目。
  List<_CollectEntry> _buildEntries(List<Item> rows) {
    final List<_CollectEntry> entries = _grouped
        ? _groupByContent(rows)
        : <_CollectEntry>[
            for (final Item row in rows)
              _CollectEntry(row.contentKey, <Item>[row]),
          ];
    entries.sort(_compareEntries);
    return entries;
  }

  List<_CollectEntry> _groupByContent(List<Item> rows) {
    final Map<String, _CollectEntry> byKey = <String, _CollectEntry>{};
    final List<_CollectEntry> ordered = <_CollectEntry>[];
    for (final Item row in rows) {
      final _CollectEntry? existing = byKey[row.contentKey];
      if (existing == null) {
        final _CollectEntry entry = _CollectEntry(row.contentKey, <Item>[row]);
        byKey[row.contentKey] = entry;
        ordered.add(entry);
      } else {
        existing.items.add(row);
      }
    }
    return ordered;
  }

  /// 按收藏时间排序：新的在前或旧的在前；没有时间的排最后。
  int _compareEntries(_CollectEntry a, _CollectEntry b) {
    final DateTime? ta = a.primary.collectedAt;
    final DateTime? tb = b.primary.collectedAt;
    if (ta == null && tb == null) {
      return 0;
    }
    if (ta == null) {
      return 1;
    }
    if (tb == null) {
      return -1;
    }
    return _newestFirst ? tb.compareTo(ta) : ta.compareTo(tb);
  }

  Set<WriteAction> _pendingActionsOf(_CollectEntry entry) {
    final Set<WriteAction> actions = <WriteAction>{};
    for (final Item item in entry.items) {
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

  /// 该动作在文案里对应的名字（收藏 / 点赞），失败横幅的 {action} 用。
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
        // 结果未知绝不当作成功：状态已回滚，标待确认等人工重查。
        CmpToast.show(context, _copy.text('toast.unknown'));
      case WriteRouteStatus.failed:
      case WriteRouteStatus.unsupported:
      case WriteRouteStatus.disabled:
        // 明确失败/不支持/开关关闭：原状态已回滚，横幅常驻 + 轻提示。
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

  void _share(Item item) {
    if (_deps.onShare != null) {
      _deps.onShare!(item);
      return;
    }
    _copyLink(item);
  }

  void _copyLink(Item item) {
    _deps.onCopyLink?.call(item.url);
    CmpToast.show(
      context,
      _copy.text('toast.link_copied', <String, Object?>{'title': item.title}),
    );
  }

  void _openEntry(_CollectEntry entry) {
    if (_selectionMode) {
      _toggleSelection(entry.contentKey);
      return;
    }
    _deps.onOpenDetail?.call(entry.primary.id);
  }

  void _toggleSelection(String contentKey) {
    setState(() {
      if (_selectedKeys.contains(contentKey)) {
        _selectedKeys.remove(contentKey);
      } else {
        _selectedKeys.add(contentKey);
      }
      _selectionMode = _selectedKeys.isNotEmpty;
    });
  }

  void _startSelection(_CollectEntry entry) {
    setState(() {
      _selectionMode = true;
      _selectedKeys.add(entry.contentKey);
    });
  }

  void _exitSelection() {
    setState(() {
      _selectionMode = false;
      _selectedKeys.clear();
    });
  }

  Future<void> _toggleSource(SourceType sourceType) async {
    setState(() {
      if (!_sourceTypes.remove(sourceType)) {
        _sourceTypes.add(sourceType);
      }
    });
    await _reload();
  }

  Future<void> _togglePlatform(Platform platform) async {
    setState(() {
      if (!_platforms.remove(platform)) {
        _platforms.add(platform);
      }
    });
    await _reload();
  }

  void _toggleSort() {
    setState(() => _newestFirst = !_newestFirst);
    _reload();
  }

  void _switchGrouping(bool grouped) {
    setState(() => _grouped = grouped);
    _reload();
  }

  /// 切卡片 / 表格视图：只改视图，不重查数据，行序与排序值保持同一套。
  void _switchView(bool table) {
    setState(() => _tableView = table);
  }

  void _clearFilters() {
    setState(() {
      _sourceTypes.clear();
      _platforms.clear();
    });
    _reload();
  }

  /// 多选「加标签」：输入一个标签名，挂到选中内容的每个来源行上。
  Future<void> _attachTagToSelection() async {
    if (_selectedKeys.isEmpty) {
      return;
    }
    final TextEditingController controller = _tagController;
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
    final Set<String> attached = <String>{};
    for (final String contentKey in _selectedKeys.toList(growable: false)) {
      final List<Item> rows = await _deps.graph.items.getByContentKeyAll(
        contentKey,
      );
      for (final Item row in rows) {
        await _deps.graph.tags.attach(row.id, name);
        attached.add(row.id);
      }
    }
    if (!mounted) {
      return;
    }
    // #83：把「哪些条目加了标签」告诉宿主，让已打开的 P-09 详情重载。
    _deps.onTagsChanged?.call(attached);
    _exitSelection();
    await _reload();
  }

  /// 多选「加入集合」：交给宿主打开集合选择器（选择器负责写入）。
  ///
  /// - 宿主未接线：给 `toast.collection_pending` 轻提示，不伪造成功（卡面第 3 条）；
  /// - 取消（返回 null）：无写入、不提示；
  /// - 成功：按「写入 n 条 / 已在集合中 m 条」出既有 toast key；
  /// - 部分失败：已写入的保留，出失败横幅，重试只重发 `failedItemIds`。
  Future<void> _addSelectionToCollection() async {
    final Future<AddToCollectionResult?> Function(Set<String> contentKeys)?
    onAdd = _deps.onAddToCollection;
    final Set<String> keys = Set<String>.of(_selectedKeys);
    _exitSelection();
    if (onAdd == null) {
      CmpToast.show(context, _copy.text('toast.collection_pending'));
      return;
    }
    final AddToCollectionResult? result;
    try {
      result = await onAdd(keys);
    } catch (_) {
      // 选择器自身不可用（依赖缺失 / 打开失败）：仍给轻提示，别让按钮点了没反应。
      if (!mounted) {
        return;
      }
      CmpToast.show(context, _copy.text('toast.collection_pending'));
      return;
    }
    if (!mounted || result == null) {
      return;
    }
    _applyAddResult(result);
  }

  /// 把「加入集合」结果落成 toast 与失败横幅。
  void _applyAddResult(AddToCollectionResult result) {
    final int failed = result.failedItemIds.length;
    if (failed == 0) {
      setState(() {
        _failedAdd = null;
      });
      if (result.added == 0 && result.skipped > 0) {
        CmpToast.show(
          context,
          _copy.text('toast.added_to_collection_skip', <String, Object?>{
            'n': result.added,
            'name': result.collectionName,
            'm': result.skipped,
          }),
        );
      } else {
        CmpToast.show(
          context,
          _copy.text('toast.added_to_collection', <String, Object?>{
            'n': result.added,
            'name': result.collectionName,
          }),
        );
      }
      return;
    }
    setState(() {
      _failedAdd = result;
    });
    if (result.added > 0) {
      // 部分成功：先说写进去的，失败条数交给横幅。
      CmpToast.show(
        context,
        _copy.text('toast.added_to_collection', <String, Object?>{
          'n': result.added,
          'name': result.collectionName,
        }),
      );
    } else {
      CmpToast.show(
        context,
        _copy.text('fail.add_to_collection', <String, Object?>{'n': failed}),
      );
    }
  }

  /// 失败横幅的「重试」：只重发上次失败的那几条，成功后清掉横幅。
  Future<void> _retryAdd() async {
    final AddToCollectionResult? failed = _failedAdd;
    if (failed == null || _retryingAdd) {
      return;
    }
    setState(() => _retryingAdd = true);
    int added = 0;
    final List<String> stillFailed = <String>[];
    for (final String itemId in failed.failedItemIds) {
      try {
        await _deps.graph.collections.addItem(failed.collectionId, itemId);
        added++;
      } on ArgumentError {
        // addItem 对「不存在 / 已软删本地」的条目抛 ArgumentError 是预期行为：
        // 这一条重试也加不回去，按跳过处理，不再计入失败。
      } catch (_) {
        stillFailed.add(itemId);
      }
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _retryingAdd = false;
      _failedAdd = stillFailed.isEmpty
          ? null
          : AddToCollectionResult(
              collectionId: failed.collectionId,
              collectionName: failed.collectionName,
              added: 0,
              skipped: 0,
              failedItemIds: stillFailed,
            );
    });
    if (stillFailed.isEmpty) {
      CmpToast.show(
        context,
        _copy.text('toast.added_to_collection', <String, Object?>{
          'n': added,
          'name': failed.collectionName,
        }),
      );
    } else {
      CmpToast.show(
        context,
        _copy.text('fail.add_to_collection', <String, Object?>{
          'n': stillFailed.length,
        }),
      );
    }
  }

  String get _syncTimeText => formatCollectMoment(_deps.lastSyncedAt);

  /// 同步状态横幅文案：快照里有「正在同步」key 就优先用，否则沿用已有的
  /// 上次同步时间 + 条数口径（页面不写死文案）。
  String _syncBannerText(CollectCopy copy) {
    if (_loading && copy.has('status.syncing')) {
      return copy.text('status.syncing');
    }
    return copy.text('status.sync_info', <String, Object?>{
      'time': _syncTimeText,
      'count': _libraryTotal,
    });
  }

  /// 失败态点「重试」：走页面现成的同步入口 [CollectDeps.onGoSync]（跳 P-02
  /// 同步页），再重新读取本地列表。成功/信息态不出现按钮，同步入口不与下拉
  /// 刷新重复（P-08 没有下拉刷新，同步入口只有这一处）。
  void _retrySync() {
    _deps.onGoSync?.call();
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final CollectCopy copy = _copy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.s4,
            AppSpacing.s3,
            AppSpacing.s4,
            0,
          ),
          child: _header(copy),
        ),
        if (_loading && _entries.isNotEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.s4),
            child: LinearProgressIndicator(minHeight: 2),
          ),
        if (_loadFailed)
          _banner(
            CmpBanner(
              tone: CmpBannerTone.error,
              message: copy.text('fail.load_retry'),
              actionLabel: copy.text('btn.retry'),
              onAction: _retrySync,
            ),
          )
        else
          _banner(
            CmpBanner(tone: CmpBannerTone.info, message: _syncBannerText(copy)),
          ),
        if (_deps.offline)
          _banner(
            CmpBanner(
              tone: CmpBannerTone.warn,
              message: copy.text('offline.inbox'),
            ),
          ),
        if (_deps.truncation != null)
          _banner(CollectPartialBanner(copy: copy, info: _deps.truncation!)),
        if (_unknownCount > 0)
          _banner(
            CmpBanner(
              tone: CmpBannerTone.warn,
              message: copy.text('fail.unknown_list', <String, Object?>{
                'n': _unknownCount,
              }),
            ),
          ),
        if (_writeFailed)
          _banner(
            CmpBanner(
              tone: CmpBannerTone.error,
              message: copy.text('fail.write_rollback', <String, Object?>{
                'action': _failedActionLabel,
              }),
            ),
          ),
        // 加入集合部分失败：已写入的保留，这里给失败条数与重试（只重发失败的）。
        if (_failedAdd != null)
          _banner(
            CmpBanner(
              tone: CmpBannerTone.error,
              message: copy.text('fail.add_to_collection', <String, Object?>{
                'n': _failedAdd!.failedItemIds.length,
              }),
              actionLabel: copy.text('btn.retry'),
              onAction: () => unawaited(_retryAdd()),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.s4,
            0,
            AppSpacing.s4,
            0,
          ),
          child: _toolbar(copy),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),
          child: _filterRow(copy),
        ),
        const SizedBox(height: AppSpacing.s1),
        Expanded(child: _body(copy)),
      ],
    );
  }

  Widget _banner(Widget child) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.s4,
      AppSpacing.s1,
      AppSpacing.s4,
      0,
    ),
    child: child,
  );

  /// Wrap 里的 chip 按内容宽度排。
  ///
  /// CollectFilterChip / CollectMetaChip / CmpPlatformChip / CmpStatusChip 内部是
  /// `Container(alignment: ...)`，在 Wrap 给出的有限宽度里会撑满整行（一个 chip
  /// 占一行，把工具条和筛选行撑高、列表被挤出视口）。这里给它无界宽度、竖向仍
  /// 按 chip 自身高度约束，chip 就能各自按内容收拢。
  Widget _chip(Widget child) => UnconstrainedBox(
    alignment: Alignment.center,
    constrainedAxis: Axis.vertical,
    child: child,
  );

  Widget _header(CollectCopy copy) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                copy.text('nav.inbox'),
                style: TextStyle(
                  fontSize: AppTextSize.titleSm,
                  height: AppLineHeight.titleSm / AppTextSize.titleSm,
                  fontWeight: FontWeight.w600,
                  color: cmpPaletteOf(context).text,
                ),
              ),
            ],
          ),
        ),
        if (_selectionMode) _selectionActions(copy) else _headerActions(copy),
      ],
    );
  }

  Widget _headerActions(CollectCopy copy) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CmpButton(
          label: copy.text('nav.search'),
          variant: CmpButtonVariant.ghost,
          onPressed: _deps.onOpenSearch,
        ),
        const SizedBox(width: AppSpacing.s1),
        CmpButton(
          label: copy.text('filter.title'),
          variant: CmpButtonVariant.ghost,
          onPressed: _deps.onOpenFilter,
        ),
      ],
    );
  }

  Widget _selectionActions(CollectCopy copy) {
    final TextStyle countStyle = TextStyle(
      fontSize: AppTextSize.sm,
      fontWeight: FontWeight.w600,
      color: cmpPaletteOf(context).text,
    );
    return Wrap(
      spacing: AppSpacing.s1,
      runSpacing: AppSpacing.s1,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s2),
          child: Text(
            copy.text('status.selected', <String, Object?>{
              'n': _selectedKeys.length,
            }),
            style: countStyle,
          ),
        ),
        CmpButton(
          label: copy.text('btn.edit_tags'),
          variant: CmpButtonVariant.ghost,
          onPressed: _attachTagToSelection,
        ),
        CmpButton(
          label: copy.text('btn.add_to_collection'),
          variant: CmpButtonVariant.ghost,
          onPressed: _addSelectionToCollection,
        ),
        CmpButton(
          label: copy.text('btn.cancel'),
          variant: CmpButtonVariant.ghost,
          onPressed: _exitSelection,
        ),
      ],
    );
  }

  Widget _toolbar(CollectCopy copy) {
    final String sortLabel =
        '${copy.text('filter.sort')}：${copy.text('set.sort.collected')}';
    return Wrap(
      spacing: AppSpacing.s2,
      runSpacing: AppSpacing.s1,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        _chip(
          CollectFilterChip(
            label: sortLabel,
            selected: true,
            icon: _newestFirst ? Icons.arrow_downward : Icons.arrow_upward,
            onTap: _toggleSort,
          ),
        ),
        CmpTabs(
          items: <CmpTabItem>[
            CmpTabItem(label: copy.text('group.grouped'), value: 'grouped'),
            CmpTabItem(label: copy.text('group.flat'), value: 'flat'),
          ],
          selectedValue: _grouped ? 'grouped' : 'flat',
          onChanged: (String value) => _switchGrouping(value == 'grouped'),
        ),
        _chip(
          CollectFilterChip(
            label: copy.has('btn.view_card') ? copy.text('btn.view_card') : '',
            selected: !_tableView,
            icon: Icons.view_module,
            onTap: () => _switchView(false),
          ),
        ),
        _chip(
          CollectFilterChip(
            label: copy.has('btn.view_table')
                ? copy.text('btn.view_table')
                : '',
            selected: _tableView,
            icon: Icons.table_rows,
            onTap: () => _switchView(true),
          ),
        ),
      ],
    );
  }

  /// 视图切换 / 表头文案：快照缺 key 时返回空串（图标与结构照做），
  /// key 落地后自动显示文字，不抛错、不写死中文。

  Widget _filterRow(CollectCopy copy) {
    final bool noFilter = _sourceTypes.isEmpty && _platforms.isEmpty;
    return Wrap(
      spacing: AppSpacing.s2,
      runSpacing: AppSpacing.s1,
      children: <Widget>[
        _chip(
          CollectFilterChip(
            label: copy.text('nav.chip.all'),
            selected: noFilter,
            onTap: _clearFilters,
          ),
        ),
        for (final SourceType sourceType in const <SourceType>[
          SourceType.favorite,
          SourceType.like,
          SourceType.bookmark,
        ])
          _chip(
            CollectFilterChip(
              label: copy.text(switch (sourceType) {
                SourceType.favorite => 'nav.chip.favorite',
                SourceType.like => 'nav.chip.like',
                SourceType.bookmark => 'nav.chip.bookmark',
              }),
              selected: _sourceTypes.contains(sourceType),
              onTap: () => _toggleSource(sourceType),
            ),
          ),
        for (final Platform platform in Platform.values)
          _chip(
            CollectFilterChip(
              label: cmpPlatformOf(platform).label,
              selected: _platforms.contains(platform),
              onTap: () => _togglePlatform(platform),
            ),
          ),
      ],
    );
  }

  Widget _body(CollectCopy copy) {
    if (_loading && _entries.isEmpty) {
      return const CollectSkeletonList();
    }
    if (_libraryTotal == 0) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            CmpEmptyState(
              title: copy.text('empty.inbox.title'),
              description: copy.text('empty.inbox.desc'),
            ),
            const SizedBox(height: AppSpacing.s3),
            Wrap(
              spacing: AppSpacing.s2,
              runSpacing: AppSpacing.s1,
              children: <Widget>[
                CmpButton(
                  label: copy.text('btn.connect'),
                  variant: CmpButtonVariant.primary,
                  onPressed: _deps.onGoConnect,
                ),
                CmpButton(
                  label: copy.text('btn.import_bookmarks'),
                  onPressed: _deps.onGoImportBookmarks,
                ),
              ],
            ),
          ],
        ),
      );
    }
    if (_entries.isEmpty) {
      final String description = copy.text(
        'status.sync_info',
        <String, Object?>{'time': _syncTimeText, 'count': _libraryTotal},
      );
      return SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: CmpEmptyState(
          title: copy.text('empty.filter_no_match'),
          description: description,
          actionLabel: copy.text('btn.clear_filters'),
          onAction: _clearFilters,
        ),
      );
    }
    if (_tableView) {
      return _tableBody(copy);
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s4,
        0,
        AppSpacing.s4,
        AppSpacing.s6,
      ),
      itemCount: _entries.length,
      itemBuilder: (BuildContext context, int index) {
        final _CollectEntry entry = _entries[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.s2),
          child: _card(copy, entry),
        );
      },
    );
  }

  /// S13 表格视图（CMP-14）：列头 标题 / 来源 / 收藏时间；行高按 DUAL-02
  /// 取 PC 64 / 安卓 72；行序沿用 [_entries] 的同一套排序（切换视图不改值、
  /// 不改顺序）；点行开详情、长按进多选，与卡片视图行为一致。
  Widget _tableBody(CollectCopy copy) {
    final CmpPalette palette = cmpPaletteOf(context);
    final CmpDensityKind kind = CmpDensityScope.kindOf(context);
    final double rowHeight = kind == CmpDensityKind.android
        ? AppDensity.androidRow
        : AppDensity.pcRow;
    final List<List<Widget>> rows = <List<Widget>>[];
    final Set<int> selectedRows = <int>{};
    for (int i = 0; i < _entries.length; i += 1) {
      final _CollectEntry entry = _entries[i];
      if (_selectedKeys.contains(entry.contentKey)) {
        selectedRows.add(i);
      }
      rows.add(<Widget>[
        _tableCell(
          Text(
            entry.primary.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: AppTextSize.bodySm, color: palette.text),
          ),
        ),
        _tableCell(_tableSourceCell(copy, entry)),
        _tableCell(
          Text(
            collectItemTimeLabel(copy, entry.primary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppTextSize.bodySm,
              color: palette.muted,
            ),
          ),
        ),
      ]);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s4,
        0,
        AppSpacing.s4,
        AppSpacing.s6,
      ),
      children: <Widget>[
        CmpTable(
          headers: <String>[
            copy.has('guide.column_title')
                ? copy.text('guide.column_title')
                : '',
            copy.text('guide.field_source'),
            copy.text('guide.field_time'),
          ],
          rowWidgets: rows,
          columnFlex: const <int>[4, 3, 4],
          rowHeight: rowHeight,
          selectedRows: selectedRows,
          onRowTap: (int index) => _openEntry(_entries[index]),
          onRowLongPress: (int index) => _startSelection(_entries[index]),
        ),
      ],
    );
  }

  /// 表格单元格：行高已由 [CmpTable.rowHeight] 约束，这里只做垂直居中。
  Widget _tableCell(Widget child) =>
      Align(alignment: Alignment.centerLeft, child: child);

  /// 来源列：来源标签 + 失效/待确认角标（与卡片上的徽标同口径）。
  Widget _tableSourceCell(CollectCopy copy, _CollectEntry entry) {
    final List<Widget> chips = <Widget>[
      for (final SourceType sourceType in const <SourceType>[
        SourceType.favorite,
        SourceType.like,
        SourceType.bookmark,
      ])
        if (entry.hasSource(sourceType))
          _chip(CollectMetaChip(text: collectSourceLabel(copy, sourceType))),
      if (entry.hasGone)
        _chip(
          CmpStatusChip(tone: CmpChipTone.gone, text: copy.text('status.gone')),
        ),
    ];
    return Wrap(
      spacing: AppSpacing.s1,
      runSpacing: AppSpacing.s1,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: chips,
    );
  }

  Widget _card(CollectCopy copy, _CollectEntry entry) {
    final Item primary = entry.primary;
    final CmpPlatform platform = cmpPlatformOf(primary.platform);
    final List<Widget> stateBadges = <Widget>[];
    for (final SourceType sourceType in const <SourceType>[
      SourceType.favorite,
      SourceType.like,
      SourceType.bookmark,
    ]) {
      if (entry.hasSource(sourceType)) {
        stateBadges.add(
          CollectMetaChip(text: collectSourceLabel(copy, sourceType)),
        );
      }
    }
    if (_deps.changedContentKeys.contains(entry.contentKey)) {
      stateBadges.add(
        CmpStatusChip(
          tone: CmpChipTone.changed,
          text: copy.text('status.changed'),
        ),
      );
    }
    if (entry.hasGone) {
      stateBadges.add(
        CmpStatusChip(tone: CmpChipTone.gone, text: copy.text('status.gone')),
      );
    }
    if (_pendingActionsOf(entry).isNotEmpty) {
      stateBadges.add(
        CmpStatusChip(
          tone: CmpChipTone.pending,
          text: copy.text('status.pending'),
        ),
      );
    }
    final List<Widget> badges = <Widget>[
      for (final Widget badge in stateBadges.take(_maxBadges)) _chip(badge),
      if (stateBadges.length > _maxBadges)
        _chip(CollectMetaChip(text: '+${stateBadges.length - _maxBadges}')),
      _chip(CmpPlatformChip(platform: platform)),
    ];

    final String author = (primary.authorName ?? '').trim();
    final String folder = (primary.sourceFolderName ?? '').trim();
    final String metaText = <String>[
      author.isEmpty ? platform.label : author,
      if (folder.isNotEmpty) folder,
      collectItemTimeLabel(copy, primary),
    ].join(' · ');

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: () => _startSelection(entry),
      child: CmpItemCard(
        title: primary.title,
        metaText: metaText,
        coverUrl: primary.coverUrl,
        gone: entry.hasGone,
        selected: _selectedKeys.contains(entry.contentKey),
        badges: badges,
        footer: CollectEntryOps(
          copy: copy,
          items: entry.items,
          offline: _deps.offline,
          writeCapable: _deps.canWrite(primary.platform),
          pendingActions: _pendingActionsOf(entry),
          onWrite: _write,
          onShare: () => _share(primary),
          onRecheck: _recheck,
        ),
        onOpen: () => _openEntry(entry),
      ),
    );
  }
}
