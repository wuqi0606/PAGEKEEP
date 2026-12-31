import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:fluent_ui/fluent_ui.dart' as f;
import 'package:fluent_ui/fluent_ui.dart';

import 'package:bookmarkhub_android/domain/content/content_source.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/domain/link_add/link_add_models.dart';
import 'package:bookmarkhub_android/domain/link_add/link_add_service.dart';
import 'package:bookmarkhub_android/domain/search/search.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit_repository.dart';
import 'package:bookmarkhub_android/features/inbox/add_link_dialog.dart';
import 'package:bookmarkhub_android/features/inbox/entry_detail_models.dart';
import 'package:bookmarkhub_android/features/inbox/entry_detail_page.dart';
import 'package:bookmarkhub_android/features/inbox/link_add_strings.dart';
import 'package:bookmarkhub_android/features/reader/zhihu_reader_page.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_unit_ui.dart';
import 'package:bookmarkhub_android/features/tags/tag_strings.dart';
import 'package:bookmarkhub_android/ui/strings.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:bookmarkhub_android/ui/v2_strings.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_common.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_icons.dart';

part 'collect_home_view_parts.dart';
part 'collect_home_feed_parts.dart';
part 'collect_home_entry_parts.dart';

/// 收藏箱主屏：简洁单列收藏流（有图右侧缩略图，无图纯文字占满整行）。
class CollectHomePage extends StatefulWidget {
  const CollectHomePage({
    super.key,
    required this.loadEntries,
    this.syncRepository,
    this.linkAddRepository,
    this.searchEntries,
    this.zhihuContentSource,
    this.xiaoheiheContentSource,
    this.xiaohongshuContentSource,
    this.searchRequest,
    this.refreshSignal,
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

  /// 小红书正文内容源（按需抓取 + 离线缓存）；为空时小红书阅读页只显示摘要。
  final ContentSource? xiaohongshuContentSource;

  /// 顶部导航搜索框下发的检索词。
  final ValueListenable<String>? searchRequest;

  /// 外部触发的刷新信号（如新平台登录完成后重新同步收藏箱）。
  final ValueListenable<int>? refreshSignal;

  @override
  State<CollectHomePage> createState() => _CollectHomePageState();
}

class _CollectHomePageState extends State<CollectHomePage> {
  late final Future<List<FavEntry>> Function() _load = widget.loadEntries;

  final TextEditingController _search = TextEditingController();
  final ScrollController _scroll = ScrollController();

  List<FavEntry> _allEntries = <FavEntry>[];
  List<FavEntry> _searchResults = <FavEntry>[];
  List<SyncUnit> _syncUnits = <SyncUnit>[];

  bool _loading = true;
  Object? _loadError;
  String _keyword = '';
  String _platformFilter = '';
  int _sortMode = 0; // 0 最近收藏 / 1 最早收藏 / 2 按标题
  int _mediaFilter = 0; // 0 全部 / 1 只看有图 / 2 只看纯文字
  bool _syncing = false;
  bool _syncFailed = false;
  DateTime? _lastSyncAt;

  /// 数据层检索的结果提示（#221）：只在真被截断时才有。
  List<String> _searchNotices = <String>[];

  @override
  void initState() {
    super.initState();
    widget.searchRequest?.addListener(_onExternalSearch);
    widget.refreshSignal?.addListener(_onRefreshSignal);
    _reload();
  }

  @override
  void didUpdateWidget(covariant CollectHomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.searchRequest != widget.searchRequest) {
      oldWidget.searchRequest?.removeListener(_onExternalSearch);
      widget.searchRequest?.addListener(_onExternalSearch);
    }
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      oldWidget.refreshSignal?.removeListener(_onRefreshSignal);
      widget.refreshSignal?.addListener(_onRefreshSignal);
    }
  }

  @override
  void dispose() {
    widget.searchRequest?.removeListener(_onExternalSearch);
    widget.refreshSignal?.removeListener(_onRefreshSignal);
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onRefreshSignal() {
    if (!mounted || _loading) return;
    unawaited(_reload());
  }

  void _onExternalSearch() {
    final String value = widget.searchRequest?.value.trim() ?? '';
    if (!mounted) return;
    if (value.isEmpty) {
      if (_keyword.isEmpty) return;
      _search.clear();
      unawaited(_searchBy(''));
      return;
    }
    if (_search.text != value) _search.text = value;
    _searchBy(value);
  }

  List<FavEntry> get _entries =>
      _keyword.isEmpty ? _allEntries : _searchResults;

  void _rebuild(VoidCallback fn) => setState(fn);

  /// 按关键词检索（#221）：走数据层；没注入检索器时退回内存过滤。
  Future<void> _searchBy(String keyword) async {
    final String key = keyword.trim();
    if (key.isEmpty) {
      if (!mounted) return;
      setState(() {
        _keyword = '';
        _searchNotices = <String>[];
      });
      return;
    }
    final Future<SearchOutcome> Function(String)? search = widget.searchEntries;
    if (search == null) {
      if (!mounted) return;
      setState(() {
        _searchResults = _allEntries;
        _keyword = key;
        _searchNotices = <String>[];
      });
      return;
    }
    try {
      final SearchOutcome outcome = await search(key);
      if (!mounted) return;
      setState(() {
        _searchResults = outcome.entries;
        _keyword = key;
        _searchNotices = outcome.notices;
        _loadError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _searchResults = _allEntries
            .where((FavEntry entry) => entry.matches(key))
            .toList();
        _keyword = key;
        _searchNotices = <String>[];
      });
    }
  }

  Future<void> _reload() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }
    try {
      final List<FavEntry> entries = await _load();
      if (!mounted) return;
      setState(() {
        _allEntries = entries;
        if (_platformFilter.isNotEmpty &&
            !entries.any(
              (FavEntry entry) => platformFilterKey(entry) == _platformFilter,
            )) {
          _platformFilter = '';
        }
        _loading = false;
        _syncFailed = false;
        _lastSyncAt = DateTime.now();
      });
      unawaited(_loadSyncUnits());
      if (_keyword.isNotEmpty) unawaited(_searchBy(_keyword));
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
        .map(
          (SyncUnit unit) => DetailSyncUnit(
            name: unit.name,
            lastSync: unit.rowSubtitle,
            failed: unit.status == SyncUnitStatus.failed,
            itemCount: unit.itemCount,
          ),
        )
        .toList();
  }

  Future<void> _sync() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      final List<FavEntry> entries = await _load();
      if (!mounted) return;
      setState(() {
        _allEntries = entries;
        _syncing = false;
        _syncFailed = false;
        _lastSyncAt = DateTime.now();
      });
      unawaited(_loadSyncUnits());
      if (_keyword.isNotEmpty) unawaited(_searchBy(_keyword));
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
    showV2Toast(context, linkAddDone.replaceAll('{title}', added.title));
  }

  /// 打开一条已有条目的详情页（去重命中时「去看看」的落点）。
  void _openExistingEntry(FavEntry? entry) {
    if (entry == null || !mounted) return;
    Navigator.of(context).push(
      FluentPageRoute<void>(
        builder: (BuildContext context) => _detailPage(entry),
      ),
    );
  }

  String _entryKey(FavEntry entry) => entry.rowId.isNotEmpty
      ? 'row:${entry.rowId}'
      : '${entry.platformKey}:${entry.id}:${entry.contentType}';

  /// 点击收藏条目：整页进入阅读态（返回后回到收藏流与原来的滚动位置）。
  void _openEntry(FavEntry entry) {
    Navigator.of(context).push(
      FluentPageRoute<void>(
        builder: (BuildContext context) => _detailPage(entry),
      ),
    );
  }

  Widget _detailPage(FavEntry entry) {
    final String pageKey = _entryKey(entry);
    final bool isZhihu = entry.platformKey == 'zhihu' || entry.platform == '知乎';
    final bool isXiaoheihe =
        entry.platformKey == 'xiaoheihe' || entry.platform == '小黑盒';
    final bool isXiaohongshu =
        entry.platformKey == 'xiaohongshu' || entry.platform == '小红书';
    if (isZhihu || isXiaoheihe || isXiaohongshu) {
      return ZhihuReaderPage(
        key: ValueKey<String>('zhihu-reader-$pageKey'),
        entry: entry,
        platform: isXiaohongshu
            ? ReaderPlatform.xiaohongshu
            : (isXiaoheihe ? ReaderPlatform.xiaoheihe : ReaderPlatform.zhihu),
        contentSource: isXiaohongshu
            ? widget.xiaohongshuContentSource
            : (isXiaoheihe
                  ? widget.xiaoheiheContentSource
                  : widget.zhihuContentSource),
        syncUnits: _detailSyncUnitsFor(entry),
      );
    }
    return EntryDetailPage(
      key: ValueKey<String>('entry-detail-$pageKey'),
      entry: EntryDetail(
        title: entry.title,
        platform: entry.platform,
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
  }

  List<FavEntry> get _visibleEntries {
    final List<FavEntry> filtered = _entries.where((FavEntry entry) {
      if (_platformFilter.isNotEmpty &&
          platformFilterKey(entry) != _platformFilter) {
        return false;
      }
      if (_keyword.isNotEmpty && !entry.matches(_keyword)) return false;
      final bool hasCover =
          entry.coverUrl != null && entry.coverUrl!.isNotEmpty;
      if (_mediaFilter == 1 && !hasCover) return false;
      if (_mediaFilter == 2 && hasCover) return false;
      return true;
    }).toList();
    switch (_sortMode) {
      case 1:
        filtered.sort((FavEntry a, FavEntry b) {
          final DateTime? at = a.collectedAt;
          final DateTime? bt = b.collectedAt;
          if (at == null && bt == null) return 0;
          if (at == null) return 1;
          if (bt == null) return -1;
          return at.compareTo(bt);
        });
      case 2:
        filtered.sort((FavEntry a, FavEntry b) => a.title.compareTo(b.title));
      case 0:
      default:
        filtered.sort((FavEntry a, FavEntry b) {
          final DateTime? at = a.collectedAt;
          final DateTime? bt = b.collectedAt;
          if (at == null && bt == null) return 0;
          if (at == null) return 1;
          if (bt == null) return -1;
          return bt.compareTo(at);
        });
    }
    return filtered;
  }

  void _selectPlatform(String key) {
    if (_platformFilter == key) return;
    setState(() => _platformFilter = key);
  }

  String _platformLabelOf(String key) {
    for (final FavEntry entry in _allEntries) {
      if (platformFilterKey(entry) == key) return entry.platform;
    }
    return platformLabels[key] ?? key;
  }

  String _formatTime(DateTime? time) {
    if (time == null) return '时间未知';
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.year}-${two(time.month)}-${two(time.day)} '
        '${two(time.hour)}:${two(time.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final Widget body = Builder(
      builder: (BuildContext context) => _buildPage(context),
    );
    return ensureFluentTheme(context, body);
  }
}
