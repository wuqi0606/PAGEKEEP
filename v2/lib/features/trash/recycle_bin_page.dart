import 'package:material_ui/material_ui.dart';
import 'package:bookmarkhub_android/ui/theme/app_theme.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/widgets/cmp.dart';
import 'package:bookmarkhub_android/domain/trash/trash_models.dart';

// ── 文案（逐字照 #149《回收站与设置存储业务口径及文案》）──────────

/// `recycle.title`：回收站页标题。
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

// ── #252：带占位符的文案常量（值逐字等于 copy/ui-strings.json 的登记文案）──

/// `recycle.count_total`：回收站条目总数。
const String recycleCountTotal = '共 {count} 条';

String recycleCount(int count) =>
    recycleCountTotal.replaceAll('{count}', '$count');

/// `recycle.days_left`：剩余天数。
const String recycleDaysLeftTemplate = '剩余 {days} 天';

/// `recycle.days_left_one`：最后一天（带「今天到期」）。
const String recycleDaysLeftOne = '剩余 1 天（{recycleExpiresToday}）';

/// `剩余 {n} 天`；最后一天（n=1）带「今天到期」。
///
/// 常量名带 `Template` 后缀：本文件已有同键的 `recycleDaysLeft` 函数，
/// 同名会让调用方分不清「模板」与「拼好的串」。
String recycleDaysLeft(int days) => days == 1
    ? recycleDaysLeftOne.replaceAll(
        '{recycleExpiresToday}', recycleExpiresToday)
    : recycleDaysLeftTemplate.replaceAll('{days}', '$days');

/// `recycle.delete_forever_body`：彻底删除确认框正文。
const String recycleDeleteForeverBody = '将永久删除 {count} 条内容，删除后无法恢复。';

String dialogEmptyRecycleBody(int count) =>
    recycleDeleteForeverBody.replaceAll('{count}', '$count');

/// `fail.restore_reason`：恢复失败原因前缀。
const String failRestoreReason = '恢复失败：{reason}';

String failRestore(String reason) =>
    failRestoreReason.replaceAll('{reason}', reason);

/// `fail.delete_reason`：删除失败原因前缀。
const String failDeleteReason = '删除失败：{reason}';

String failPurge(String reason) =>
    failDeleteReason.replaceAll('{reason}', reason);

/// `recycle.row_platform_folder`：回收站列表行副标题。
const String recycleRowPlatformFolder = '{platform} · {collectionName}';

/// `recycle.toast_restored`：恢复成功提示（原集合不在时带后半句）。
const String recycleToastRestored = '{toastRestored}；{toastRestoredRoot}';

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
        : recycleToastRestored
            .replaceAll('{toastRestored}', toastRestored)
            .replaceAll('{toastRestoredRoot}', toastRestoredRoot);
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
    final CmpPalette p = cmpPaletteOf(context);
    final Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_items.isEmpty) {
      body = CmpEmptyState(
        icon: Icons.delete_outline_rounded,
        title: recycleEmptyTitle,
        description: recycleEmptyDesc,
        primary: FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(recycleBackToBox),
        ),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.s3),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    recycleCount(_items.length),
                    style: TextStyle(
                      fontSize: AppTextSize.bodySm,
                      fontWeight: FontWeight.w600,
                      color: p.muted,
                    ),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: p.danger),
                  onPressed: _emptyAll,
                  child: const Text(btnEmptyRecycle),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.only(bottom: AppSpacing.s6),
              itemCount: _items.length,
              separatorBuilder: (BuildContext context, int index) =>
                  const SizedBox(height: AppSpacing.s2),
              itemBuilder: (BuildContext context, int index) {
                final TrashItem item = _items[index];
                final int days = _daysLeft(item);
                final bool urgent = days <= 3;
                return CmpSurface(
                  padding: const EdgeInsets.fromLTRB(14, 12, 8, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  item.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: AppTextSize.body,
                                    fontWeight: FontWeight.w600,
                                    color: p.text,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  recycleRowPlatformFolder
                                      .replaceAll('{platform}', item.platform)
                                      .replaceAll(
                                          '{collectionName}',
                                          item.collectionName.isEmpty
                                              ? '未分类'
                                              : item.collectionName),
                                  style: TextStyle(
                                      fontSize: AppTextSize.sm, color: p.muted),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.s2),
                          CmpStatusChip(
                            label: recycleDaysLeft(days),
                            tone: urgent ? CmpTone.danger : CmpTone.neutral,
                          ),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: <Widget>[
                          TextButton(
                            onPressed: () => _restore(item),
                            child: const Text(btnRestore),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(foregroundColor: p.danger),
                            onPressed: () => _purge(item),
                            child: const Text(btnPurge),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text(recycleTitle)),
      body: CmpPageBody(maxWidth: 820, child: body),
    );
  }
}
