import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'link_add.dart';
import 'ui/theme/app_theme.dart';
import 'ui/theme/tokens.dart';
import 'ui/widgets/cmp.dart';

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
    this.embedded = false,
  });

  /// 嵌入宽屏右栏时为 true：不画自己的 AppBar 与页面底色，tab 挪到底部。
  final bool embedded;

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
    final CmpPalette p = cmpPaletteOf(context);
    final Widget tabsBar = tabs.length <= 1
        ? const SizedBox.shrink()
        : TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: p.primary,
            unselectedLabelColor: p.muted,
            indicatorColor: p.primary,
            indicatorSize: TabBarIndicatorSize.label,
            dividerColor: Colors.transparent,
            labelStyle: const TextStyle(
                fontSize: AppTextSize.body, fontWeight: FontWeight.w600),
            unselectedLabelStyle: const TextStyle(
                fontSize: AppTextSize.body, fontWeight: FontWeight.w500),
            onTap: (int index) => setState(() => _tab = index),
            tabs: tabs.map((String label) => Tab(text: label)).toList(),
          );
    final Widget stack = IndexedStack(
      index: _tab.clamp(0, tabs.length - 1),
      children: <Widget>[
        _buildContent(context),
        if (_showComments) _buildComments(context),
        if (_showOriginal) _buildOriginal(context),
      ],
    );
    if (widget.embedded) {
      return DefaultTabController(
        length: tabs.length,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(child: stack),
            if (tabs.length > 1)
              Container(
                decoration: BoxDecoration(
                  color: p.surface,
                  border: Border(top: BorderSide(color: p.line)),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: tabsBar,
              ),
          ],
        ),
      );
    }
    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(entry.title),
          bottom: tabs.length <= 1
              ? null
              : PreferredSize(
                  preferredSize: const Size.fromHeight(44),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: tabsBar,
                    ),
                  ),
                ),
        ),
        body: CmpPageBody(
          maxWidth: 760,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: stack,
        ),
      ),
    );
  }

  Widget _metaRow(IconData icon, Widget child, CmpPalette p) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 15, color: p.muted),
          ),
          const SizedBox(width: 8),
          Expanded(child: child),
        ],
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    final TextStyle metaStyle = TextStyle(
      fontSize: AppTextSize.bodySm,
      height: 1.5,
      color: p.text,
    );
    final List<Widget> rows = <Widget>[
      ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.xxl),
        child: SizedBox(
          width: double.infinity,
          height: widget.embedded ? 140 : 190,
          child: entry.coverUrl != null && entry.coverUrl!.isNotEmpty
              ? Image.network(
                  entry.coverUrl!,
                  fit: BoxFit.cover,
                  errorBuilder:
                      (BuildContext context, Object error, StackTrace? stack) =>
                          _coverPlaceholder(p),
                )
              : _coverPlaceholder(p),
        ),
      ),
      const SizedBox(height: AppSpacing.s3),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(
              _title.isEmpty ? itemPlaceholderTitle : _title,
              style: TextStyle(
                fontSize: AppTextSize.title,
                height: 1.3,
                fontWeight: FontWeight.w700,
                color: entry.gone ? p.muted : p.text,
              ),
            ),
          ),
          if (_canRename)
            TextButton(
              key: const ValueKey<String>('detail-rename-title'),
              onPressed: _renameTitle,
              child: const Text(renameTitleAction),
            ),
          if (entry.gone) ...<Widget>[
            const SizedBox(width: 4),
            const CmpStatusChip(label: statusGone, tone: CmpTone.danger),
          ],
        ],
      ),
      // 详情页的「标题待补」标记：**标题下方单独一行**（#231 §3），muted、
      // 不是错误态、**不可点**（用 Text 而不是按钮）。
      if (_titleMissing) ...<Widget>[
        const SizedBox(height: 4),
        Row(
          children: <Widget>[
            Icon(Icons.info_outline, size: 14, color: p.warn),
            const SizedBox(width: 4),
            Text(
              linkAddPendingTitle,
              style: TextStyle(
                fontSize: AppTextSize.sm,
                fontWeight: FontWeight.w600,
                color: p.warn,
              ),
            ),
          ],
        ),
      ],
      const SizedBox(height: AppSpacing.s3),
      CmpSurface(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (entry.author.isNotEmpty)
              _metaRow(
                Icons.person_outline_rounded,
                Text(
                  detailAuthorValue.replaceAll('{author}', entry.author),
                  style: metaStyle,
                ),
                p,
              ),
            if (entry.sourceFolder.isNotEmpty)
              _metaRow(
                Icons.folder_outlined,
                Text(
                  detailFolderValue
                      .replaceAll('{sourceFolder}', entry.sourceFolder),
                  style: metaStyle,
                ),
                p,
              ),
            _metaRow(
              Icons.public_rounded,
              Text(
                detailPlatformValue.replaceAll('{platform}', entry.platform),
                style: metaStyle,
              ),
              p,
            ),
            _metaRow(
              Icons.schedule_rounded,
              Text(
                detailCollectedAtValue.replaceAll(
                  '{collectedAt}',
                  entry.timeUnknown || entry.collectedAt == null
                      ? timeUnknown
                      : _formatTime(entry.collectedAt!),
                ),
                style: metaStyle,
              ),
              p,
            ),
          ],
        ),
      ),
      if (entry.summary.isNotEmpty) ...<Widget>[
        const SizedBox(height: AppSpacing.s3),
        CmpSurface(
          padding: const EdgeInsets.all(AppSpacing.s3),
          child: Text(
            entry.summary,
            style: TextStyle(
              fontSize: AppTextSize.bodySm,
              height: 1.7,
              color: p.text,
            ),
          ),
        ),
      ],
      if (entry.tags.isNotEmpty) ...<Widget>[
        const SizedBox(height: AppSpacing.s3),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: entry.tags
              .map((String tag) => Chip(label: Text(tag)))
              .toList(),
        ),
      ],
      if (entry.note.isNotEmpty) ...<Widget>[
        const SizedBox(height: AppSpacing.s3),
        CmpBanner(
          message: detailNoteValue.replaceAll('{note}', entry.note),
          tone: CmpTone.warn,
          icon: Icons.sticky_note_2_outlined,
        ),
      ],
      const SizedBox(height: AppSpacing.s4),
      if (entry.syncUnits.isEmpty)
        CmpSurface(
          padding: const EdgeInsets.all(AppSpacing.s3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                emptySyncUnitsTitle,
                style: TextStyle(
                  fontSize: AppTextSize.bodySm,
                  fontWeight: FontWeight.w600,
                  color: p.text,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                emptySyncUnitsDesc,
                style: TextStyle(fontSize: AppTextSize.sm, color: p.muted),
              ),
            ],
          ),
        )
      else
        for (final DetailSyncUnit unit in entry.syncUnits)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.s2),
            child: CmpSurface(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          unit.name,
                          style: TextStyle(
                            fontSize: AppTextSize.bodySm,
                            fontWeight: FontWeight.w600,
                            color: p.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          unit.lastSync,
                          style: TextStyle(
                              fontSize: AppTextSize.xs, color: p.muted),
                        ),
                      ],
                    ),
                  ),
                  unit.failed
                      ? const CmpStatusChip(
                          label: unitStatusFailedChip, tone: CmpTone.danger)
                      : const CmpStatusChip(
                          label: statusNormal, tone: CmpTone.success),
                ],
              ),
            ),
          ),
    ];
    return ListView(
      padding: EdgeInsets.fromLTRB(
          widget.embedded ? 12 : 0, 12, widget.embedded ? 12 : 0, 24),
      children: rows,
    );
  }

  Widget _coverPlaceholder(CmpPalette p) => Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[p.surface2, p.surface],
          ),
        ),
        child: Icon(Icons.image, size: 30, color: p.muted),
      );

  Widget _buildComments(BuildContext context) {
    if (entry.commentsFailed) {
      return CmpEmptyState(
        icon: Icons.error_outline_rounded,
        title: failComments('未知错误'),
        primary: FilledButton(
            onPressed: () {}, child: const Text(btnRetryComments)),
      );
    }
    return const CmpEmptyState(
      icon: Icons.mode_comment_outlined,
      title: emptyCommentsTitle,
    );
  }

  Widget _buildOriginal(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    final OpenAction action = _action;
    final String linkForm =
        entry.scheme.isNotEmpty ? '${entry.platform} App' : '网页';
    return ListView(
      padding: EdgeInsets.fromLTRB(
          widget.embedded ? 12 : 0, 12, widget.embedded ? 12 : 0, 24),
      children: <Widget>[
        if (action.visible)
          SizedBox(
            height: 46,
            child: FilledButton(
              onPressed: action.enabled ? _open : null,
              child: Text(action.label),
            ),
          ),
        if (action.note != null) ...<Widget>[
          const SizedBox(height: AppSpacing.s2),
          Text(
            action.note!,
            style: TextStyle(fontSize: AppTextSize.bodySm, color: p.muted),
          ),
        ],
        const SizedBox(height: AppSpacing.s3),
        SizedBox(
          height: 44,
          child: OutlinedButton(
            onPressed: entry.hasLink ? _copyLink : null,
            child: const Text(btnCopyLink),
          ),
        ),
        const SizedBox(height: AppSpacing.s3),
        Text(
          detailWillOpen
              .replaceAll('{platform}', entry.platform)
              .replaceAll('{linkForm}', linkForm),
          style: TextStyle(fontSize: AppTextSize.sm, color: p.muted),
        ),
        if (_openFailure != null) ...<Widget>[
          const SizedBox(height: AppSpacing.s3),
          CmpBanner(message: _openFailure!, tone: CmpTone.danger),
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
