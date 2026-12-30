import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:bookmarkhub_android/features/inbox/link_add_strings.dart';
import 'package:bookmarkhub_android/ui/theme/app_theme.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/widgets/cmp.dart';
import 'package:bookmarkhub_android/features/inbox/detail_strings.dart';
import 'package:bookmarkhub_android/features/inbox/entry_detail_models.dart';
import 'package:bookmarkhub_android/features/inbox/open_platform_service.dart';

// ── 详情页 ─────────────────────────────────────────────────────────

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

  @override
  State<EntryDetailPage> createState() => _EntryDetailPageState();
}

class _EntryDetailPageState extends State<EntryDetailPage> {
  int _tab = 0;
  String? _openFailure;

  EntryDetail get entry => widget.entry;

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
              entry.title.isEmpty ? itemPlaceholderTitle : entry.title,
              style: TextStyle(
                fontSize: AppTextSize.title,
                height: 1.3,
                fontWeight: FontWeight.w700,
                color: entry.gone ? p.muted : p.text,
              ),
            ),
          ),
          if (entry.gone) ...<Widget>[
            const SizedBox(width: 4),
            const CmpStatusChip(label: statusGone, tone: CmpTone.danger),
          ],
        ],
      ),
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
