import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'link_add.dart';
import 'ui/theme/tokens.dart';

// ── 文案（逐字照 #155《条目详情三tab与内容浏览业务口径》）────────

const String btnOpenPlatform = '打开原平台';
const String btnCopyLink = '复制链接';

/// `btn.open_in_browser`：无原平台链接时的打开方式标签。
const String btnOpenInBrowser = '在浏览器打开';

/// 名字带 Chip 后缀是因为 `ui.dart` 同时导入本文件与 `sync_units.dart`，
/// 后者已有 `unitStatusFailed`；同名会让导入方出现歧义引用。
///
/// `unit.status_failed`
const String unitStatusFailedChip = '同步失败';

/// `status.normal`：同步单元状态「正常」。
const String statusNormal = '正常';

/// 名字带 Comments 后缀是因为 `ui.dart` 同时导入本文件与 `tag_management.dart`，
/// 两处若都叫 `btnRetry` 会在导入方出现歧义引用。
///
/// `btn.retry`
const String btnRetryComments = '重试';

// ── #252：带占位符的文案常量（值逐字等于 copy/ui-strings.json 的登记文案）──

/// `detail.author_value`：详情页作者行。
const String detailAuthorValue = '作者：{author}';

/// `detail.folder_value`：详情页来源夹行。
const String detailFolderValue = '来源夹：{sourceFolder}';

/// `detail.platform_value`：详情页平台行。
const String detailPlatformValue = '平台：{platform}';

/// `detail.collected_at_value`：详情页收藏时间行。
const String detailCollectedAtValue = '收藏时间：{collectedAt}';

/// `detail.note_value`：详情页备注行。
const String detailNoteValue = '备注：{note}';

/// `detail.will_open`：打开前的确认提示。
const String detailWillOpen = '将打开：{platform} · {linkForm}';
const String detailBrowserNote = '将在系统默认浏览器中打开';
const String detailNoLink = '这条没有原链接，无法跳转';
const String detailOpenSearch = '打开平台搜索页';
const String detailOpenSearchNote = '原内容可能已删除，可在平台里搜标题';
const String failOpenPlatform = '打不开浏览器，可以复制链接手动打开';

// ── 改标题（#232 补的入口：帮助正文承诺「可以在详情页自己改」）──────────

const String renameTitleAction = '改标题';
const String renameTitleDialogTitle = '改标题';
const String renameTitleFieldLabel = '标题';
const String renameTitleCancel = '取消';
const String renameTitleSave = '保存';
const String renameTitleFailed = '标题没存上，请重试';
const String failOpenPlatformUnsupported = '这台手机上没有可用的打开方式，可以复制链接';
const String offlineOpenPlatform = '联网后可打开原平台';
const String tabContent = '内容';
const String tabComments = '评论';
const String tabOriginal = '原平台';
const String emptySyncUnitsTitle = '这条还没有同步单元';
const String emptySyncUnitsDesc = '同步完成后会在这里列出。';
const String emptyCommentsTitle = '还没有评论';
const String failCommentsPrefix = '评论加载失败：';

String failComments(String reason) => '$failCommentsPrefix$reason';
const String statusGone = '已失效';
const String timeUnknown = '平台未提供';

String toastLinkCopied(String title) => '链接已复制：$title';

// ── 数据模型 ───────────────────────────────────────────────────────

enum DevicePlatform { pc, android }

class DetailSyncUnit {
  const DetailSyncUnit({
    required this.name,
    this.lastSync = '',
    this.failed = false,
  });

  final String name;
  final String lastSync;
  final bool failed;
}

class EntryDetail {
  const EntryDetail({
    required this.title,
    required this.platform,
    this.titleMissing = false,
    this.rowId = '',
    this.author = '',
    this.summary = '',
    this.coverUrl,
    this.tags = const <String>[],
    this.note = '',
    this.collectedAt,
    this.timeUnknown = false,
    this.sourceFolder = '',
    this.url = '',
    this.scheme = '',
    this.gone = false,
    this.commentsAvailable = false,
    this.commentsFailed = false,
    this.syncUnits = const <DetailSyncUnit>[],
  });

  final String title;
  final String platform;

  /// 标题是不是我们补的（占位或猜的），由 `extra.titleMissing` 推出
  /// （#231 §5.2 第二根线：从 [FavEntry] 传下来）。为真时标题下带「标题待补」。
  final bool titleMissing;

  /// `items` 表那一行的主键。**改标题要靠它定位到行**；为空表示这条没有
  /// 库行（从 API 直读），此时不提供改标题入口——**不拼假 id 去写库**。
  final String rowId;
  final String author;
  final String summary;
  final String? coverUrl;
  final List<String> tags;
  final String note;
  final DateTime? collectedAt;
  final bool timeUnknown;
  final String sourceFolder;
  final String url;
  final String scheme;
  final bool gone;

  /// 当前版本评论接口未接入：默认 false → 评论 tab 不出现。
  final bool commentsAvailable;
  final bool commentsFailed;
  final List<DetailSyncUnit> syncUnits;

  bool get hasLink => url.isNotEmpty || scheme.isNotEmpty;
}

// ── 「在原平台打开」的可用性判定（PC / 安卓分端）──────────────────

enum OpenMode { browser, app, search, hidden }

class OpenAction {
  const OpenAction({
    required this.mode,
    this.enabled = true,
    this.label = '',
    this.note,
  });

  final OpenMode mode;
  final bool enabled;
  final String label;
  final String? note;

  bool get visible => mode != OpenMode.hidden;
}

OpenAction resolveOpenAction(
  EntryDetail entry,
  DevicePlatform device, {
  bool offline = false,
  bool appInstalled = true,
}) {
  if (entry.gone) {
    return const OpenAction(
      mode: OpenMode.search,
      label: detailOpenSearch,
      note: detailOpenSearchNote,
    );
  }
  final bool hasUrl = entry.url.isNotEmpty;
  final bool hasScheme = entry.scheme.isNotEmpty;
  if (!hasUrl && !hasScheme) {
    return const OpenAction(mode: OpenMode.hidden, note: detailNoLink);
  }
  if (device == DevicePlatform.android && hasScheme) {
    if (offline && !appInstalled) {
      return const OpenAction(
        mode: OpenMode.app,
        enabled: false,
        label: btnOpenPlatform,
        note: offlineOpenPlatform,
      );
    }
    if (!appInstalled && !hasUrl) {
      return const OpenAction(
        mode: OpenMode.app,
        enabled: false,
        label: btnOpenPlatform,
        note: failOpenPlatformUnsupported,
      );
    }
    return const OpenAction(mode: OpenMode.app, label: btnOpenPlatform);
  }
  // PC 只有浏览器一条路；安卓无 scheme 或 PC 有 scheme 都降到浏览器。
  if (!hasUrl) {
    return const OpenAction(
      mode: OpenMode.browser,
      enabled: false,
      label: btnOpenPlatform,
      note: failOpenPlatformUnsupported,
    );
  }
  return const OpenAction(
    mode: OpenMode.browser,
    label: btnOpenInBrowser,
    note: detailBrowserNote,
  );
}

/// 打开动作执行器：安卓 scheme 优先、失败静默回退浏览器；PC 只有浏览器。
class OpenPlatformService {
  OpenPlatformService({
    required this.entry,
    required this.device,
    required this.onOpenBrowser,
    required this.onOpenScheme,
    required this.onFailed,
  });

  final EntryDetail entry;
  final DevicePlatform device;
  final Future<void> Function(String url) onOpenBrowser;
  final Future<void> Function(String scheme) onOpenScheme;
  final void Function(String message) onFailed;

  Future<void> open(OpenAction action) async {
    switch (action.mode) {
      case OpenMode.browser:
        try {
          await onOpenBrowser(entry.url);
        } catch (_) {
          onFailed(failOpenPlatform);
        }
      case OpenMode.app:
        try {
          await onOpenScheme(entry.scheme);
        } catch (_) {
          if (entry.url.isNotEmpty) {
            // 未装 App：静默回退浏览器，不让用户看到失败。
            try {
              await onOpenBrowser(entry.url);
            } catch (_) {
              onFailed(failOpenPlatform);
            }
          } else {
            onFailed(failOpenPlatformUnsupported);
          }
        }
      case OpenMode.search:
      case OpenMode.hidden:
        return;
    }
  }
}

// ── 详情页 ─────────────────────────────────────────────────────────

/// 改标题的输入对话框（#232）。
///
/// **controller 由这个 State 自己持有与释放**：放在调用方 `showDialog` 外面
/// 建、外面 dispose，会在关闭动画还没跑完时释放，抛
/// 「A TextEditingController was used after being disposed」。
class _RenameTitleDialog extends StatefulWidget {
  const _RenameTitleDialog({required this.initial});

  final String initial;

  @override
  State<_RenameTitleDialog> createState() => _RenameTitleDialogState();
}

class _RenameTitleDialogState extends State<_RenameTitleDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(renameTitleDialogTitle),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: const InputDecoration(labelText: renameTitleFieldLabel),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(renameTitleCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: const Text(renameTitleSave),
        ),
      ],
    );
  }
}

class EntryDetailPage extends StatefulWidget {
  const EntryDetailPage({
    super.key,
    required this.entry,
    this.device = DevicePlatform.android,
    this.offline = false,
    this.appInstalled = true,
    this.onOpenBrowser,
    this.onOpenScheme,
    this.onOpenSearch,
    this.onCopyLink,
    this.onRenameTitle,
  });

  final EntryDetail entry;
  final DevicePlatform device;
  final bool offline;
  final bool appInstalled;
  final Future<void> Function(String url)? onOpenBrowser;
  final Future<void> Function(String scheme)? onOpenScheme;
  final VoidCallback? onOpenSearch;
  final Future<void> Function(String text)? onCopyLink;

  /// 保存新标题（#232）。返回**是否真的写成功**——调用方判 `affected == 1`
  /// 才算成功，命中 0 行必须返回 false，不能静默当作成功。
  ///
  /// 为 null 或 [EntryDetail.rowId] 为空时不出现改标题入口——条目标题是
  /// 「标题待补」标记的出口，但**没有库行时不给假入口**。
  final Future<bool> Function(String newTitle)? onRenameTitle;

  @override
  State<EntryDetailPage> createState() => _EntryDetailPageState();
}

class _EntryDetailPageState extends State<EntryDetailPage> {
  int _tab = 0;
  String? _openFailure;

  /// 改标题成功后本地生效的新标题（#232）。**只有写库成功才会被赋值**——
  /// 写失败时保持原样，标记也保留（它由库里的 `extra.titleMissing` 决定）。
  String? _renamedTitle;

  /// 本次会话里是否已经改过标题（改过就不再显示「标题待补」）。
  bool _renamed = false;

  EntryDetail get entry => widget.entry;

  /// 当前展示的标题：改过就显示新标题，否则显示条目原本的标题。
  String get _title => _renamedTitle ?? entry.title;

  /// 是否可以改标题：有保存回调、且这条有库行（`rowId` 非空）。
  bool get _canRename => widget.onRenameTitle != null && entry.rowId.isNotEmpty;

  /// 标题缺不缺：原本缺、且这次会话里还没改过。
  bool get _titleMissing => entry.titleMissing && !_renamed;

  /// 弹出输入框改标题；保存成功才更新界面，失败提示且标记保留。
  Future<void> _renameTitle() async {
    final Future<bool> Function(String)? save = widget.onRenameTitle;
    if (save == null || !_canRename) return;
    // controller 由对话框自己持有并在关闭时释放；**不在外面 dispose**——
    // 对话框的关闭动画还在跑时释放会抛「used after being disposed」。
    final String? input = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => _RenameTitleDialog(initial: _title),
    );
    if (input == null || input.isEmpty) return;
    final bool ok = await save(input);
    if (!mounted) return;
    if (!ok) {
      // 写库没成功：**不改内存、标记保留**，只告诉用户。
      _showMessage(renameTitleFailed);
      return;
    }
    setState(() {
      _renamedTitle = input;
      _renamed = true;
    });
  }

  /// 评论接口未接入 → 不出现评论 tab；接好后按「保留 tab + 重试」的另一条规则。
  bool get _showComments => entry.commentsAvailable;

  bool get _showOriginal => entry.hasLink;

  List<String> get _tabs => <String>[
        tabContent,
        if (_showComments) tabComments,
        if (_showOriginal) tabOriginal,
      ];

  OpenAction get _action => resolveOpenAction(
        entry,
        widget.device,
        offline: widget.offline,
        appInstalled: widget.appInstalled,
      );

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _open() async {
    setState(() => _openFailure = null);
    final OpenAction action = _action;
    if (action.mode == OpenMode.search) {
      widget.onOpenSearch?.call();
      return;
    }
    final OpenPlatformService service = OpenPlatformService(
      entry: entry,
      device: widget.device,
      onOpenBrowser: widget.onOpenBrowser ??
          (String url) async => throw StateError('没有可用的浏览器打开方式'),
      onOpenScheme: widget.onOpenScheme ??
          (String scheme) async => throw StateError('没有可用的 App 打开方式'),
      onFailed: (String message) {
        setState(() => _openFailure = message);
        _showMessage(message);
      },
    );
    await service.open(action);
  }

  Future<void> _copyLink() async {
    final String? link = entry.url.isNotEmpty
        ? entry.url
        : (entry.scheme.isNotEmpty ? entry.scheme : null);
    if (link == null) return;
    if (widget.onCopyLink != null) {
      await widget.onCopyLink!(link);
    } else {
      await Clipboard.setData(ClipboardData(text: link));
    }
    if (!mounted) return;
    _showMessage(toastLinkCopied(entry.title));
  }

  @override
  Widget build(BuildContext context) {
    final List<String> tabs = _tabs;
    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(entry.title),
          bottom: tabs.length <= 1
              ? null
              : TabBar(
                  tabs: tabs.map((String label) => Tab(text: label)).toList(),
                  onTap: (int index) => setState(() => _tab = index),
                ),
        ),
        body: IndexedStack(
          index: _tab.clamp(0, tabs.length - 1),
          children: <Widget>[
            _buildContent(context),
            if (_showComments) _buildComments(context),
            if (_showOriginal) _buildOriginal(context),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final List<Widget> rows = <Widget>[
      if (entry.coverUrl != null && entry.coverUrl!.isNotEmpty)
        Image.network(
          entry.coverUrl!,
          height: 180,
          fit: BoxFit.cover,
          errorBuilder:
              (BuildContext context, Object error, StackTrace? stack) =>
                  _coverPlaceholder(scheme),
        )
      else
        _coverPlaceholder(scheme),
      const SizedBox(height: AppSpacing.s3),
      Row(
        children: <Widget>[
          Expanded(
            child: Text(
              _title.isEmpty ? itemPlaceholderTitle : _title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: entry.gone ? scheme.onSurfaceVariant : null,
              ),
            ),
          ),
          if (_canRename)
            TextButton(
              key: const ValueKey<String>('detail-rename-title'),
              onPressed: _renameTitle,
              child: const Text(renameTitleAction),
            ),
          if (entry.gone) const Chip(label: Text(statusGone)),
        ],
      ),
      // 详情页的「标题待补」标记：**标题下方单独一行**（#231 §3），muted、
      // 不是错误态、**不可点**（用 Text 而不是按钮）。
      if (_titleMissing) ...<Widget>[
        const SizedBox(height: 2),
        Text(
          linkAddPendingTitle,
          style: TextStyle(
            fontSize: AppTextSize.sm,
            fontWeight: FontWeight.w500,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
      const SizedBox(height: AppSpacing.s2),
      if (entry.author.isNotEmpty)
        Text(detailAuthorValue.replaceAll('{author}', entry.author)),
      if (entry.sourceFolder.isNotEmpty)
        Text(
            detailFolderValue.replaceAll('{sourceFolder}', entry.sourceFolder)),
      Text(detailPlatformValue.replaceAll('{platform}', entry.platform)),
      Text(
        detailCollectedAtValue.replaceAll(
          '{collectedAt}',
          entry.timeUnknown || entry.collectedAt == null
              ? timeUnknown
              : _formatTime(entry.collectedAt!),
        ),
      ),
      if (entry.summary.isNotEmpty) ...<Widget>[
        const SizedBox(height: AppSpacing.s2),
        Text(entry.summary),
      ],
      if (entry.tags.isNotEmpty) ...<Widget>[
        const SizedBox(height: AppSpacing.s2),
        Wrap(
          spacing: 6,
          children:
              entry.tags.map((String tag) => Chip(label: Text(tag))).toList(),
        ),
      ],
      if (entry.note.isNotEmpty) ...<Widget>[
        const SizedBox(height: AppSpacing.s2),
        Text(detailNoteValue.replaceAll('{note}', entry.note)),
      ],
      const Divider(height: 24),
      if (entry.syncUnits.isEmpty) ...<Widget>[
        const Text(emptySyncUnitsTitle),
        const SizedBox(height: AppSpacing.s1),
        const Text(emptySyncUnitsDesc),
      ] else
        for (final DetailSyncUnit unit in entry.syncUnits)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(unit.name),
            subtitle: Text(unit.lastSync),
            trailing: unit.failed
                ? const Chip(label: Text(unitStatusFailedChip))
                : const Chip(label: Text(statusNormal)),
          ),
    ];
    return ListView(
        padding: const EdgeInsets.all(AppSpacing.s4), children: rows);
  }

  Widget _coverPlaceholder(ColorScheme scheme) => Container(
        height: 180,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Icon(Icons.image, color: scheme.onSurfaceVariant),
      );

  Widget _buildComments(BuildContext context) {
    if (entry.commentsFailed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(failComments('未知错误')),
            const SizedBox(height: AppSpacing.s2),
            FilledButton(onPressed: () {}, child: const Text(btnRetryComments)),
          ],
        ),
      );
    }
    return const Center(child: Text(emptyCommentsTitle));
  }

  Widget _buildOriginal(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final OpenAction action = _action;
    final String linkForm =
        entry.scheme.isNotEmpty ? '${entry.platform} App' : '网页';
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.s4),
      children: <Widget>[
        if (action.visible)
          FilledButton(
            onPressed: action.enabled ? _open : null,
            child: Text(action.label),
          ),
        if (action.note != null) ...<Widget>[
          const SizedBox(height: AppSpacing.s2),
          Text(
            action.note!,
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: AppSpacing.s3),
        OutlinedButton(
          onPressed: entry.hasLink ? _copyLink : null,
          child: const Text(btnCopyLink),
        ),
        const SizedBox(height: AppSpacing.s3),
        Text(
          detailWillOpen
              .replaceAll('{platform}', entry.platform)
              .replaceAll('{linkForm}', linkForm),
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
        if (_openFailure != null) ...<Widget>[
          const SizedBox(height: AppSpacing.s3),
          Text(_openFailure!, style: TextStyle(color: scheme.error)),
        ],
      ],
    );
  }

  String _formatTime(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.year}-${two(time.month)}-${two(time.day)} '
        '${two(time.hour)}:${two(time.minute)}';
  }
}
