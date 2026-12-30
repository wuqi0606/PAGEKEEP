import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:bookmarkhub_android/domain/content/content_source.dart';
import 'package:bookmarkhub_android/features/reader/zhihu_reader_page.dart';
import 'package:bookmarkhub_android/features/reader/zhihu_reader_strings.dart';
import 'package:bookmarkhub_android/features/inbox/entry_detail_models.dart';
import 'package:bookmarkhub_android/features/inbox/entry_detail_page.dart';
import 'package:bookmarkhub_android/features/inbox/link_add_strings.dart';
import 'package:bookmarkhub_android/domain/link_add/link_add_models.dart';
import 'package:bookmarkhub_android/domain/link_add/link_add_service.dart';
import 'package:bookmarkhub_android/features/inbox/add_link_dialog.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/domain/search/search.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit_repository.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_unit_ui.dart';
import 'package:bookmarkhub_android/features/tags/tag_strings.dart';
import 'package:bookmarkhub_android/ui/theme/app_theme.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/widgets/cmp.dart';
import 'package:bookmarkhub_android/ui/strings.dart';

part 'collect_home_view_parts.dart';

/// 收藏箱主屏：搜索栏 + 卡片/表格切换 + 同步横幅 + 条目列表。
class CollectHomePage extends StatefulWidget {
  const CollectHomePage({
    super.key,
    required this.loadEntries,
    this.syncRepository,
    this.linkAddRepository,
    this.searchEntries,
    this.zhihuContentSource,
    this.xiaoheiheContentSource,
  });

  /// 收藏箱数据加载器（由组合根注入：同步并读取库）。
  final Future<List<FavEntry>> Function() loadEntries;

  /// 同步单元仓库；用于详情页展示真实同步单元，不传则详情页不显示单元信息。
  final SyncUnitRepository? syncRepository;

  /// 手动添加链接的存储（#199）；为空则不显示「添加链接」入口。
  final LinkAddRepository? linkAddRepository;

  /// 数据层检索（#221）；为空则退回对已加载列表做内存过滤。
  final Future<SearchOutcome> Function(String keyword)? searchEntries;

  /// 知乎正文内容源（按需抓取 + 离线缓存）；为空时知乎阅读页只显示摘要。
  final ContentSource? zhihuContentSource;

  /// 小黑盒正文内容源（按需抓取 + 离线缓存）；为空时小黑盒阅读页只显示摘要。
  final ContentSource? xiaoheiheContentSource;

  @override
  State<CollectHomePage> createState() => _CollectHomePageState();
}

class _CollectHomePageState extends State<CollectHomePage> {
  late final Future<List<FavEntry>> Function() _load = widget.loadEntries;

  final TextEditingController _search = TextEditingController();
  final ScrollController _cardScroll = ScrollController();
  final ScrollController _tableScroll = ScrollController();

  List<FavEntry> _entries = <FavEntry>[];
  List<SyncUnit> _syncUnits = <SyncUnit>[];
  bool _loading = true;
  Object? _loadError;
  String _keyword = '';
  String _platformFilter = '';
  bool _cardView = true;
  String? _selectedKey;
  bool _syncing = false;
  bool _syncFailed = false;
  DateTime? _lastSyncAt;
  double _cardOffset = 0;
  double _tableOffset = 0;

  /// 数据层检索的结果提示（#221）：**只在真被截断时才有**，不是常驻提示。
  List<String> _searchNotices = <String>[];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _search.dispose();
    _cardScroll.dispose();
    _tableScroll.dispose();
    super.dispose();
  }

  /// 按关键词检索（#221）：走数据层；没注入检索器时退回内存过滤。
  void _rebuild(VoidCallback fn) => setState(fn);

  Future<void> _searchBy(String keyword) async {
    final String key = keyword.trim();
    if (key.isEmpty) {
      setState(() {
        _keyword = '';
        _searchNotices = <String>[];
      });
      return;
    }
    final Future<SearchOutcome> Function(String)? search = widget.searchEntries;
    if (search == null) {
      setState(() {
        _keyword = key;
        _searchNotices = <String>[];
      });
      return;
    }
    try {
      final SearchOutcome outcome = await search(key);
      if (!mounted) return;
      setState(() {
        _entries = outcome.entries;
        _keyword = key;
        _searchNotices = outcome.notices;
        _loading = false;
        _loadError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _keyword = key;
        _searchNotices = <String>[];
      });
    }
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final List<FavEntry> entries = await _load();
      if (!mounted) return;
      setState(() {
        _entries = entries;
        if (_platformFilter.isNotEmpty &&
            !entries.any(
                (FavEntry entry) => platformFilterKey(entry) == _platformFilter)) {
          _platformFilter = '';
        }
        _loading = false;
        _syncFailed = false;
        _lastSyncAt = DateTime.now();
      });
      unawaited(_loadSyncUnits());
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error;
        _syncFailed = true;
      });
    }
  }

  Future<void> _loadSyncUnits() async {
    final SyncUnitRepository? repository = widget.syncRepository;
    if (repository == null) return;
    try {
      final List<SyncUnit> units = await repository.loadUnits();
      if (!mounted) return;
      setState(() => _syncUnits = units);
    } catch (_) {
      // 同步单元读取失败不影响收藏箱主体展示。
    }
  }

  List<DetailSyncUnit> _detailSyncUnitsFor(FavEntry entry) {
    final String platformKey = platformFilterKey(entry);
    return _syncUnits
        .where((SyncUnit unit) {
          final bool samePlatform = entry.platformKey.isNotEmpty
              ? unit.platform.name == entry.platformKey
              : unit.platform.label == entry.platform ||
                  platformKey == entry.platform;
          if (!samePlatform) return false;
          if (entry.sourceFolderId.isNotEmpty) {
            return unit.folderId == entry.sourceFolderId;
          }
          if (entry.sourceFolderName.isNotEmpty) {
            return unit.folderName == entry.sourceFolderName;
          }
          return true;
        })
        .map((SyncUnit unit) => DetailSyncUnit(
              name: unit.name,
              lastSync: unit.rowSubtitle,
              failed: unit.status == SyncUnitStatus.failed,
            ))
        .toList();
  }

  Future<void> _sync() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      final List<FavEntry> entries = await _load();
      if (!mounted) return;
      setState(() {
        _entries = entries;
        _syncing = false;
        _syncFailed = false;
        _lastSyncAt = DateTime.now();
      });
      unawaited(_loadSyncUnits());
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _syncing = false;
        _syncFailed = true;
      });
    }
  }

  /// 「添加链接」：手动把平台收藏收进来（#199）。
  Future<void> _openAddLink() async {
    final LinkAddRepository? repository = widget.linkAddRepository;
    if (repository == null) return;
    final FavEntry? added = await showDialog<FavEntry>(
      context: context,
      builder: (BuildContext context) => AddLinkDialog(
        service: LinkAddService(repository),
        onOpenExisting: _openExistingEntry,
      ),
    );
    if (added == null || !mounted) return;
    await _reload();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(linkAddDone.replaceAll('{title}', added.title))),
    );
  }

  /// 打开一条已有条目的详情页（去重命中时「去看看」的落点）。
  void _openExistingEntry(FavEntry? entry) {
    if (entry == null || !mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => _detailPage(entry),
      ),
    );
  }

  String _entryKey(FavEntry entry) => entry.rowId.isNotEmpty
      ? 'row:${entry.rowId}'
      : '${entry.platformKey}:${entry.id}:${entry.contentType}';

  /// 点击收藏箱条目：宽屏在右侧阅读区打开，再点同一条取消选中；
  /// 窄屏/中屏整页进入详情页。
  void _openEntry(FavEntry entry) {
    final String key = _entryKey(entry);
    final bool wide = MediaQuery.sizeOf(context).width >= kCmpWideBreakpoint;
    if (wide) {
      setState(() => _selectedKey = _selectedKey == key ? null : key);
      return;
    }
    setState(() => _selectedKey = key);
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => _detailPage(entry),
      ),
    );
  }

  void _clearSelection() {
    if (_selectedKey == null) return;
    setState(() => _selectedKey = null);
  }

  Widget _detailPage(FavEntry entry,
      {bool embedded = false, VoidCallback? onClose}) {
    final String pageKey = _entryKey(entry);
    final bool isZhihu = entry.platformKey == 'zhihu' || entry.platform == '知乎';
    final bool isXiaoheihe =
        entry.platformKey == 'xiaoheihe' || entry.platform == '小黑盒';
    if (isZhihu || isXiaoheihe) {
      return ZhihuReaderPage(
        key: ValueKey<String>('zhihu-reader-$pageKey'),
        entry: entry,
        platform:
            isXiaoheihe ? ReaderPlatform.xiaoheihe : ReaderPlatform.zhihu,
        contentSource:
            isXiaoheihe ? widget.xiaoheiheContentSource : widget.zhihuContentSource,
        syncUnits: _detailSyncUnitsFor(entry),
        embedded: embedded,
        onClose: embedded ? onClose : null,
      );
    }
    final Widget detail = EntryDetailPage(
      key: ValueKey<String>('entry-detail-$pageKey'),
      embedded: embedded,
      entry: EntryDetail(
        title: entry.title,
        platform: entry.platform,
        // 标记从 FavEntry 传下去（#231 §5.2 第二根线）；rowId 供改标题定位到库行。
        titleMissing: entry.titleMissing,
        rowId: entry.rowId,
        author: entry.authorName,
        summary: entry.summary,
        coverUrl: entry.coverUrl,
        collectedAt: entry.collectedAt,
        timeUnknown: entry.collectedAt == null,
        sourceFolder: entry.sourceFolderName,
        syncUnits: _detailSyncUnitsFor(entry),
      ),
    );
    if (!embedded || onClose == null) return detail;
    final CmpPalette p = cmpPaletteOf(context);
    return ColoredBox(
      color: p.surface,
      child: Column(
        children: <Widget>[
          Container(
            height: 54,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: p.line)),
            ),
            child: Row(
              children: <Widget>[
                Icon(Icons.bookmark_rounded, size: 18, color: p.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    entry.title.isEmpty ? itemPlaceholderTitle : entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppTextSize.body,
                      fontWeight: FontWeight.w600,
                      color: p.text,
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey<String>('reader-close-button'),
                  tooltip: zhihuReaderCloseTooltip,
                  onPressed: onClose,
                  icon: Icon(Icons.close_rounded, size: 20, color: p.text),
                ),
              ],
            ),
          ),
          Expanded(child: detail),
        ],
      ),
    );
  }

  void _switchView(bool card) {
    if (card == _cardView) return;
    _cardOffset = _cardScroll.hasClients ? _cardScroll.offset : _cardOffset;
    _tableOffset = _tableScroll.hasClients ? _tableScroll.offset : _tableOffset;
    setState(() => _cardView = card);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ScrollController controller = card ? _cardScroll : _tableScroll;
      final double target = card ? _cardOffset : _tableOffset;
      if (controller.hasClients && controller.offset != target) {
        controller.jumpTo(target);
      }
    });
  }

  List<FavEntry> get _visibleEntries => _entries
      .where((FavEntry entry) =>
          (_platformFilter.isEmpty ||
              platformFilterKey(entry) == _platformFilter) &&
          entry.matches(_keyword))
      .toList();

  /// 收藏箱页头/列表头部显示的数量：筛选时显示「命中 / 全部」。
  String? get _countText {
    if (_loading || _loadError != null || _entries.isEmpty) return null;
    final int visible = _visibleEntries.length;
    if (_platformFilter.isEmpty && _keyword.isEmpty) {
      return inboxCountText(_entries.length);
    }
    return inboxFilteredCountText(visible, _entries.length);
  }

  void _selectPlatform(String key) {
    if (_platformFilter == key) return;
    setState(() {
      _platformFilter = key;
      final FavEntry? selected = _selectedEntry;
      if (selected != null &&
          key.isNotEmpty &&
          platformFilterKey(selected) != key) {
        _selectedKey = null;
      }
    });
  }

  String _platformLabelOf(String key) {
    for (final FavEntry entry in _entries) {
      if (platformFilterKey(entry) == key) {
        return entry.platform;
      }
    }
    return platformLabels[key] ?? key;
  }

  Widget _buildPlatformFilter(BuildContext context) {
    if (_entries.isEmpty) return const SizedBox.shrink();
    final CmpPalette p = cmpPaletteOf(context);
    final Map<String, int> counts = <String, int>{};
    for (final FavEntry entry in _entries) {
      final String key = platformFilterKey(entry);
      counts[key] = (counts[key] ?? 0) + 1;
    }
    final List<String> keys = counts.keys.toList()
      ..sort((String a, String b) {
        const List<String> order = <String>[
          'bilibili',
          'zhihu',
          'xiaoheihe',
          'xiaohongshu',
          'tieba',
          'browser',
        ];
        final int ai = order.indexOf(a);
        final int bi = order.indexOf(b);
        if (ai >= 0 && bi >= 0) return ai.compareTo(bi);
        if (ai >= 0) return -1;
        if (bi >= 0) return 1;
        return a.compareTo(b);
      });
    Widget chip({
      required String key,
      required String label,
      required int count,
      required bool selected,
    }) {
      return Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(
          key: ValueKey<String>('platform-filter-$key'),
          label: Text('$label $count'),
          selected: selected,
          onSelected: (_) => _selectPlatform(key == 'all' ? '' : key),
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          labelStyle: TextStyle(
            fontSize: AppTextSize.sm,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? p.primary : p.muted,
          ),
          selectedColor: p.primarySoft,
          backgroundColor: p.surface2,
          side: BorderSide(color: selected ? p.primary : p.line),
        ),
      );
    }

    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: <Widget>[
          chip(
            key: 'all',
            label: platformFilterAll,
            count: _entries.length,
            selected: _platformFilter.isEmpty,
          ),
          for (final String key in keys)
            chip(
              key: key,
              label: _platformLabelOf(key),
              count: counts[key] ?? 0,
              selected: _platformFilter == key,
            ),
        ],
      ),
    );
  }

  String _formatTime(DateTime? time) {
    if (time == null) return '时间未知';
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.year}-${two(time.month)}-${two(time.day)} '
        '${two(time.hour)}:${two(time.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool wide = constraints.maxWidth >= kCmpWideBreakpoint;
            final bool narrow = constraints.maxWidth < kCmpRailBreakpoint;
            final FavEntry? selected = _selectedEntry;
            if (wide) {
              return _buildWideWorkspace(context, constraints, selected);
            }
            return CmpPageBody(
              padding: EdgeInsets.fromLTRB(
                narrow ? AppSpacing.s4 : AppSpacing.s6,
                narrow ? AppSpacing.s3 : AppSpacing.s5,
                narrow ? AppSpacing.s4 : AppSpacing.s6,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  CmpPageHeader(
                    title: navInbox,
                    subtitle: _countText,
                    actions: <Widget>[
                      if (!_loading && _loadError == null)
                        _buildSyncBanner(context),
                    ],
                  ),
                  if (narrow) ...<Widget>[
                    _buildSearchBar(context),
                    const SizedBox(height: AppSpacing.s2),
                    _buildPlatformFilter(context),
                    const SizedBox(height: AppSpacing.s2),
                    Row(
                      children: <Widget>[
                        _buildViewToggle(context),
                        const Spacer(),
                        if (widget.linkAddRepository != null)
                          _buildAddButton(context, compact: true),
                      ],
                    ),
                  ] else ...<Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 360),
                            child: _buildSearchBar(context),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s2),
                        _buildViewToggle(context),
                        if (widget.linkAddRepository != null) ...<Widget>[
                          const SizedBox(width: AppSpacing.s2),
                          _buildAddButton(context, compact: false),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s2),
                    _buildPlatformFilter(context),
                  ],
                  if (_searchNotices.isNotEmpty) ...<Widget>[
                    const SizedBox(height: AppSpacing.s2),
                    _buildSearchNotice(context),
                  ],
                  const SizedBox(height: AppSpacing.s3),
                  Expanded(child: _buildListArea(context)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// 宽屏阅读工作区：左侧收藏列表（窄栏） + 右侧阅读区（主舞台）。
}
