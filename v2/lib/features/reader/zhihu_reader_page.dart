/// 阅读页：平台内容层 + 本软件外壳层。
///
/// 内容区按统一内容模型呈现标题、作者、正文段落/图片/引用/代码与互动数据，
/// 应用外壳负责顶部栏、本机信息栏（备注、标签、来源、复制链接）与
/// 亮暗主题下的自有「纸页」风格。
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_common.dart';
import 'package:bookmarkhub_android/ui/services/clipboard_image.dart';

import 'package:bookmarkhub_android/domain/content/content_source.dart';
import 'package:bookmarkhub_android/domain/content/content_document.dart';
import 'package:bookmarkhub_android/features/inbox/detail_strings.dart';
import 'package:bookmarkhub_android/features/inbox/entry_detail_models.dart';
import 'package:bookmarkhub_android/features/inbox/link_add_strings.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/domain/platform/platform.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:bookmarkhub_android/features/reader/xiaoheihe_reader_strings.dart';
import 'package:bookmarkhub_android/features/reader/xiaohongshu_reader_strings.dart';
import 'package:bookmarkhub_android/features/reader/zhihu_reader_strings.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_icons.dart';

part 'zhihu_reader_content.dart';
part 'zhihu_reader_local_panel.dart';

/// 阅读器平台类型：内容渲染共用一套纸页外壳，仅强调色与少数文案按平台区分。
enum ReaderPlatform { zhihu, xiaoheihe, xiaohongshu }

/// 本应用阅读器自有配色：暖纸面 + 墨色文字 + 青绿应用强调色，
/// 平台强调色只用于平台内容区内的链接、互动数据与徽标。
class _ReaderColors {
  const _ReaderColors({
    required this.page,
    required this.sheet,
    required this.panel,
    required this.border,
    required this.line,
    required this.text,
    required this.muted,
    required this.accent,
    required this.accentSoft,
    required this.platformAccent,
    required this.platformSoft,
    required this.quoteBg,
    required this.codeBg,
    required this.danger,
    required this.dangerSoft,
  });

  final Color page;
  final Color sheet;
  final Color panel;
  final Color border;
  final Color line;
  final Color text;
  final Color muted;
  final Color accent;
  final Color accentSoft;
  final Color platformAccent;
  final Color platformSoft;
  final Color quoteBg;
  final Color codeBg;
  final Color danger;
  final Color dangerSoft;

  static _ReaderColors of(BuildContext context, ReaderPlatform platform) {
    final bool dark = FluentTheme.of(context).brightness == Brightness.dark;
    final V2Palette palette = V2Palette.of(context);
    final bool xhh = platform == ReaderPlatform.xiaoheihe;
    final bool xhs = platform == ReaderPlatform.xiaohongshu;
    if (dark) {
      return _ReaderColors(
        page: const Color(0xFF121110),
        sheet: const Color(0xFF1C1A18),
        panel: const Color(0xFF171513),
        border: const Color(0xFF34302B),
        line: const Color(0xFF2B2723),
        text: const Color(0xFFF2EEE8),
        muted: const Color(0xFF9A9388),
        accent: palette.primary,
        accentSoft: palette.primarySoft,
        platformAccent: xhs
            ? const Color(0xFFFF6B81)
            : (xhh ? const Color(0xFFFFA07A) : const Color(0xFF77B7FF)),
        platformSoft: xhs
            ? const Color(0xFF3A1A22)
            : (xhh ? const Color(0xFF3A2118) : const Color(0xFF15263D)),
        quoteBg: const Color(0xFF24201C),
        codeBg: const Color(0xFF26221E),
        danger: palette.danger,
        dangerSoft: palette.dangerSoft,
      );
    }
    return _ReaderColors(
      page: const Color(0xFFF4F3F0),
      sheet: const Color(0xFFFFFFFF),
      panel: const Color(0xFFFBFAF8),
      border: const Color(0xFFE7E4DE),
      line: const Color(0xFFEFECE7),
      text: const Color(0xFF1E1B18),
      muted: const Color(0xFF868077),
      accent: palette.primary,
      accentSoft: palette.primarySoft,
      platformAccent: xhs
          ? const Color(0xFFFF2442)
          : (xhh ? const Color(0xFFD9552F) : const Color(0xFF1677FF)),
      platformSoft: xhs
          ? const Color(0xFFFFF0F2)
          : (xhh ? const Color(0xFFFFF0E9) : const Color(0xFFEAF3FF)),
      quoteBg: const Color(0xFFFAF8F4),
      codeBg: const Color(0xFFF5F2EC),
      danger: palette.danger,
      dangerSoft: palette.dangerSoft,
    );
  }
}

class ZhihuReaderPage extends StatefulWidget {
  const ZhihuReaderPage({
    super.key,
    required this.entry,
    this.contentSource,
    this.platform = ReaderPlatform.zhihu,
    this.syncUnits = const <DetailSyncUnit>[],
    this.embedded = false,
    this.onCopyLink,
    this.onClose,
  });

  final FavEntry entry;
  final ContentSource? contentSource;
  final ReaderPlatform platform;
  final List<DetailSyncUnit> syncUnits;
  final bool embedded;
  final Future<void> Function(String text)? onCopyLink;

  /// 宽屏内嵌阅读时关闭当前条目的回调。
  final VoidCallback? onClose;

  @override
  State<ZhihuReaderPage> createState() => _ZhihuReaderPageState();
}

class _ZhihuReaderPageState extends State<ZhihuReaderPage> {
  ContentDocument? _doc;
  bool _loading = false;
  bool _refreshing = false;
  bool _fromCache = false;
  bool _cacheRefreshFailed = false;
  String? _errorText;
  int _requestToken = 0;
  OverlayEntry? _imageMenuEntry;
  bool _imageMenuOpen = false;

  @override
  void dispose() {
    final OverlayEntry? entry = _imageMenuEntry;
    if (entry != null && entry.mounted) entry.remove();
    _imageMenuEntry = null;
    _imageMenuOpen = false;
    super.dispose();
  }

  FavEntry get entry => widget.entry;

  bool get _isXiaoheihe => widget.platform == ReaderPlatform.xiaoheihe;

  bool get _isXiaohongshu => widget.platform == ReaderPlatform.xiaohongshu;

  String _identityOf(FavEntry value) => value.rowId.isNotEmpty
      ? 'row:${value.rowId}'
      : '${value.platformKey}:${value.id}';

  String get _itemId => entry.rowId.isNotEmpty
      ? entry.rowId
      : '${_isXiaohongshu ? platformXiaohongshu : (_isXiaoheihe ? 'xiaoheihe' : 'zhihu')}:${entry.id}:favorite';

  String get _displayTitle {
    final String? docTitle = _doc?.title;
    if (docTitle != null && docTitle.trim().isNotEmpty) return docTitle;
    return entry.title.trim().isEmpty ? itemPlaceholderTitle : entry.title;
  }

  String get _appBarTitle => _displayTitle;

  ContentTarget get _target => ContentTarget(
    itemId: _itemId,
    nativeId: entry.id,
    contentType: entry.contentType.trim().isEmpty
        ? (_isXiaohongshu
              ? 'note'
              : (_isXiaoheihe ? 'link' : 'answer'))
        : entry.contentType.trim(),
    questionId: entry.questionId,
    sourceUrl: entry.url,
    fallbackTitle: entry.title,
    fallbackAuthor: entry.authorName,
    fallbackSummary: entry.summary,
  );

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  @override
  void didUpdateWidget(covariant ZhihuReaderPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_identityOf(oldWidget.entry) == _identityOf(widget.entry)) return;
    // 同类型阅读页复用到另一条收藏时，清空上一条正文、错误与本地标题，重新抓取。
    _requestToken++;
    _doc = null;
    _loading = false;
    _refreshing = false;
    _fromCache = false;
    _cacheRefreshFailed = false;
    _errorText = null;
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final int token = ++_requestToken;
    final ContentSource? source = widget.contentSource;
    if (source == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    if (mounted) {
      setState(() {
        _loading = true;
        _errorText = null;
      });
    }
    ContentDocument? cached;
    try {
      cached = await source.cached(_itemId);
    } catch (_) {
      cached = null;
    }
    if (!mounted || token != _requestToken) return;
    if (cached != null) {
      setState(() {
        _doc = cached;
        _fromCache = true;
        _loading = true;
      });
    }
    await _fetch(silent: cached != null, token: token);
  }

  Future<void> _fetch({bool silent = false, int? token}) async {
    final int request = token ?? ++_requestToken;
    final ContentSource? source = widget.contentSource;
    if (source == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    if (mounted) {
      setState(() {
        if (_doc == null) {
          _loading = true;
        } else {
          _refreshing = true;
        }
        _errorText = null;
        _cacheRefreshFailed = false;
      });
    }
    try {
      final ContentDocument doc = await source.fetch(_target);
      if (!mounted || request != _requestToken) return;
      setState(() {
        _doc = doc;
        _fromCache = false;
        _loading = false;
        _refreshing = false;
        _errorText = null;
        _cacheRefreshFailed = false;
      });
    } catch (error) {
      if (!mounted || request != _requestToken) return;
      final String message = _errorMessage(error);
      setState(() {
        _loading = false;
        _refreshing = false;
        if (_doc == null) {
          _errorText = message;
        } else {
          _cacheRefreshFailed = true;
        }
      });
      if (!silent && _doc != null) {
        _showMessage(message);
      }
    }
  }

  String _errorMessage(Object error) {
    ContentFailureKind? kind;
    if (error is ContentException) {
      kind = error.kind;
    }
    switch (kind) {
      case ContentFailureKind.authRequired:
        return _isXiaohongshu
            ? xiaohongshuReaderLoginRequired
            : (_isXiaoheihe
                  ? xiaoheiheReaderLoginRequired
                  : zhihuReaderLoginRequired);
      case ContentFailureKind.riskControl:
        return _isXiaohongshu
            ? xiaohongshuReaderRiskControl
            : (_isXiaoheihe
                  ? xiaoheiheReaderRiskControl
                  : zhihuReaderRiskControl);
      case ContentFailureKind.network:
        return zhihuReaderNetworkError;
      case ContentFailureKind.empty:
        return zhihuReaderEmpty;
      case null:
        return zhihuReaderNetworkError;
    }
  }

  Future<void> _copyLink() async {
    final String link = entry.url.isNotEmpty
        ? entry.url
        : _doc?.sourceUrl ?? '';
    if (link.isEmpty) return;
    if (widget.onCopyLink != null) {
      await widget.onCopyLink!(link);
    } else {
      await Clipboard.setData(ClipboardData(text: link));
    }
    if (!mounted) return;
    _showMessage(toastLinkCopied(entry.title));
  }

  bool get _hasBodyText {
    final ContentDocument? doc = _doc;
    if (doc != null && doc.blocks.isNotEmpty) return true;
    return entry.summary.trim().isNotEmpty;
  }

  String _plainBodyText() {
    final ContentDocument? doc = _doc;
    if (doc != null && doc.blocks.isNotEmpty) {
      final List<String> parts = <String>[];
      for (final ContentBlock block in doc.blocks) {
        final String text = _blockPlainText(block).trim();
        if (text.isNotEmpty) parts.add(text);
      }
      return parts.join('\n\n');
    }
    return entry.summary.trim();
  }

  String _blockPlainText(ContentBlock block) {
    switch (block) {
      case ParagraphBlock(spans: final List<ContentSpan> spans):
        return spans.map((ContentSpan span) => span.text).join();
      case QuoteBlock(spans: final List<ContentSpan> spans):
        return spans.map((ContentSpan span) => span.text).join();
      case HeadingBlock(text: final String text):
        return text;
      case ImageBlock():
        return block.caption ?? '';
      case CodeBlock(text: final String text):
        return text;
      case ListBlock(
        items: final List<String> items,
        ordered: final bool ordered,
      ):
        return <String>[
          for (int i = 0; i < items.length; i++)
            ordered ? '${i + 1}. ${items[i]}' : '· ${items[i]}',
        ].join('\n');
      case DividerBlock():
        return '';
    }
  }

  Future<void> _copyBody() async {
    final String text = _plainBodyText();
    if (text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    _showMessage(toastTextCopied);
  }

  Future<Uint8List?> _fetchImageBytes(String url) async {
    final Uri? uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) return null;
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    try {
      final HttpClientRequest request = await client.getUrl(uri);
      final HttpClientResponse response = await request.close();
      if (response.statusCode != 200) return null;
      final BytesBuilder builder = BytesBuilder(copy: false);
      await for (final List<int> chunk in response) {
        builder.add(chunk);
      }
      return builder.takeBytes();
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _copyImage(String url) async {
    final Uint8List? bytes = await _fetchImageBytes(url);
    if (bytes == null) {
      if (mounted) _showMessage(toastImageCopyFailed);
      return;
    }
    final bool ok = await ClipboardImage.copyBytes(bytes);
    if (!mounted) return;
    _showMessage(ok ? toastImageCopied : toastImageCopyFailed);
  }

  Future<void> _copyImageLink(String url) async {
    if (url.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    _showMessage(toastImageLinkCopied);
  }

  Widget _buildTextContextMenu(
    _ReaderColors rc,
    SelectableRegionState state,
  ) {
    // 图片右键会同时触发图片菜单和选区菜单，图片菜单已弹出时不再叠加文本菜单。
    if (_imageMenuOpen) return const SizedBox.shrink();
    final List<_ReaderMenuItem> items = <_ReaderMenuItem>[];
    ContextMenuButtonItem? copyItem;
    ContextMenuButtonItem? selectAllItem;
    for (final ContextMenuButtonItem item in state.contextMenuButtonItems) {
      if (item.kind == ContextMenuButtonKind.copy) copyItem = item;
      if (item.kind == ContextMenuButtonKind.selectAll) selectAllItem = item;
    }
    if (copyItem != null) {
      items.add(
        _ReaderMenuItem(
          label: zhihuReaderCopySelected,
          icon: V2Icons.copy,
          onTap: () {
            state.hideToolbar();
            copyItem?.onPressed?.call();
          },
        ),
      );
    }
    if (_hasBodyText) {
      items.add(
        _ReaderMenuItem(
          label: zhihuReaderCopyTextTooltip,
          icon: V2Icons.document,
          onTap: () {
            state.hideToolbar();
            _copyBody();
          },
        ),
      );
    }
    if (selectAllItem != null) {
      items.add(
        _ReaderMenuItem(
          label: zhihuReaderSelectAll,
          icon: V2Icons.checkMark,
          onTap: () {
            state.hideToolbar();
            selectAllItem?.onPressed?.call();
          },
        ),
      );
    }
    return _ReaderContextMenu(
      anchor: state.contextMenuAnchors.primaryAnchor,
      items: items,
    );
  }

  void _showImageMenu(
    BuildContext anchorContext,
    Offset globalPosition,
    ImageBlock block,
  ) {
    final OverlayState overlay = Overlay.of(anchorContext, rootOverlay: true);
    final OverlayEntry? previous = _imageMenuEntry;
    if (previous != null && previous.mounted) previous.remove();
    late OverlayEntry entry;
    void close() {
      if (entry.mounted) entry.remove();
      if (identical(_imageMenuEntry, entry)) {
        _imageMenuEntry = null;
        _imageMenuOpen = false;
      }
    }

    final List<_ReaderMenuItem> items = <_ReaderMenuItem>[
      _ReaderMenuItem(
        label: zhihuReaderCopyImage,
        icon: V2Icons.imageCopy,
        onTap: () {
          close();
          _copyImage(block.url);
        },
      ),
      _ReaderMenuItem(
        label: zhihuReaderCopyImageLink,
        icon: V2Icons.link,
        onTap: () {
          close();
          _copyImageLink(block.url);
        },
      ),
    ];
    entry = OverlayEntry(
      builder: (BuildContext overlayContext) {
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            const double menuWidth = 176;
            const double itemHeight = 34;
            const double menuHeight = itemHeight * 2 + 10;
            final double maxLeft = constraints.maxWidth - menuWidth - 8;
            final double maxTop = constraints.maxHeight - menuHeight - 8;
            final double left = globalPosition.dx
                .clamp(8.0, maxLeft < 8.0 ? 8.0 : maxLeft)
                .toDouble();
            final double top = globalPosition.dy
                .clamp(8.0, maxTop < 8.0 ? 8.0 : maxTop)
                .toDouble();
            return Stack(
              children: <Widget>[
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: close,
                    onSecondaryTap: close,
                    child: const SizedBox.expand(),
                  ),
                ),
                Positioned(
                  left: left,
                  top: top,
                  child: _ReaderMenuSurface(
                    width: menuWidth,
                    items: items,
                    onDismiss: close,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
    _imageMenuEntry = entry;
    _imageMenuOpen = true;
    overlay.insert(entry);
  }

  void _showMessage(String message) {
    if (!mounted) return;
    showV2Toast(context, message);
  }

  String get _typeLabel {
    if (_isXiaohongshu) return xiaohongshuReaderNoteLabel;
    if (_isXiaoheihe) return xiaoheiheReaderPostLabel;
    final String type = _doc?.contentType ?? entry.contentType;
    switch (type) {
      case 'article':
        return zhihuReaderArticleLabel;
      case 'pin':
        return zhihuReaderPinLabel;
      case 'answer':
      default:
        return zhihuReaderAnswerLabel;
    }
  }

  String get _loadingText => _isXiaohongshu
      ? xiaohongshuReaderLoading
      : (_isXiaoheihe ? xiaoheiheReaderLoading : zhihuReaderLoading);

  String get _authorUnknownText => _isXiaohongshu
      ? xiaohongshuReaderAuthorUnknown
      : (_isXiaoheihe ? xiaoheiheReaderAuthorUnknown : zhihuReaderAuthorUnknown);

  @override
  Widget build(BuildContext context) {
    final _ReaderColors rc = _ReaderColors.of(context, widget.platform);
    if (widget.embedded) {
      return ColoredBox(
        color: rc.page,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool sideInfo = constraints.maxWidth >= 1040;
            return Column(
              children: <Widget>[
                _buildToolbar(rc, embedded: true),
                Expanded(
                  child: sideInfo
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Expanded(
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.fromLTRB(
                                  28,
                                  24,
                                  20,
                                  40,
                                ),
                                child: Center(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 760,
                                    ),
                                    child: _buildReaderSheet(rc),
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 304,
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.fromLTRB(
                                  0,
                                  24,
                                  24,
                                  40,
                                ),
                                child: _buildLocalPanel(rc),
                              ),
                            ),
                          ],
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 760),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  _buildReaderSheet(rc),
                                  const SizedBox(height: AppSpacing.s4),
                                  _buildLocalPanel(rc),
                                ],
                              ),
                            ),
                          ),
                        ),
                ),
              ],
            );
          },
        ),
      );
    }
    return V2Scaffold(
      backgroundColor: rc.page,
      appBar: V2AppBar(
        backgroundColor: rc.page,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          key: const ValueKey<String>('app-bar-back'),
          onPressed: () => Navigator.of(context).maybePop(),
          icon: Icon(V2Icons.back, size: 18, color: rc.text),
        ),
        title: Row(
          children: <Widget>[
            Text(
              entry.platform,
              style: TextStyle(
                fontSize: AppTextSize.sm,
                fontWeight: FontWeight.w600,
                color: rc.muted,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                '/',
                style: TextStyle(fontSize: AppTextSize.sm, color: rc.border),
              ),
            ),
            Expanded(
              child: Text(
                _appBarTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppTextSize.bodySm,
                  fontWeight: FontWeight.w600,
                  color: rc.text,
                ),
              ),
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            key: const ValueKey<String>('zhihu-reader-copy-top'),
            onPressed: _copyLink,
            icon: Icon(V2Icons.link, size: 19, color: rc.text),
          ),
          if (widget.contentSource != null)
            IconButton(
              key: const ValueKey<String>('zhihu-reader-refresh'),
              onPressed: _loading || _refreshing ? null : () => _fetch(),
              icon: _refreshing
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: ProgressRing(
                        strokeWidth: 2,
                        activeColor: rc.accent,
                      ),
                    )
                  : Icon(V2Icons.refresh, color: rc.text),
            ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: rc.border),
        ),
      ),
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool wide = constraints.maxWidth >= 1080;
          if (wide) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(28, 20, 16, 40),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: _buildReaderSheet(rc),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 304,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(0, 20, 24, 40),
                    child: _buildLocalPanel(rc),
                  ),
                ),
              ],
            );
          }
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _buildReaderSheet(rc),
                    const SizedBox(height: AppSpacing.s4),
                    _buildLocalPanel(rc),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildToolbar(_ReaderColors rc, {required bool embedded}) {
    if (!embedded) return const SizedBox.shrink();
    return Container(
      height: 54,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: rc.sheet,
        border: Border(bottom: BorderSide(color: rc.border)),
      ),
      child: Row(
        children: <Widget>[
          Icon(V2Icons.readingMode, size: 18, color: rc.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _appBarTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppTextSize.body,
                fontWeight: FontWeight.w600,
                color: rc.text,
              ),
            ),
          ),
          if (widget.contentSource != null)
            IconButton(
              key: const ValueKey<String>('zhihu-reader-refresh'),
              onPressed: _loading || _refreshing ? null : () => _fetch(),
              icon: _refreshing
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: ProgressRing(
                        strokeWidth: 2,
                        activeColor: rc.accent,
                      ),
                    )
                  : Icon(V2Icons.refresh, size: 20, color: rc.muted),
            ),
          if (widget.onClose != null)
            IconButton(
              key: const ValueKey<String>('reader-close-button'),
              onPressed: widget.onClose,
              icon: Icon(V2Icons.cancel, size: 20, color: rc.text),
            ),
        ],
      ),
    );
  }

  Widget _buildReaderSheet(_ReaderColors rc) {
    final ContentDocument? doc = _doc;
    final bool dark = FluentTheme.of(context).brightness == Brightness.dark;
    final Color selectionColor = rc.accent.withValues(
      alpha: dark ? 0.38 : 0.22,
    );
    return Container(
      decoration: BoxDecoration(
        color: rc.sheet,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: rc.border),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(28, 28, 28, 34),
      child: DefaultSelectionStyle(
        selectionColor: selectionColor,
        cursorColor: rc.accent,
        child: SelectionArea(
          contextMenuBuilder:
              (BuildContext menuContext, SelectableRegionState state) =>
                  _buildTextContextMenu(rc, state),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _buildReaderHeader(rc),
              const SizedBox(height: AppSpacing.s4),
              _buildStatusBanners(rc),
              if (_loading && doc == null)
                _buildLoading(rc)
              else ...<Widget>[
                if (doc != null && doc.blocks.isNotEmpty)
                  ..._renderBlocks(rc, doc.blocks)
                else
                  _buildFallback(rc),
                if (doc != null && doc.isSummaryOnly) ...<Widget>[
                  const SizedBox(height: AppSpacing.s3),
                  _buildInlineBanner(
                    rc,
                    zhihuReaderSummaryOnly,
                    actionLabel: widget.contentSource == null
                        ? null
                        : zhihuReaderLoadFull,
                    onAction: widget.contentSource == null
                        ? null
                        : () => _fetch(),
                  ),
                ],
                if (doc != null && !doc.metrics.isEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.s5),
                  _buildMetrics(rc, doc.metrics),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
