import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_common.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_icons.dart';

// ── 文案（逐字照 #155《条目详情三tab与内容浏览业务口径》）────────

const String emptyUnitTitle = '这个收藏夹还没有内容';
const String emptyUnitDesc = '可能在平台侧是空的，或还没同步';
const String btnBackToTop = '回到顶部';
const String btnPrevPage = '上一页';
const String btnNextPage = '下一页';
const String noMoreItems = '没有更多了';
const String btnReportIssue = '反馈给开发者';
const String btnRelogin = '重新登录';
const String refreshRunning = '正在刷新…';
const String toastRefreshOk = '已是最新';

// ── 本文件界面用到的通用文案键（#241 收口：界面中文一律按名引用）──────────

/// `btn.retry`：加载失败后的重试。
const String btnRetry = '重试';

/// `unit.my_folders`：我的收藏夹页标题。
const String unitMyFolders = '我的收藏夹';

// ── #252：带占位符的文案常量（值逐字等于 copy/ui-strings.json 的登记文案）──

/// `unit.refreshed`：刷新成功提示。
const String unitRefreshed = '已刷新 · 新增 {added} 条';

String toastRefreshUpdated(int added) =>
    unitRefreshed.replaceAll('{added}', '$added');

/// `fail.refresh_reason`：刷新失败原因前缀。
const String failRefreshReason = '刷新失败：{reason}';

String failRefresh(String reason) =>
    failRefreshReason.replaceAll('{reason}', reason);

/// `fail.unreachable_check_network`：连不上平台。
const String failUnreachableCheckNetwork = '连不上{platform}，检查网络后再试';

String failFoldersNetwork(String platform) =>
    failUnreachableCheckNetwork.replaceAll('{platform}', platform);

/// `fail.auth_expired_read_folders`：登录过期读不到收藏夹。
const String failAuthExpiredReadFolders = '{platform} 的登录已过期，需要重新登录才能读收藏夹';

String failFoldersLogin(String platform) =>
    failAuthExpiredReadFolders.replaceAll('{platform}', platform);

/// `fail.rate_limited_30min_polite`：平台限流（客气版）。
const String failRateLimited30minPolite = '{platform} 暂时限制了访问，请过 30 分钟再试';

String failFoldersLimit(String platform) =>
    failRateLimited30minPolite.replaceAll('{platform}', platform);

/// `fail.folder_structure_changed_detail`：平台收藏夹结构变了。
const String failFolderStructureChangedDetail =
    '{platform} 的收藏夹结构变了，我们这边需要适配。这不是你的网络问题';

String failFoldersChanged(String platform) =>
    failFolderStructureChangedDetail.replaceAll('{platform}', platform);

/// `unit.pager_page`：分页指示（无总数）。
const String unitPagerPage = '第 {page} 页';

/// `unit.pager_page_total`：分页指示（带总数）。
const String unitPagerPageTotal = '第 {page}/{total} 页';

String pageIndicator(int page, int? total) => total == null
    ? unitPagerPage.replaceAll('{page}', '$page')
    : unitPagerPageTotal
          .replaceAll('{page}', '$page')
          .replaceAll('{total}', '$total');

/// 列表失败四类（判定顺序：登录失效 → 无网络 → 平台限流 → 平台改版）。
enum FoldersFailure { login, network, limited, changed }

extension FoldersFailureInfo on FoldersFailure {
  String message(String platform) {
    switch (this) {
      case FoldersFailure.network:
        return failFoldersNetwork(platform);
      case FoldersFailure.login:
        return failFoldersLogin(platform);
      case FoldersFailure.limited:
        return failFoldersLimit(platform);
      case FoldersFailure.changed:
        return failFoldersChanged(platform);
    }
  }

  /// 刷新失败横幅里的简短原因。
  String get shortReason {
    switch (this) {
      case FoldersFailure.network:
        return '网络错误';
      case FoldersFailure.login:
        return '登录已过期';
      case FoldersFailure.limited:
        return '平台限制';
      case FoldersFailure.changed:
        return '收藏夹结构变化';
    }
  }
}

class FoldersException implements Exception {
  const FoldersException(this.kind);

  final FoldersFailure kind;
}

// ── 单元内容列表（页码分页）────────────────────────────────────────

class UnitPageData {
  const UnitPageData({required this.titles, this.totalPages});

  final List<String> titles;

  /// 平台不给总数时为 null，页码只显示「第 n 页」。
  final int? totalPages;
}

typedef UnitPageLoader = Future<UnitPageData> Function(int page);

class UnitContentPage extends StatefulWidget {
  const UnitContentPage({
    super.key,
    required this.title,
    required this.loader,
    this.platform = 'B站',
    this.onReportIssue,
  });

  /// 页大小写死 20（#155 §4.1，与平台契约 ps=20 一致）。
  static const int pageSize = 20;

  final String title;
  final UnitPageLoader loader;
  final String platform;
  final VoidCallback? onReportIssue;

  @override
  State<UnitContentPage> createState() => _UnitContentPageState();
}

class _UnitContentPageState extends State<UnitContentPage> {
  final ScrollController _scroll = ScrollController();

  int _page = 1;
  int _requestedPage = 1;
  List<String> _items = <String>[];
  int? _totalPages;
  bool _loading = true;
  bool _hasNext = false;
  FoldersFailure? _failure;
  bool _showBackToTop = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final bool show =
          _scroll.hasClients &&
          _scroll.offset > 2 * _scroll.position.viewportDimension;
      if (show != _showBackToTop) setState(() => _showBackToTop = show);
    });
    _load(1);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load(int page) async {
    setState(() {
      _loading = true;
      _failure = null;
      _requestedPage = page;
    });
    try {
      final UnitPageData data = await widget.loader(page);
      if (!mounted) return;
      setState(() {
        _page = page;
        _items = data.titles;
        _totalPages = data.totalPages;
        _hasNext = data.totalPages == null
            ? data.titles.length >= UnitContentPage.pageSize
            : page < data.totalPages!;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failure = error is FoldersException
            ? error.kind
            : FoldersFailure.changed;
      });
    }
  }

  void _backToTop() {
    _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> children = <Widget>[
      if (_failure != null) _buildFailureBanner(context, _failure!),
      Expanded(child: _buildBody(context)),
      if (!_loading && _items.isNotEmpty) _buildPager(context),
    ];
    return V2Scaffold(
      backgroundColor: V2Palette.of(context).bg,
      appBar: V2AppBar(
        backgroundColor: V2Palette.of(context).bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(widget.title),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(children: children),
        ),
      ),
      floatingActionButton: _showBackToTop
          ? FilledButton(
              style: v2ButtonStyle(
                background: V2Palette.of(context).primary,
                foreground: Colors.white,
                radius: BorderRadius.circular(24),
              ),
              onPressed: _backToTop,
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(V2Icons.up, size: 16),
                  SizedBox(width: 6),
                  Text(btnBackToTop),
                ],
              ),
            )
          : null,
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return ListView.builder(
        itemCount: 6,
        itemBuilder: (BuildContext context, int index) =>
            const ListTile(title: ProgressBar()),
      );
    }
    if (_items.isEmpty) {
      return const V2EmptyState(
        icon: V2Icons.inbox,
        title: emptyUnitTitle,
        description: emptyUnitDesc,
      );
    }
    final V2Palette p = V2Palette.of(context);
    return ListView.separated(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, AppSpacing.s6),
      itemCount: _items.length,
      separatorBuilder: (BuildContext context, int index) =>
          const SizedBox(height: 10),
      itemBuilder: (BuildContext context, int index) => V2Card(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: ListTile(
          leading: Icon(V2Icons.bookmarks, size: 18, color: p.primary),
          title: Text(
            _items[index],
            style: TextStyle(fontSize: 13, color: p.text),
          ),
        ),
      ),
    );
  }

  Widget _buildPager(BuildContext context) {
    final bool atEnd = !_hasNext;
    final V2Palette palette = V2Palette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s2,
      ),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: palette.border)),
      ),
      child: Row(
        children: <Widget>[
          Button(
            onPressed: _page > 1 ? () => _load(_page - 1) : null,
            child: const Text(btnPrevPage),
          ),
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    pageIndicator(_page, _totalPages),
                    style: TextStyle(
                      fontSize: AppTextSize.bodySm,
                      color: palette.muted,
                    ),
                  ),
                  if (atEnd)
                    Text(
                      noMoreItems,
                      style: TextStyle(
                        fontSize: AppTextSize.xs,
                        color: palette.muted,
                      ),
                    ),
                ],
              ),
            ),
          ),
          Button(
            onPressed: atEnd ? null : () => _load(_page + 1),
            child: const Text(btnNextPage),
          ),
        ],
      ),
    );
  }

  Widget _buildFailureBanner(BuildContext context, FoldersFailure failure) {
    final String? action =
        failure == FoldersFailure.network || failure == FoldersFailure.changed
        ? btnRetry
        : failure == FoldersFailure.login
        ? btnRelogin
        : null;
    final List<Widget> rows = <Widget>[
      V2Banner(
        message: failure.message(widget.platform),
        tone: V2Tone.danger,
        actionLabel: action,
        onAction: action == null ? null : () => _load(_requestedPage),
      ),
      if (failure == FoldersFailure.changed)
        Align(
          alignment: Alignment.centerLeft,
          child: Button(
            onPressed: widget.onReportIssue,
            child: const Text(btnReportIssue),
          ),
        ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s4,
        AppSpacing.s2,
        AppSpacing.s4,
        AppSpacing.s1,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: rows,
      ),
    );
  }
}

// ── 我的收藏夹（失败分层 + 下拉刷新三态）──────────────────────────

typedef FoldersLoader = Future<List<String>> Function();

class MyFoldersPage extends StatefulWidget {
  const MyFoldersPage({
    super.key,
    required this.loader,
    this.platform = 'B站',
    this.onReportIssue,
  });

  final FoldersLoader loader;
  final String platform;
  final VoidCallback? onReportIssue;

  @override
  State<MyFoldersPage> createState() => _MyFoldersPageState();
}

class _MyFoldersPageState extends State<MyFoldersPage> {
  List<String> _items = <String>[];
  bool _loading = true;
  bool _refreshing = false;
  FoldersFailure? _failure;
  FoldersFailure? _refreshFailure;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    try {
      final List<String> items = await widget.loader();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failure = error is FoldersException
            ? error.kind
            : FoldersFailure.changed;
      });
    }
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    setState(() {
      _refreshing = true;
      _refreshFailure = null;
    });
    try {
      final List<String> items = await widget.loader();
      if (!mounted) return;
      final Set<String> before = _items.toSet();
      final int added = items
          .where((String item) => !before.contains(item))
          .length;
      setState(() {
        _items = items;
        _refreshing = false;
      });
      showV2Toast(
        context,
        added == 0 ? toastRefreshOk : toastRefreshUpdated(added),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _refreshing = false;
        _refreshFailure = error is FoldersException
            ? error.kind
            : FoldersFailure.changed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const V2Scaffold(body: Center(child: ProgressRing()));
    }
    if (_failure != null) {
      return V2Scaffold(
        appBar: const V2AppBar(title: Text(unitMyFolders)),
        body: _buildFailureView(context, _failure!),
      );
    }
    return V2Scaffold(
      backgroundColor: V2Palette.of(context).bg,
      appBar: V2AppBar(
        backgroundColor: V2Palette.of(context).bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(unitMyFolders),
      ),
      body: V2RefreshListener(
        onRefresh: _refresh,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: <Widget>[
                if (_refreshing)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.s4,
                      AppSpacing.s2,
                      AppSpacing.s4,
                      AppSpacing.s2,
                    ),
                    child: Column(
                      children: <Widget>[
                        ProgressBar(),
                        SizedBox(height: AppSpacing.s1),
                        Text(refreshRunning),
                      ],
                    ),
                  ),
                if (_refreshFailure != null)
                  _buildRefreshFailureBanner(context, _refreshFailure!),
                for (final String item in _items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: V2Card(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      child: ListTile(
                        leading: Icon(
                          V2Icons.folder,
                          size: 20,
                          color: V2Palette.of(context).primary,
                        ),
                        title: Text(item, style: const TextStyle(fontSize: 13)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFailureView(BuildContext context, FoldersFailure failure) {
    final Widget? primary =
        failure == FoldersFailure.network || failure == FoldersFailure.changed
        ? FilledButton(onPressed: _load, child: const Text(btnRetry))
        : failure == FoldersFailure.login
        ? FilledButton(onPressed: _load, child: const Text(btnRelogin))
        : null;
    return V2EmptyState(
      icon: V2Icons.cloud,
      title: failure.message(widget.platform),
      primary: primary,
      secondary: failure == FoldersFailure.changed
          ? Button(
              onPressed: widget.onReportIssue,
              child: const Text(btnReportIssue),
            )
          : null,
    );
  }

  Widget _buildRefreshFailureBanner(
    BuildContext context,
    FoldersFailure failure,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s4,
        AppSpacing.s1,
        AppSpacing.s4,
        AppSpacing.s2,
      ),
      child: V2Banner(
        message: failRefresh(failure.shortReason),
        tone: V2Tone.danger,
        actionLabel: btnRetry,
        onAction: _refresh,
      ),
    );
  }
}
