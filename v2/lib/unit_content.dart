import 'package:material_ui/material_ui.dart';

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

String toastRefreshUpdated(int added) => '已刷新 · 新增 $added 条';

String failRefresh(String reason) => '刷新失败：$reason';

String failFoldersNetwork(String platform) => '连不上$platform，检查网络后再试';

String failFoldersLogin(String platform) => '$platform 的登录已过期，需要重新登录才能读收藏夹';

String failFoldersLimit(String platform) => '$platform 暂时限制了访问，请过 30 分钟再试';

String failFoldersChanged(String platform) =>
    '$platform 的收藏夹结构变了，我们这边需要适配。这不是你的网络问题';

String pageIndicator(int page, int? total) =>
    total == null ? '第 $page 页' : '第 $page/$total 页';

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
      final bool show = _scroll.hasClients &&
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
        _failure =
            error is FoldersException ? error.kind : FoldersFailure.changed;
      });
    }
  }

  void _backToTop() {
    _scroll.animateTo(0,
        duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> children = <Widget>[
      if (_failure != null) _buildFailureBanner(context, _failure!),
      Expanded(child: _buildBody(context)),
      if (!_loading && _items.isNotEmpty) _buildPager(context),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(children: children),
      floatingActionButton: _showBackToTop
          ? FloatingActionButton.extended(
              onPressed: _backToTop,
              icon: const Icon(Icons.arrow_upward),
              label: const Text(btnBackToTop),
            )
          : null,
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return ListView.builder(
        itemCount: 6,
        itemBuilder: (BuildContext context, int index) => const ListTile(
          title: LinearProgressIndicator(),
        ),
      );
    }
    if (_items.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(emptyUnitTitle),
            SizedBox(height: 8),
            Text(emptyUnitDesc),
          ],
        ),
      );
    }
    return ListView.builder(
      controller: _scroll,
      itemCount: _items.length,
      itemBuilder: (BuildContext context, int index) => ListTile(
        title: Text(_items[index]),
      ),
    );
  }

  Widget _buildPager(BuildContext context) {
    final bool atEnd = !_hasNext;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: <Widget>[
          TextButton(
            onPressed: _page > 1 ? () => _load(_page - 1) : null,
            child: const Text(btnPrevPage),
          ),
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(pageIndicator(_page, _totalPages)),
                  if (atEnd) const Text(noMoreItems),
                ],
              ),
            ),
          ),
          TextButton(
            onPressed: atEnd ? null : () => _load(_page + 1),
            child: const Text(btnNextPage),
          ),
        ],
      ),
    );
  }

  Widget _buildFailureBanner(BuildContext context, FoldersFailure failure) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: scheme.errorContainer,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            failure.message(widget.platform),
            style: TextStyle(color: scheme.onErrorContainer),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            children: <Widget>[
              if (failure == FoldersFailure.network ||
                  failure == FoldersFailure.changed)
                TextButton(
                  onPressed: () => _load(_requestedPage),
                  child: const Text('重试'),
                ),
              if (failure == FoldersFailure.login)
                TextButton(
                  onPressed: () => _load(_requestedPage),
                  child: const Text(btnRelogin),
                ),
              // 平台限流：只等待，不给立刻重试。
              if (failure == FoldersFailure.changed)
                TextButton(
                  onPressed: widget.onReportIssue,
                  child: const Text(btnReportIssue),
                ),
            ],
          ),
        ],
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
        _failure =
            error is FoldersException ? error.kind : FoldersFailure.changed;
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
      final int added =
          items.where((String item) => !before.contains(item)).length;
      setState(() {
        _items = items;
        _refreshing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text(added == 0 ? toastRefreshOk : toastRefreshUpdated(added)),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _refreshing = false;
        _refreshFailure =
            error is FoldersException ? error.kind : FoldersFailure.changed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_failure != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('我的收藏夹')),
        body: _buildFailureView(context, _failure!),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('我的收藏夹')),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: <Widget>[
            if (_refreshing)
              const Padding(
                padding: EdgeInsets.all(8),
                child: Column(
                  children: <Widget>[
                    LinearProgressIndicator(),
                    SizedBox(height: 4),
                    Text(refreshRunning),
                  ],
                ),
              ),
            if (_refreshFailure != null)
              _buildRefreshFailureBanner(context, _refreshFailure!),
            for (final String item in _items) ListTile(title: Text(item)),
          ],
        ),
      ),
    );
  }

  Widget _buildFailureView(BuildContext context, FoldersFailure failure) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              failure.message(widget.platform),
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurface),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: <Widget>[
                if (failure == FoldersFailure.network ||
                    failure == FoldersFailure.changed)
                  FilledButton(
                    onPressed: _load,
                    child: const Text('重试'),
                  ),
                if (failure == FoldersFailure.login)
                  FilledButton(
                    onPressed: _load,
                    child: const Text(btnRelogin),
                  ),
                if (failure == FoldersFailure.changed)
                  TextButton(
                    onPressed: widget.onReportIssue,
                    child: const Text(btnReportIssue),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRefreshFailureBanner(
      BuildContext context, FoldersFailure failure) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      color: scheme.errorContainer,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              failRefresh(failure.shortReason),
              style: TextStyle(color: scheme.onErrorContainer),
            ),
          ),
          TextButton(
            onPressed: _refresh,
            child: const Text('重试'),
          ),
        ],
      ),
    );
  }
}
