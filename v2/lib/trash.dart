import 'package:material_ui/material_ui.dart';

// ── 文案（逐字照 #149《回收站与设置存储业务口径及文案》）──────────

const String recycleTitle = '回收站';
const String recycleEmptyTitle = '回收站是空的';
const String recycleEmptyDesc = '删除的条目会在这里保留 30 天，之后自动清理。';
const String recycleBackToBox = '回收藏箱';
const String recycleExpiresToday = '今天到期';
const String btnEmptyRecycle = '清空回收站';
const String btnRestore = '恢复';
const String btnPurge = '彻底删除';
const String toastRestored = '已恢复到收藏箱';
const String toastRestoredRoot = '原集合已不存在，已放回收藏箱';
const String dialogPurgeTitle = '彻底删除？';
const String dialogPurgeBody = '删除后无法恢复，条目与它的标签、备注会一起删除。';
const String dialogEmptyRecycleTitle = '清空回收站';
const String cancel = '取消';

String recycleCount(int count) => '共 $count 条';

/// `剩余 {n} 天`；最后一天（n=1）带「今天到期」。
String recycleDaysLeft(int days) =>
    days == 1 ? '剩余 1 天（$recycleExpiresToday）' : '剩余 $days 天';

String dialogEmptyRecycleBody(int count) => '将永久删除 $count 条内容，删除后无法恢复。';

String failRestore(String reason) => '恢复失败：$reason';

String failPurge(String reason) => '删除失败：$reason';

// ── 模型与仓库 ─────────────────────────────────────────────────────

class TrashItem {
  const TrashItem({
    required this.id,
    required this.title,
    required this.platform,
    required this.deletedAt,
    required this.expiresAt,
    this.tags = const <String>[],
    this.note = '',
    this.collectionName = '',
    this.collectionAvailable = true,
  });

  final String id;
  final String title;
  final String platform;

  /// 本机确认删除的那一刻，倒计时从这里起算。
  final DateTime deletedAt;
  final DateTime expiresAt;

  /// 删除只是打标记，标签与备注原样保留。
  final List<String> tags;
  final String note;
  final String collectionName;

  /// 原集合是否仍可用；不可用时恢复回收藏箱。
  final bool collectionAvailable;
}

abstract class TrashRepository {
  /// 当前时间（测试可注入固定时钟）。
  DateTime now();

  Future<List<TrashItem>> loadItems();

  /// 清理已到期项，返回清理条数。
  Future<int> cleanupExpired();

  /// 恢复并返回原条目（不删标签与备注），找不到返回 null。
  Future<TrashItem?> restore(String id);

  Future<void> purge(String id);

  Future<void> empty();
}

class InMemoryTrashRepository implements TrashRepository {
  InMemoryTrashRepository({List<TrashItem>? items, this.fixedNow})
      : _items = List<TrashItem>.of(items ?? <TrashItem>[]);

  final List<TrashItem> _items;
  final DateTime? fixedNow;

  /// 已恢复的条目（测试用来断言标签与备注保留）。
  final List<TrashItem> restored = <TrashItem>[];
  int cleanupCalls = 0;

  @override
  DateTime now() => fixedNow ?? DateTime.now();

  @override
  Future<List<TrashItem>> loadItems() async {
    final List<TrashItem> sorted = List<TrashItem>.of(_items)
      ..sort((TrashItem a, TrashItem b) => b.deletedAt.compareTo(a.deletedAt));
    return List<TrashItem>.unmodifiable(sorted);
  }

  @override
  Future<int> cleanupExpired() async {
    cleanupCalls++;
    final DateTime current = now();
    final int before = _items.length;
    _items.removeWhere((TrashItem item) => !item.expiresAt.isAfter(current));
    return before - _items.length;
  }

  @override
  Future<TrashItem?> restore(String id) async {
    final int index = _items.indexWhere((TrashItem item) => item.id == id);
    if (index < 0) return null;
    final TrashItem item = _items.removeAt(index);
    restored.add(item);
    return item;
  }

  @override
  Future<void> purge(String id) async {
    _items.removeWhere((TrashItem item) => item.id == id);
  }

  @override
  Future<void> empty() async {
    _items.clear();
  }
}

// ── 回收站页 ───────────────────────────────────────────────────────

class RecycleBinPage extends StatefulWidget {
  const RecycleBinPage({super.key, required this.repository});

  final TrashRepository repository;

  @override
  State<RecycleBinPage> createState() => _RecycleBinPageState();
}

class _RecycleBinPageState extends State<RecycleBinPage> {
  List<TrashItem> _items = <TrashItem>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    // 进入回收站页时清理一次到期项（#149 定的两个清理时点之一）。
    await widget.repository.cleanupExpired();
    final List<TrashItem> items = await widget.repository.loadItems();
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
    });
  }

  Future<void> _reload() async {
    final List<TrashItem> items = await widget.repository.loadItems();
    if (!mounted) return;
    setState(() => _items = items);
  }

  int _daysLeft(TrashItem item) {
    final int elapsed =
        widget.repository.now().difference(item.deletedAt).inDays;
    final int days = 30 - elapsed;
    return days < 1 ? 1 : days;
  }

  Future<void> _restore(TrashItem item) async {
    final TrashItem? restored = await widget.repository.restore(item.id);
    if (!mounted || restored == null) return;
    final String message = restored.collectionAvailable
        ? toastRestored
        : '$toastRestored；$toastRestoredRoot';
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
    await _reload();
  }

  Future<void> _purge(TrashItem item) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text(dialogPurgeTitle),
        content: const Text(dialogPurgeBody),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(btnPurge),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await widget.repository.purge(item.id);
    await _reload();
  }

  Future<void> _emptyAll() async {
    if (_items.isEmpty) return;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text(dialogEmptyRecycleTitle),
        content: Text(dialogEmptyRecycleBody(_items.length)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(btnEmptyRecycle),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await widget.repository.empty();
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(recycleTitle)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(Icons.delete_outline, size: 48),
                      const SizedBox(height: 12),
                      const Text(recycleEmptyTitle),
                      const SizedBox(height: 8),
                      const Text(recycleEmptyDesc),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text(recycleBackToBox),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Row(
                        children: <Widget>[
                          Expanded(child: Text(recycleCount(_items.length))),
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor:
                                  Theme.of(context).colorScheme.error,
                            ),
                            onPressed: _emptyAll,
                            child: const Text(btnEmptyRecycle),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.separated(
                        itemCount: _items.length,
                        separatorBuilder: (BuildContext context, int index) =>
                            const Divider(height: 1),
                        itemBuilder: (BuildContext context, int index) {
                          final TrashItem item = _items[index];
                          final int days = _daysLeft(item);
                          final bool urgent = days <= 3;
                          return ListTile(
                            title: Text(item.title),
                            subtitle: Text(
                              '${item.platform} · ${item.collectionName.isEmpty ? '未分类' : item.collectionName}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  recycleDaysLeft(days),
                                  style: TextStyle(
                                    color: urgent
                                        ? Theme.of(context).colorScheme.error
                                        : null,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                TextButton(
                                  onPressed: () => _restore(item),
                                  child: const Text(btnRestore),
                                ),
                                TextButton(
                                  onPressed: () => _purge(item),
                                  child: const Text(btnPurge),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
    );
  }
}
