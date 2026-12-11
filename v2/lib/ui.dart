import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'data_privacy.dart';
import 'models.dart';
import 'notifications.dart';
import 'settings_storage.dart';
import 'storage.dart';
import 'sync_units.dart';
import 'tag_management.dart';
import 'trash.dart';

// ── V2 20 屏骨架（占位版）──────────────────────────────────────────
// 每屏保留：标题、主列表/空态、入口按钮。第二轮起逐屏填真实组件。

/// 首页导航项：标签与图标只在这里定义一次，左侧栏与底部栏共用。
class _NavItem {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const List<_NavItem> _navItems = <_NavItem>[
  _NavItem(label: '收藏箱', icon: Icons.inbox, selectedIcon: Icons.inbox),
  _NavItem(label: '同步单元', icon: Icons.repeat, selectedIcon: Icons.repeat),
  _NavItem(label: '设置', icon: Icons.settings, selectedIcon: Icons.settings),
  _NavItem(label: '更多', icon: Icons.more_horiz, selectedIcon: Icons.more_horiz),
];

/// 首页外壳：宽度 ≥600dp 用左侧栏，<600dp 用底部栏，两套共用同一份导航项。
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.storage,
    required this.client,
    this.loadEntries,
    this.syncRepository,
    this.trashRepository,
    this.storageSettings,
    this.notificationSettings,
    this.permissionGateway,
    this.tagRepository,
    this.dataPrivacyController,
    this.onLoggedOut,
  });

  final AccountStorage storage;
  final ApiClient client;

  /// 收藏箱数据加载器；测试可注入，默认真实拉取。
  final Future<List<FavEntry>> Function()? loadEntries;

  /// 同步单元仓库；测试可注入，默认内存态实现。
  final SyncUnitRepository? syncRepository;

  /// 回收站仓库；测试可注入，默认内存态实现。
  final TrashRepository? trashRepository;

  /// 存储设置仓库；测试可注入，默认内存态实现。
  final StorageSettingsRepository? storageSettings;

  /// 通知设置与权限；测试可注入，默认内存实现。
  final NotificationSettingsRepository? notificationSettings;
  final NotificationPermissionGateway? permissionGateway;

  /// 标签仓库；测试可注入，默认内存实现。
  final TagRepository? tagRepository;

  /// 数据与隐私控制器；测试可注入。
  final DataPrivacyController? dataPrivacyController;

  /// 退出登录后的回调（由启动分流决定回到登录页）。
  final VoidCallback? onLoggedOut;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tab = 0;

  // 页面只建一次：切宽度、切 tab 都复用同一批子树，不重建整棵树。
  late final List<Widget> _pages;
  final GlobalKey _pagesKey = GlobalKey(debugLabel: 'home-pages');

  @override
  void initState() {
    super.initState();
    _pages = <Widget>[
      CollectHomePage(client: widget.client, loadEntries: widget.loadEntries),
      SyncUnitsPage(client: widget.client, repository: widget.syncRepository),
      SettingsPage(
        storage: widget.storage,
        client: widget.client,
        trashRepository: widget.trashRepository ?? InMemoryTrashRepository(),
        storageSettings:
            widget.storageSettings ?? InMemoryStorageSettingsRepository(),
        notificationSettings: widget.notificationSettings ??
            InMemoryNotificationSettingsRepository(),
        permissionGateway: widget.permissionGateway ??
            const NoopNotificationPermissionGateway(),
        tagRepository: widget.tagRepository,
        dataPrivacyController: widget.dataPrivacyController,
        onLoggedOut: widget.onLoggedOut,
      ),
      const MorePage(),
    ];
  }

  void _selectTab(int index) => setState(() => _tab = index);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool wide = constraints.maxWidth >= 600;
        return Scaffold(
          body: Row(
            children: <Widget>[
              if (wide)
                NavigationRail(
                  extended: true,
                  minExtendedWidth: 240,
                  selectedIndex: _tab,
                  onDestinationSelected: _selectTab,
                  destinations: _navItems
                      .map((_NavItem item) => NavigationRailDestination(
                            icon: Icon(item.icon),
                            selectedIcon: Icon(item.selectedIcon),
                            label: Text(item.label),
                          ))
                      .toList(),
                ),
              Expanded(
                child: IndexedStack(
                  key: _pagesKey,
                  index: _tab,
                  children: _pages,
                ),
              ),
            ],
          ),
          bottomNavigationBar: wide
              ? null
              : NavigationBar(
                  selectedIndex: _tab,
                  onDestinationSelected: _selectTab,
                  destinations: _navItems
                      .map((_NavItem item) => NavigationDestination(
                            icon: Icon(item.icon),
                            selectedIcon: Icon(item.selectedIcon),
                            label: item.label,
                          ))
                      .toList(),
                ),
        );
      },
    );
  }
}

/// 收藏箱主屏：搜索栏 + 卡片/表格切换 + 同步横幅 + 条目列表。
class CollectHomePage extends StatefulWidget {
  const CollectHomePage({super.key, required this.client, this.loadEntries});

  final ApiClient client;

  /// 测试可注入的数据加载器；默认走 [ApiClient.favoriteEntries]。
  final Future<List<FavEntry>> Function()? loadEntries;

  @override
  State<CollectHomePage> createState() => _CollectHomePageState();
}

class _CollectHomePageState extends State<CollectHomePage> {
  late final Future<List<FavEntry>> Function() _load =
      widget.loadEntries ?? widget.client.favoriteEntries;

  final TextEditingController _search = TextEditingController();
  final ScrollController _cardScroll = ScrollController();
  final ScrollController _tableScroll = ScrollController();

  List<FavEntry> _entries = <FavEntry>[];
  bool _loading = true;
  Object? _loadError;
  String _keyword = '';
  bool _cardView = true;
  String? _selectedId;
  bool _syncing = false;
  bool _syncFailed = false;
  DateTime? _lastSyncAt;
  double _cardOffset = 0;
  double _tableOffset = 0;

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
        _loading = false;
        _syncFailed = false;
        _lastSyncAt = DateTime.now();
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error;
        _syncFailed = true;
      });
    }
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
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _syncing = false;
        _syncFailed = true;
      });
    }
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

  List<FavEntry> get _visibleEntries =>
      _entries.where((FavEntry entry) => entry.matches(_keyword)).toList();

  String _formatTime(DateTime? time) {
    if (time == null) return '时间未知';
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.year}-${two(time.month)}-${two(time.day)} '
        '${two(time.hour)}:${two(time.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('收藏箱')),
      body: Column(
        children: <Widget>[
          _buildSearchBar(context),
          _buildViewToggle(context),
          _buildSyncBanner(context),
          const SizedBox(height: 12),
          Expanded(child: _buildListArea(context)),
        ],
      ),
    );
  }

  Widget _buildSearchBar(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: TextField(
        controller: _search,
        decoration: InputDecoration(
          hintText: '搜索标题、正文、作者或来源夹',
          prefixIcon: const Icon(Icons.search),
          filled: true,
          fillColor: scheme.surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          suffixIcon: _keyword.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: '清除',
                  onPressed: () {
                    _search.clear();
                    setState(() => _keyword = '');
                  },
                ),
        ),
        onChanged: (String value) => setState(() => _keyword = value),
      ),
    );
  }

  Widget _buildViewToggle(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SegmentedButton<bool>(
        segments: const <ButtonSegment<bool>>[
          ButtonSegment<bool>(
            value: true,
            label: Text('卡片'),
            icon: Icon(Icons.grid_view),
          ),
          ButtonSegment<bool>(
            value: false,
            label: Text('表格'),
            icon: Icon(Icons.table_rows),
          ),
        ],
        selected: <bool>{_cardView},
        onSelectionChanged: (Set<bool> selection) =>
            _switchView(selection.first),
      ),
    );
  }

  Widget _buildSyncBanner(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool failed = _syncFailed && !_syncing;
    final Color background = _syncing
        ? scheme.primaryContainer
        : failed
            ? scheme.errorContainer
            : scheme.secondaryContainer;
    final Color foreground = _syncing
        ? scheme.onPrimaryContainer
        : failed
            ? scheme.onErrorContainer
            : scheme.onSecondaryContainer;
    final String text = _syncing
        ? '正在同步…'
        : failed
            ? '上次同步失败，点击重试'
            : _lastSyncAt == null
                ? '还没有同步过，点击开始同步'
                : '上次同步：${_formatTime(_lastSyncAt)}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Material(
        key: const ValueKey<String>('sync-banner'),
        color: background,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: _syncing ? null : _sync,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: <Widget>[
                Icon(
                  _syncing
                      ? Icons.sync
                      : failed
                          ? Icons.error_outline
                          : Icons.cloud_done,
                  size: 18,
                  color: foreground,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    text,
                    style: TextStyle(color: foreground, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildListArea(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Text('加载失败，请重试'),
            const SizedBox(height: 12),
            FilledButton(onPressed: _reload, child: const Text('重试')),
          ],
        ),
      );
    }
    if (_entries.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.inbox_outlined, size: 48),
            const SizedBox(height: 12),
            const Text('还没有收藏'),
            const SizedBox(height: 8),
            const Text('去同步单元添加收藏夹，把各平台的收藏汇总到这里。'),
            const SizedBox(height: 12),
            FilledButton(onPressed: _sync, child: const Text('立即同步')),
          ],
        ),
      );
    }
    final List<FavEntry> entries = _visibleEntries;
    if (entries.isEmpty) {
      return const Center(child: Text('没有找到匹配的条目'));
    }
    return _cardView ? _buildCardList(entries) : _buildTableList(entries);
  }

  Widget _buildCardList(List<FavEntry> entries) {
    return ListView.builder(
      key: const ValueKey<String>('entry-card-list'),
      controller: _cardScroll,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: entries.length,
      itemBuilder: (BuildContext context, int index) =>
          _buildEntryCard(context, entries[index]),
    );
  }

  Widget _buildEntryCard(BuildContext context, FavEntry entry) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool selected = entry.id == _selectedId;
    return Opacity(
      opacity: entry.available ? 1 : 0.7,
      child: Container(
        key: ValueKey<String>('entry-card-${entry.id}'),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => _selectedId = entry.id),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: <Widget>[
                _buildThumbnail(context, entry.coverUrl),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        entry.title.isEmpty ? '未命名内容' : entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${entry.platform} · '
                        '${entry.sourceFolderName.isEmpty ? '未分类' : entry.sourceFolderName} · '
                        '${_formatTime(entry.collectedAt)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  Icon(Icons.check_circle, size: 20, color: scheme.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildThumbnail(BuildContext context, String? coverUrl) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Widget placeholder = Container(
      width: 64,
      height: 48,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Icon(Icons.image, size: 20, color: scheme.onSurfaceVariant),
    );
    if (coverUrl == null || coverUrl.isEmpty) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Image.network(
        coverUrl,
        width: 64,
        height: 48,
        fit: BoxFit.cover,
        errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
            placeholder,
      ),
    );
  }

  Widget _buildTableList(List<FavEntry> entries) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return ListView.builder(
      key: const ValueKey<String>('entry-table-list'),
      controller: _tableScroll,
      itemCount: entries.length + 1,
      itemBuilder: (BuildContext context, int index) {
        if (index == 0) {
          return Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            color: scheme.surfaceContainerHighest,
            child: const Row(
              children: <Widget>[
                Expanded(flex: 4, child: Text('标题')),
                Expanded(flex: 1, child: Text('平台')),
                Expanded(flex: 2, child: Text('来源夹')),
                Expanded(flex: 2, child: Text('收藏时间')),
              ],
            ),
          );
        }
        final FavEntry entry = entries[index - 1];
        final bool selected = entry.id == _selectedId;
        return InkWell(
          key: ValueKey<String>('entry-row-${entry.id}'),
          onTap: () => setState(() => _selectedId = entry.id),
          child: Container(
            height: 72,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: selected ? scheme.primaryContainer : null,
              border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  flex: 4,
                  child: Text(
                    entry.title.isEmpty ? '未命名内容' : entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Expanded(flex: 1, child: Text(entry.platform)),
                Expanded(
                  flex: 2,
                  child: Text(
                    entry.sourceFolderName.isEmpty
                        ? '未分类'
                        : entry.sourceFolderName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(_formatTime(entry.collectedAt)),
                ),
                if (selected)
                  Icon(Icons.check_circle, size: 18, color: scheme.primary),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ── 收藏夹 ─────────────────────────────────────────────────────────
class FoldersPage extends StatefulWidget {
  const FoldersPage({super.key, required this.client});

  final ApiClient client;

  @override
  State<FoldersPage> createState() => _FoldersPageState();
}

class _FoldersPageState extends State<FoldersPage> {
  late final Future<List<Folder>> _future = widget.client.folders();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('我的收藏夹')),
      body: FutureBuilder<List<Folder>>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<List<Folder>> snap) {
          if (snap.hasError) return const Center(child: Text('加载失败，下拉重试'));
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final List<Folder> folders = snap.data!;
          if (folders.isEmpty) return const Center(child: Text('还没有收藏夹'));
          return ListView.builder(
            itemCount: folders.length,
            itemBuilder: (BuildContext context, int i) => ListTile(
              title: Text(folders[i].title),
              trailing: Text('${folders[i].mediaCount}'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => SyncUnitDetailPage(
                    folderId: folders[i].id, client: widget.client),
              )),
            ),
          );
        },
      ),
    );
  }
}

// ── 同步单元 ──────────────────────────────────────────────────────
// 页面与数据模型见 sync_units.dart。

class SyncUnitDetailPage extends StatelessWidget {
  const SyncUnitDetailPage(
      {super.key, required this.folderId, required this.client});

  final int folderId;
  final ApiClient client;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('收藏夹 $folderId')),
      body: FutureBuilder<List<UnitVideo>>(
        future: client.videos(folderId: folderId),
        builder: (BuildContext context, AsyncSnapshot<List<UnitVideo>> snap) {
          if (snap.hasError) return const Center(child: Text('加载失败'));
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final List<UnitVideo> videos = snap.data!;
          return ListView.builder(
            itemCount: videos.length,
            itemBuilder: (BuildContext context, int i) => ListTile(
              title: Text(videos[i].title,
                  maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(videos[i].upName),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) =>
                    VideoDetailPage(bvid: videos[i].bvid, client: client),
              )),
            ),
          );
        },
      ),
    );
  }
}

// ── 视频详情 ──────────────────────────────────────────────────────
class VideoDetailPage extends StatelessWidget {
  const VideoDetailPage({super.key, required this.bvid, required this.client});

  final String bvid;
  final ApiClient client;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(bvid)),
      body: const Center(child: Text('视频详情（播放直链，占位）')),
    );
  }
}

// ── 登录 ──────────────────────────────────────────────────────────

/// 业务口径 #138 §6 的四档失败文案（平台固定为 B 站）。
const String loginMessageNotLoggedIn = '还没登录B站，先完成登录再来同步吧。';
const String loginMessageExpired = 'B站的登录状态已过期：电脑端请重新粘贴一次 Cookie，安卓端请重新登录一次。';
const String loginMessageRiskControl = 'B站暂时限制了访问，请过 30 分钟再试，别连着重试。';
const String loginMessageNetwork = '网络连接失败，请检查网络后再试。';
const String loginMessageFormat =
    'Cookie 格式不对：请粘贴完整的一行 Cookie（key=value; key=value）。';
const String loginMessageMissingSessdata =
    'Cookie 格式不对：缺少必需的 SESSDATA，请重新复制完整 Cookie。';

/// 启动页：冷启动读凭证、探活期间显示，避免长时间空白。
class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('收藏箱'),
          ],
        ),
      ),
    );
  }
}

/// 登录页：粘贴 Cookie → 校验 → 进外壳。校验中显示 loading 并防连点。
class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    required this.storage,
    required this.client,
    this.onLoggedIn,
    this.initialError,
    this.hadSavedCredential = false,
  });

  final AccountStorage storage;
  final ApiClient client;
  final VoidCallback? onLoggedIn;

  /// 启动分流带上来的失败提示（已过期 / 被风控 / 网络失败）。
  final String? initialError;

  /// 启动时是否存在保存过的凭证：为 true 时「未登录」响应按「已过期」提示。
  final bool hadSavedCredential;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _controller = TextEditingController();
  bool _checking = false;
  bool _hadSuccess = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _error = widget.initialError;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _hasInput => _controller.text.trim().isNotEmpty;

  /// 输入级校验：结构不对或缺必需字段时直接提示，不发请求。
  String? _formatError(String raw) {
    final List<String> parts = raw
        .split(';')
        .map((String part) => part.trim())
        .where((String part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return loginMessageFormat;
    final Map<String, String> fields = <String, String>{};
    for (final String part in parts) {
      final int eq = part.indexOf('=');
      if (eq <= 0 || eq == part.length - 1) return loginMessageFormat;
      fields[part.substring(0, eq).trim()] = part.substring(eq + 1).trim();
    }
    final String? sessdata = fields['SESSDATA'];
    if (sessdata == null || sessdata.isEmpty) {
      return loginMessageMissingSessdata;
    }
    return null;
  }

  Future<void> _submit() async {
    if (_checking) return;
    final String raw = _controller.text.trim();
    if (raw.isEmpty) return;
    final String? formatError = _formatError(raw);
    if (formatError != null) {
      setState(() => _error = formatError);
      return;
    }
    setState(() {
      _checking = true;
      _error = null;
    });
    widget.client.setCookie(raw);
    final ProbeResult result = await widget.client.probe();
    if (!mounted) return;
    if (result.kind == ProbeKind.valid) {
      _hadSuccess = true;
      await widget.storage.save(SavedAccount(cookie: raw, displayName: '已登录'));
      if (!mounted) return;
      setState(() => _checking = false);
      widget.onLoggedIn?.call();
      return;
    }
    setState(() {
      _checking = false;
      _error = _failureMessage(result.kind);
    });
  }

  String _failureMessage(ProbeKind kind) {
    switch (kind) {
      case ProbeKind.notLoggedIn:
        return (_hadSuccess || widget.hadSavedCredential)
            ? loginMessageExpired
            : loginMessageNotLoggedIn;
      case ProbeKind.riskControl:
        return loginMessageRiskControl;
      case ProbeKind.networkError:
        return loginMessageNetwork;
      case ProbeKind.valid:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('登录 B 站')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const Text('打开 B 站 App → 我的 → 设置 → 账号资料 → 复制 Cookie'),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _error!,
                  style: TextStyle(color: scheme.onErrorContainer),
                ),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              enabled: !_checking,
              maxLines: 4,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: '粘贴 Cookie',
              ),
              onChanged: (String _) => setState(() {}),
            ),
            if (!_hasInput)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('先粘贴 Cookie', style: TextStyle(fontSize: 12)),
              ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: (_checking || !_hasInput) ? null : _submit,
              child: _checking
                  ? const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 8),
                        Text('正在校验…'),
                      ],
                    )
                  : const Text('登录'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 设置组 ────────────────────────────────────────────────────────
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.storage,
    required this.client,
    required this.trashRepository,
    required this.storageSettings,
    required this.notificationSettings,
    required this.permissionGateway,
    this.tagRepository,
    this.dataPrivacyController,
    this.onLoggedOut,
  });

  final AccountStorage storage;
  final ApiClient client;
  final TrashRepository trashRepository;
  final StorageSettingsRepository storageSettings;
  final NotificationSettingsRepository notificationSettings;
  final NotificationPermissionGateway permissionGateway;
  final TagRepository? tagRepository;
  final DataPrivacyController? dataPrivacyController;
  final VoidCallback? onLoggedOut;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TagRepository _tagRepository =
      widget.tagRepository ?? InMemoryTagRepository();
  late final DataPrivacyController _dataPrivacyController =
      widget.dataPrivacyController ?? InMemoryDataPrivacyController();
  Future<void> _logout() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text(dialogLogoutTitle),
        content: Text(dialogLogoutBody('B站')),
        actions: <Widget>[
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(dialogLogoutCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(btnLogoutConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    // 只清登录凭证；本地收藏、标签与设置不动。
    await widget.storage.clear();
    widget.onLoggedOut?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        children: <Widget>[
          ListTile(title: const Text('同步单元管理'), onTap: () {}),
          ListTile(
            title: const Text('通知设置'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => NotificationSettingsPage(
                settings: widget.notificationSettings,
                permission: widget.permissionGateway,
              ),
            )),
          ),
          ListTile(title: const Text('主题'), onTap: () {}),
          StorageCard(repository: widget.storageSettings),
          ListTile(
            title: const Text('数据与隐私'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => DataPrivacyPage(
                controller: _dataPrivacyController,
              ),
            )),
          ),
          ListTile(
            title: const Text('网络与诊断'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const NetworkDiagnosticPage(),
            )),
          ),
          ListTile(
            title: const Text('回收站'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) =>
                  RecycleBinPage(repository: widget.trashRepository),
            )),
          ),
          ListTile(
            title: const Text('标签管理'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => TagManagementPage(repository: _tagRepository),
            )),
          ),
          ListTile(
            title: const Text('退出登录'),
            onTap: _logout,
          ),
          ListTile(
            title: const Text('关于'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const AboutPage(),
            )),
          ),
        ],
      ),
    );
  }
}

// ── 数据与隐私 ────────────────────────────────────────────────────
// 页面与备份服务见 data_privacy.dart。

// ── 网络与诊断 ────────────────────────────────────────────────────
class NetworkDiagnosticPage extends StatelessWidget {
  const NetworkDiagnosticPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('网络与诊断')),
      body: const Center(child: Text('诊断面板（占位：连接测试/域名/延迟）')),
    );
  }
}

// ── 回收站 ────────────────────────────────────────────────────────
// 页面与数据模型见 trash.dart。

// ── 其余占位屏 ────────────────────────────────────────────────────
class InboxPage extends StatelessWidget {
  const InboxPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: AppBar(title: const Text('待整理')),
        body: const Center(child: Text('占位')));
  }
}

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: AppBar(title: const Text('历史')),
        body: const Center(child: Text('占位')));
  }
}

class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('更多')),
      body: ListView(
        children: const <Widget>[
          ListTile(title: Text('使用指南')),
          ListTile(title: Text('常见问题')),
          ListTile(title: Text('检查更新')),
        ],
      ),
    );
  }
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('关于')),
      body: const Center(child: Text('BookmarkHub V2.0.10')),
    );
  }
}
