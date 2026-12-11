import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

// ── 文案（逐字照 #155《条目详情三tab与内容浏览业务口径》）────────

const String btnOpenPlatform = '打开原平台';
const String btnCopyLink = '复制链接';
const String detailBrowserNote = '将在系统默认浏览器中打开';
const String detailNoLink = '这条没有原链接，无法跳转';
const String detailOpenSearch = '打开平台搜索页';
const String detailOpenSearchNote = '原内容可能已删除，可在平台里搜标题';
const String failOpenPlatform = '打不开浏览器，可以复制链接手动打开';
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
    label: '在浏览器打开',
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
  });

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
      const SizedBox(height: 12),
      Row(
        children: <Widget>[
          Expanded(
            child: Text(
              entry.title.isEmpty ? '未命名内容' : entry.title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: entry.gone ? scheme.onSurfaceVariant : null,
              ),
            ),
          ),
          if (entry.gone) const Chip(label: Text(statusGone)),
        ],
      ),
      const SizedBox(height: 8),
      if (entry.author.isNotEmpty) Text('作者：${entry.author}'),
      if (entry.sourceFolder.isNotEmpty) Text('来源夹：${entry.sourceFolder}'),
      Text('平台：${entry.platform}'),
      Text(
        '收藏时间：${entry.timeUnknown || entry.collectedAt == null ? timeUnknown : _formatTime(entry.collectedAt!)}',
      ),
      if (entry.summary.isNotEmpty) ...<Widget>[
        const SizedBox(height: 8),
        Text(entry.summary),
      ],
      if (entry.tags.isNotEmpty) ...<Widget>[
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          children:
              entry.tags.map((String tag) => Chip(label: Text(tag))).toList(),
        ),
      ],
      if (entry.note.isNotEmpty) ...<Widget>[
        const SizedBox(height: 8),
        Text('备注：${entry.note}'),
      ],
      const Divider(height: 24),
      if (entry.syncUnits.isEmpty) ...<Widget>[
        const Text(emptySyncUnitsTitle),
        const SizedBox(height: 4),
        const Text(emptySyncUnitsDesc),
      ] else
        for (final DetailSyncUnit unit in entry.syncUnits)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(unit.name),
            subtitle: Text(unit.lastSync),
            trailing: unit.failed
                ? const Chip(label: Text('同步失败'))
                : const Chip(label: Text('正常')),
          ),
    ];
    return ListView(padding: const EdgeInsets.all(16), children: rows);
  }

  Widget _coverPlaceholder(ColorScheme scheme) => Container(
        height: 180,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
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
            const SizedBox(height: 8),
            FilledButton(onPressed: () {}, child: const Text('重试')),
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
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        if (action.visible)
          FilledButton(
            onPressed: action.enabled ? _open : null,
            child: Text(action.label),
          ),
        if (action.note != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            action.note!,
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: entry.hasLink ? _copyLink : null,
          child: const Text(btnCopyLink),
        ),
        const SizedBox(height: 12),
        Text(
          '将打开：${entry.platform} · $linkForm',
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
        if (_openFailure != null) ...<Widget>[
          const SizedBox(height: 12),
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
