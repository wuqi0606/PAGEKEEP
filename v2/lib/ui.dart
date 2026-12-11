import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'models.dart';
import 'storage.dart';

// ── V2 20 屏骨架（占位版）──────────────────────────────────────────
// 每屏保留：标题、主列表/空态、入口按钮。第二轮起逐屏填真实组件。

/// 首页外壳：底部 4 个 tab（收藏箱 / 同步单元 / 设置 / 更多）。
class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.storage, required this.client});

  final AccountStorage storage;
  final ApiClient client;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: <Widget>[
          _HomeTab(client: widget.client),
          const SyncUnitsPage(),
          SettingsPage(storage: widget.storage, client: widget.client),
          const MorePage(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (int i) => setState(() => _tab = i),
        destinations: const <NavigationDestination>[
          NavigationDestination(icon: Icon(Icons.inbox), label: '收藏箱'),
          NavigationDestination(icon: Icon(Icons.repeat), label: '同步单元'),
          NavigationDestination(icon: Icon(Icons.settings), label: '设置'),
          NavigationDestination(icon: Icon(Icons.more_horiz), label: '更多'),
        ],
      ),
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
class LoginPage extends StatelessWidget {
  const LoginPage({super.key, required this.storage});

  final AccountStorage storage;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('登录 B 站')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const Text('打开 B 站 App → 我的 → 设置 → 账号资料 → 复制 Cookie'),
            const SizedBox(height: 16),
            const TextField(
              maxLines: 4,
              decoration: InputDecoration(
                border: OutlineInputBorder(),
                labelText: '粘贴 Cookie',
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: () {}, child: const Text('登录')),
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
