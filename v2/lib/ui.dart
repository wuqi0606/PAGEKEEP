import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'models.dart';
import 'storage.dart';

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
  const HomePage({super.key, required this.storage, required this.client});

  final AccountStorage storage;
  final ApiClient client;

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
      _HomeTab(client: widget.client),
      const SyncUnitsPage(),
      SettingsPage(storage: widget.storage, client: widget.client),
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

class _HomeTab extends StatelessWidget {
  const _HomeTab({required this.client});

  final ApiClient client;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('收藏箱')),
      body: ListView(
        children: <Widget>[
          ListTile(
            leading: const Icon(Icons.folder),
            title: const Text('我的收藏夹'),
            subtitle: const Text('按收藏夹浏览'),
            onTap: () => _push(context, FoldersPage(client: client)),
          ),
          ListTile(
            leading: const Icon(Icons.inbox),
            title: const Text('待整理'),
            onTap: () => _push(context, const InboxPage()),
          ),
          ListTile(
            leading: const Icon(Icons.history),
            title: const Text('历史'),
            onTap: () => _push(context, const HistoryPage()),
          ),
        ],
      ),
    );
  }

  void _push(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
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
class SyncUnitsPage extends StatelessWidget {
  const SyncUnitsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('同步单元')),
      body: const Center(child: Text('同步单元列表（占位）')),
      floatingActionButton: FloatingActionButton(
        onPressed: () {},
        child: const Icon(Icons.add),
      ),
    );
  }
}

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
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.storage, required this.client});

  final AccountStorage storage;
  final ApiClient client;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        children: <Widget>[
          ListTile(title: const Text('同步单元管理'), onTap: () {}),
          ListTile(title: const Text('通知设置'), onTap: () {}),
          ListTile(title: const Text('主题'), onTap: () {}),
          ListTile(
            title: const Text('数据与隐私'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const DataPrivacyPage(),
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
              builder: (_) => const RecycleBinPage(),
            )),
          ),
          ListTile(title: const Text('标签管理'), onTap: () {}),
          ListTile(
            title: const Text('退出登录'),
            onTap: () => storage.clear(),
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
class DataPrivacyPage extends StatelessWidget {
  const DataPrivacyPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('数据与隐私')),
      body: ListView(
        children: const <Widget>[
          ListTile(title: Text('本机数据'), subtitle: Text('收藏/同步单元/设置只存在本机')),
          ListTile(
              title: Text('Cookie'),
              subtitle: Text('仅本机保险箱（flutter_secure_storage）')),
          ListTile(title: Text('导出数据'), onTap: null),
          ListTile(title: Text('清空本机数据')),
        ],
      ),
    );
  }
}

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
class RecycleBinPage extends StatelessWidget {
  const RecycleBinPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('回收站')),
      body: const Center(child: Text('回收站（占位：30 天保留/恢复/彻底删除）')),
    );
  }
}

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
