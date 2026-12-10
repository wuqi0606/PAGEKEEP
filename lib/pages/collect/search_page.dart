/// P-11 搜索页（v0.1）。
///
/// 依据 `docs/implement/pages/P-11-search.md`：
/// - 搜索框：300ms 防抖，输入即搜（失焦/换页即取消未执行的那次，不发请求）；
///   超过 64 字符先截断再提示（fail.query_too_long）；Esc 清空搜索框并轻提示；
///   Ctrl/Cmd + K 把焦点放回搜索框；
/// - 注记：搜索框下方常驻两条并列——字段清单（guide.search_fields：名称/
///   正文/作者/来源夹）与搜索范围「已同步 N 条 · 上次同步时间」（默认/无
///   结果/读取失败三态都可见，不只挂结果页脚）；离线时范围注记换成
///   offline.search + offline.search_range；
/// - 历史：最多 5 条、去重置顶；点一条直接搜；可删单条、可清空（清空前用
///   CMP-02 危险确认弹窗，默认焦点在取消）；
/// - 结果：条目卡片复用 CMP-17 的样式，命中关键词用 primary 色加粗高亮；
/// - 四态：默认（历史/结果）、空（历史空 / 结果空：empty.search.query 回显
///   关键词 + 去同步）、失败（数据层查询异常 → fail.load_retry 横幅 + 重试，
///   不清空用户输入）、离线（横幅说明搜索范围）。
library;

import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/ui/cmp_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'collect_copy.dart';
import 'collect_widgets.dart';

/// 搜索页。
class P11SearchPage extends StatefulWidget {
  /// 创建搜索页。
  ///
  /// [autofocusSearch] 为 true 时进入页面即聚焦搜索框（P-11 规格 DUAL-01
  /// 「进入后自动聚焦」）；[focusRequests] 供宿主在页面已显示时再次要求聚焦
  /// （外壳 Ctrl+K）。两者默认关闭，页面单独使用时行为不变。
  const P11SearchPage({
    super.key,
    required this.deps,
    this.autofocusSearch = false,
    this.focusRequests,
  });

  /// 页面依赖。
  final CollectDeps deps;

  /// 进入页面后是否自动聚焦搜索框。
  final bool autofocusSearch;

  /// 宿主再次要求聚焦的计数（变化即聚焦搜索框）。
  final ValueListenable<int>? focusRequests;

  @override
  State<P11SearchPage> createState() => _P11SearchPageState();
}

class _P11SearchPageState extends State<P11SearchPage> {
  static const int _maxQueryLength = 64;
  static const Duration _debounceDelay = Duration(milliseconds: 300);
  static const int _resultLimit = 100;

  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  Timer? _debounce;

  CollectCopy get _copy => widget.deps.copy;
  CollectDeps get _deps => widget.deps;

  late final SearchHistory _history =
      _deps.searchHistory ?? InMemorySearchHistory();

  List<String> _historyEntries = const <String>[];
  String _query = '';
  List<Item> _results = const <Item>[];
  bool _loading = false;
  bool _tooLong = false;
  bool _loadFailed = false;
  int _libraryTotal = 0;

  @override
  void initState() {
    super.initState();
    _refreshHistory();
    _loadLibraryTotal();
    widget.focusRequests?.addListener(_focusSearchField);
    if (widget.autofocusSearch) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _focusSearchField());
    }
  }

  @override
  void dispose() {
    widget.focusRequests?.removeListener(_focusSearchField);
    _debounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  /// 聚焦搜索框（自动聚焦与宿主 Ctrl+K 共用）。
  void _focusSearchField() {
    if (!mounted) {
      return;
    }
    _focusNode.requestFocus();
  }

  Future<void> _loadLibraryTotal() async {
    try {
      final ItemPage page = await _deps.graph.items.query(
        const ItemQuery(limit: 1),
      );
      if (!mounted) {
        return;
      }
      setState(() => _libraryTotal = page.total);
    } on Object {
      if (mounted) {
        setState(() => _loadFailed = true);
      }
    }
  }

  void _refreshHistory() {
    _historyEntries = _history.entries;
    if (mounted) {
      setState(() {});
    }
  }

  void _onChanged(String value) {
    setState(() => _tooLong = false);
    if (value.length > _maxQueryLength) {
      _controller.text = value.substring(0, _maxQueryLength);
      _controller.selection = const TextSelection.collapsed(
        offset: _maxQueryLength,
      );
      setState(() => _tooLong = true);
    }
    _debounce?.cancel();
    final String trimmed = _controller.text.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _query = '';
        _results = const <Item>[];
        _loading = false;
      });
      return;
    }
    _debounce = Timer(_debounceDelay, () => _runSearch(trimmed));
  }

  Future<void> _runSearch(String keyword) async {
    setState(() => _loading = true);
    try {
      final ItemPage page = await _deps.graph.items.query(
        ItemQuery(keyword: keyword, limit: _resultLimit),
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _loadFailed = false;
        _query = keyword;
        _results = page.items;
      });
      await _history.record(keyword);
      _refreshHistory();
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

  void _searchNow(String keyword) {
    _debounce?.cancel();
    _controller.text = keyword;
    _controller.selection = TextSelection.collapsed(offset: keyword.length);
    _runSearch(keyword);
  }

  void _clearSearch() {
    _debounce?.cancel();
    _controller.clear();
    _focusNode.requestFocus();
    setState(() {
      _query = '';
      _results = const <Item>[];
      _loading = false;
      _tooLong = false;
    });
    CmpToast.show(context, _copy.text('toast.cleared_search'));
  }

  Future<void> _confirmClearHistory() async {
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => CmpConfirmDialog(
        title: _copy.text('btn.clear_history'),
        body: _copy.text('dialog.clear_history.body'),
        confirmLabel: _copy.text('btn.clear_history'),
        cancelLabel: _copy.text('btn.cancel'),
        danger: true,
        onCancel: () => Navigator.of(context).pop(),
        onConfirm: () {
          // CmpConfirmDialog 的按钮会先关弹窗再回调，这里不要再 pop 一次
          // （否则会把宿主页面路由也弹掉）。
          _history.clear();
          _refreshHistory();
        },
      ),
    );
  }

  void _removeHistory(String keyword) {
    _history.remove(keyword);
    _refreshHistory();
  }

  void _retry() {
    if (_query.isNotEmpty) {
      _runSearch(_query);
    } else {
      _loadLibraryTotal();
    }
  }

  String get _syncTimeText {
    final String text = formatCollectMoment(_deps.lastSyncedAt);
    return text.isEmpty ? _copy.text('status.time_unknown') : text;
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): _clearSearch,
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            _focusNode.requestFocus,
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true):
            _focusNode.requestFocus,
      },
      child: Focus(
        autofocus: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.s4,
                AppSpacing.s3,
                AppSpacing.s4,
                AppSpacing.s2,
              ),
              child: _searchHeader(),
            ),
            // 范围注记常驻在搜索框下方（#58 M8）：默认、无结果、读取失败三态
            // 都能看到「只搜本机已同步数据」与上次同步时间，不只挂在结果页脚。
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.s4,
                0,
                AppSpacing.s4,
                AppSpacing.s2,
              ),
              child: _rangeNote(),
            ),
            if (_deps.offline)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),
                child: CmpBanner(
                  tone: CmpBannerTone.warn,
                  message: _copy.text('offline.search'),
                ),
              ),
            if (_tooLong)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.s4,
                  AppSpacing.s2,
                  AppSpacing.s4,
                  0,
                ),
                child: CmpBanner(
                  tone: CmpBannerTone.warn,
                  message: _copy.text('fail.query_too_long'),
                ),
              ),
            if (_loadFailed)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.s4,
                  AppSpacing.s2,
                  AppSpacing.s4,
                  0,
                ),
                child: CmpBanner(
                  tone: CmpBannerTone.error,
                  message: _copy.text('fail.load_retry'),
                  actionLabel: _copy.text('btn.retry'),
                  onAction: _retry,
                ),
              ),
            if (_loading) const LinearProgressIndicator(minHeight: 2),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget _searchHeader() {
    return Row(
      children: <Widget>[
        Expanded(
          child: TextField(
            key: const ValueKey<String>('search-field'),
            controller: _controller,
            focusNode: _focusNode,
            onChanged: _onChanged,
            textInputAction: TextInputAction.search,
            style: TextStyle(fontSize: AppTextSize.body),
            decoration: InputDecoration(
              hintText: _copy.text('nav.search'),
              isDense: true,
              border: const OutlineInputBorder(),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.s2),
        CmpButton(
          label: _copy.text('btn.cancel'),
          variant: CmpButtonVariant.ghost,
          onPressed: _clearSearch,
        ),
      ],
    );
  }

  Widget _body() {
    final CollectCopy copy = _copy;
    if (_query.isEmpty) {
      return _historyBlock(copy);
    }
    if (_results.isEmpty) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: CmpEmptyState(
          // 有输入关键词的无结果态用 empty.search.query（带 {q} 回显），
          // 替代通用 empty.search.title（#62 文案说明）。
          title: copy.text('empty.search.query', <String, Object?>{
            'q': _query,
          }),
          description: copy.text('empty.search.desc'),
          actionLabel: copy.text('btn.go_sync'),
          onAction: _deps.onGoSync,
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),
      itemCount: _results.length,
      itemBuilder: (BuildContext context, int index) {
        final Item item = _results[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.s2),
          child: _resultRow(copy, item),
        );
      },
    );
  }

  /// 搜索范围与字段清单注记：先给「搜哪些字段」（guide.search_fields），
  /// 再给本机已同步条数 + 上次同步时间（离线换成离线口径）；两条常驻并列，
  /// 默认/无结果/读取失败三态都可见。
  Widget _rangeNote() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        CmpNote(text: _copy.text('guide.search_fields')),
        const SizedBox(height: AppSpacing.s1),
        CmpNote(
          text: _copy.text(
            _deps.offline ? 'offline.search_range' : 'guide.search_range',
            <String, Object?>{'n': _libraryTotal, 'time': _syncTimeText},
          ),
        ),
      ],
    );
  }

  Widget _historyBlock(CollectCopy copy) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  copy.text('nav.history_title'),
                  style: TextStyle(
                    fontSize: AppTextSize.bodySm,
                    fontWeight: FontWeight.w600,
                    color: cmpPaletteOf(context).text,
                  ),
                ),
              ),
              if (_historyEntries.isNotEmpty)
                CmpButton(
                  label: copy.text('btn.clear_history'),
                  variant: CmpButtonVariant.ghost,
                  onPressed: _confirmClearHistory,
                ),
            ],
          ),
          if (_historyEntries.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s2),
              child: Text(
                copy.text('empty.history'),
                style: TextStyle(
                  fontSize: AppTextSize.bodySm,
                  color: cmpPaletteOf(context).muted,
                ),
              ),
            )
          else
            for (final String keyword in _historyEntries)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.s1),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: InkWell(
                        onTap: () => _searchNow(keyword),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.s2,
                            vertical: AppSpacing.s2,
                          ),
                          child: Text(
                            keyword,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: AppTextSize.bodySm),
                          ),
                        ),
                      ),
                    ),
                    CmpButton(
                      label: copy.text('btn.delete_history'),
                      variant: CmpButtonVariant.ghost,
                      onPressed: () => _removeHistory(keyword),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  /// 结果行：CMP-15 行（行高 PC 64 / 安卓 72，标题单行省略，见 DUAL-02）。
  /// 高亮走 CmpRow 的 titleWidget 槽位；来源/平台/时间放副标题行。
  Widget _resultRow(CollectCopy copy, Item item) {
    final CmpPalette palette = cmpPaletteOf(context);
    final bool gone = item.status == ItemStatus.gone;
    return CmpRow(
      onTap: () => _deps.onOpenDetail?.call(item.id),
      title: item.title,
      titleWidget: CollectHighlightedText(
        text: item.title,
        highlight: _query,
        maxLines: 1,
        style: TextStyle(
          fontSize: AppTextSize.body,
          height: AppLineHeight.body / AppTextSize.body,
          fontWeight: FontWeight.w500,
          color: gone ? palette.muted : palette.text,
          decoration: gone ? TextDecoration.lineThrough : null,
        ),
      ),
      subtitleWidget: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          CollectMetaChip(text: collectSourceLabel(copy, item.sourceType)),
          const SizedBox(width: AppSpacing.s2),
          CmpPlatformChip(platform: cmpPlatformOf(item.platform)),
          const SizedBox(width: AppSpacing.s2),
          Flexible(
            child: Text(
              collectItemTimeLabel(copy, item),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: AppTextSize.xs, color: palette.muted),
            ),
          ),
        ],
      ),
    );
  }
}
