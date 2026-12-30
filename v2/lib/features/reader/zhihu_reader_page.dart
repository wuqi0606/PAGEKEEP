/// 知乎阅读页：平台内容层 + 本软件外壳层。
///
/// 内容区按知乎的阅读层级呈现问题标题、答主、正文段落/图片/引用/代码与互动数据，
/// 应用外壳负责顶部栏、本机信息栏（备注、标签、来源、重命名、复制链接）与
/// 亮暗主题下的自有「纸页」风格。
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../content/document.dart';
import '../../content/zhihu_content.dart';
import '../../item_detail.dart';
import '../../link_add.dart';
import '../../models.dart';
import '../../ui/theme/tokens.dart';
import 'zhihu_reader_strings.dart';

/// 本应用阅读器自有配色：暖纸面 + 墨色文字 + 青绿应用强调色，
/// 知乎蓝只用于平台内容区内的链接、互动数据与徽标。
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
    required this.zhihuBlue,
    required this.zhihuSoft,
    required this.quoteBg,
    required this.codeBg,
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
  final Color zhihuBlue;
  final Color zhihuSoft;
  final Color quoteBg;
  final Color codeBg;

  static _ReaderColors of(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    if (dark) {
      return const _ReaderColors(
        page: Color(0xFF0F1115),
        sheet: Color(0xFF181B22),
        panel: Color(0xFF14171D),
        border: Color(0xFF2C313B),
        line: Color(0xFF2A2F39),
        text: Color(0xFFECE9E2),
        muted: Color(0xFF9B978F),
        accent: Color(0xFF5EEAD4),
        accentSoft: Color(0xFF12312D),
        zhihuBlue: Color(0xFF77B7FF),
        zhihuSoft: Color(0xFF14263D),
        quoteBg: Color(0xFF1E232C),
        codeBg: Color(0xFF20252E),
      );
    }
    return const _ReaderColors(
      page: AppColors.bg,
      sheet: Color(0xFFFFFDF8),
      panel: Color(0xFFF9F6EF),
      border: Color(0xFFE8E1D4),
      line: Color(0xFFEDE6DA),
      text: Color(0xFF1F1D1A),
      muted: Color(0xFF7B756B),
      accent: Color(0xFF0F766E),
      accentSoft: Color(0xFFE4F3F0),
      zhihuBlue: Color(0xFF056DE8),
      zhihuSoft: Color(0xFFEAF3FF),
      quoteBg: Color(0xFFF7F4EE),
      codeBg: Color(0xFFF2EEE6),
    );
  }
}

class ZhihuReaderPage extends StatefulWidget {
  const ZhihuReaderPage({
    super.key,
    required this.entry,
    this.contentSource,
    this.embedded = false,
    this.onRenameTitle,
    this.onCopyLink,
    this.onClose,
  });

  final FavEntry entry;
  final ZhihuContentSource? contentSource;
  final bool embedded;
  final Future<bool> Function(String newTitle)? onRenameTitle;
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
  String? _localTitle;
  int _requestToken = 0;

  FavEntry get entry => widget.entry;

  String _identityOf(FavEntry value) =>
      value.rowId.isNotEmpty ? 'row:${value.rowId}' : '${value.platformKey}:${value.id}';

  String get _itemId =>
      entry.rowId.isNotEmpty ? entry.rowId : 'zhihu:${entry.id}:favorite';

  String get _displayTitle {
    if (_localTitle != null) return _localTitle!;
    final String? docTitle = _doc?.title;
    if (docTitle != null && docTitle.trim().isNotEmpty) return docTitle;
    return entry.title.trim().isEmpty ? itemPlaceholderTitle : entry.title;
  }

  String get _title => _displayTitle;

  String get _appBarTitle => _displayTitle;

  ZhihuContentTarget get _target => ZhihuContentTarget(
        itemId: _itemId,
        nativeId: entry.id,
        contentType: entry.contentType.trim().isEmpty
            ? 'answer'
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
    _localTitle = null;
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final int token = ++_requestToken;
    final ZhihuContentSource? source = widget.contentSource;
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
    final ZhihuContentSource? source = widget.contentSource;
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
    if (error is ZhihuContentException) {
      switch (error.kind) {
        case ZhihuContentFailureKind.authRequired:
          return zhihuReaderLoginRequired;
        case ZhihuContentFailureKind.riskControl:
          return zhihuReaderRiskControl;
        case ZhihuContentFailureKind.network:
          return zhihuReaderNetworkError;
        case ZhihuContentFailureKind.empty:
          return zhihuReaderEmpty;
      }
    }
    return zhihuReaderNetworkError;
  }

  Future<void> _renameTitle() async {
    final Future<bool> Function(String)? save = widget.onRenameTitle;
    if (save == null || entry.rowId.isEmpty) return;
    final String? input = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => _RenameDialog(initial: _title),
    );
    if (input == null || input.isEmpty) return;
    final bool ok = await save(input);
    if (!mounted) return;
    if (!ok) {
      _showMessage(renameTitleFailed);
      return;
    }
    setState(() => _localTitle = input);
  }

  Future<void> _copyLink() async {
    final String link = entry.url.isNotEmpty ? entry.url : _doc?.sourceUrl ?? '';
    if (link.isEmpty) return;
    if (widget.onCopyLink != null) {
      await widget.onCopyLink!(link);
    } else {
      await Clipboard.setData(ClipboardData(text: link));
    }
    if (!mounted) return;
    _showMessage(toastLinkCopied(entry.title));
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String get _typeLabel {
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

  @override
  Widget build(BuildContext context) {
    final _ReaderColors rc = _ReaderColors.of(context);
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
                                padding: const EdgeInsets.fromLTRB(28, 24, 20, 40),
                                child: Center(
                                  child: ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(maxWidth: 760),
                                    child: _buildReaderSheet(rc),
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 304,
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.fromLTRB(0, 24, 24, 40),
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
    return Scaffold(
      backgroundColor: rc.page,
      appBar: AppBar(
        backgroundColor: rc.page,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: const BackButton(),
        title: Text(
          _appBarTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: AppTextSize.body,
            fontWeight: FontWeight.w600,
            color: rc.text,
          ),
        ),
        actions: <Widget>[
          if (widget.contentSource != null)
            IconButton(
              key: const ValueKey<String>('zhihu-reader-refresh'),
              tooltip: zhihuReaderRefreshTooltip,
              onPressed: _loading || _refreshing ? null : () => _fetch(),
              icon: _refreshing
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: rc.accent,
                      ),
                    )
                  : Icon(Icons.refresh_rounded, color: rc.text),
            ),
        ],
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
          Icon(Icons.menu_book_rounded, size: 18, color: rc.accent),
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
              tooltip: zhihuReaderRefreshTooltip,
              onPressed: _loading || _refreshing ? null : () => _fetch(),
              icon: _refreshing
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: rc.accent,
                      ),
                    )
                  : Icon(Icons.refresh_rounded, size: 20, color: rc.muted),
            ),
          if (widget.onClose != null)
            IconButton(
              key: const ValueKey<String>('reader-close-button'),
              tooltip: zhihuReaderCloseTooltip,
              onPressed: widget.onClose,
              icon: Icon(Icons.close_rounded, size: 20, color: rc.text),
            ),
        ],
      ),
    );
  }

  Widget _buildReaderSheet(_ReaderColors rc) {
    final ContentDocument? doc = _doc;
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
                onAction: widget.contentSource == null ? null : () => _fetch(),
              ),
            ],
            if (doc != null && !doc.metrics.isEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.s5),
              _buildMetrics(rc, doc.metrics),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildReaderHeader(_ReaderColors rc) {
    final ContentDocument? doc = _doc;
    final ContentAuthor? author =
        doc != null && !doc.author.isEmpty ? doc.author : null;
    final String authorName = author?.name ?? entry.authorName;
    final String authorHeadline = author?.headline ?? '';
    final String avatarUrl = author?.avatarUrl ?? '';
    final String date = _shortDate(doc?.publishedAt ?? doc?.updatedAt);
    final Widget badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: rc.zhihuSoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.article_outlined, size: 14, color: rc.zhihuBlue),
          const SizedBox(width: 5),
          Text(
            _typeLabel,
            style: TextStyle(
              fontSize: AppTextSize.xs,
              fontWeight: FontWeight.w600,
              color: rc.zhihuBlue,
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            badge,
            const SizedBox(width: 8),
            if (_fromCache)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: rc.accentSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  zhihuReaderCachedBadge,
                  style: TextStyle(
                    fontSize: AppTextSize.xs,
                    fontWeight: FontWeight.w600,
                    color: rc.accent,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          _displayTitle,
          style: TextStyle(
            fontSize: 30,
            height: 1.3,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.1,
            color: rc.text,
          ),
        ),
        if (authorName.isNotEmpty || authorHeadline.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _buildAvatar(rc, authorName, avatarUrl),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      authorName.isEmpty ? zhihuReaderAuthorUnknown : authorName,
                      style: TextStyle(
                        fontSize: AppTextSize.body,
                        fontWeight: FontWeight.w600,
                        color: rc.text,
                      ),
                    ),
                    if (authorHeadline.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        authorHeadline,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppTextSize.sm,
                          height: 1.45,
                          color: rc.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
        if (date.isNotEmpty || doc != null) ...<Widget>[
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: <Widget>[
              if (date.isNotEmpty)
                Text(
                  zhihuReaderPublishedText(date),
                  style: TextStyle(fontSize: AppTextSize.sm, color: rc.muted),
                ),
              if (doc != null)
                Text(
                  zhihuReaderReadMinutesText(doc.readMinutes),
                  style: TextStyle(fontSize: AppTextSize.sm, color: rc.muted),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildAvatar(_ReaderColors rc, String name, String avatarUrl) {
    final String initial =
        name.trim().isEmpty ? '知' : name.trim().substring(0, 1);
    final Widget fallback = Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: rc.zhihuSoft,
        shape: BoxShape.circle,
      ),
      child: Text(
        initial,
        style: TextStyle(
          fontSize: AppTextSize.body,
          fontWeight: FontWeight.w700,
          color: rc.zhihuBlue,
        ),
      ),
    );
    if (avatarUrl.isEmpty) return fallback;
    return ClipOval(
      child: Image.network(
        avatarUrl,
        width: 40,
        height: 40,
        fit: BoxFit.cover,
        errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
            fallback,
      ),
    );
  }

  Widget _buildStatusBanners(_ReaderColors rc) {
    final ContentDocument? doc = _doc;
    final List<Widget> banners = <Widget>[];
    if (_errorText != null && doc == null) {
      banners.add(_buildInlineBanner(
        rc,
        _errorText!,
        title: zhihuReaderFailedTitle,
        actionLabel: widget.contentSource == null ? null : zhihuReaderRetry,
        onAction: widget.contentSource == null ? null : () => _fetch(),
      ));
    }
    if (_cacheRefreshFailed) {
      banners.add(_buildInlineBanner(
        rc,
        zhihuReaderCacheFailed,
        actionLabel: zhihuReaderRetry,
        onAction: () => _fetch(),
      ));
    }
    if (banners.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < banners.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: 8),
            banners[i],
          ],
        ],
      ),
    );
  }

  Widget _buildInlineBanner(
    _ReaderColors rc,
    String message, {
    String? title,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        color: rc.accentSoft,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: rc.accent.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(Icons.info_outline_rounded, size: 16, color: rc.accent),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (title != null) ...<Widget>[
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: AppTextSize.bodySm,
                      fontWeight: FontWeight.w600,
                      color: rc.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                ],
                Text(
                  message,
                  style: TextStyle(
                    fontSize: AppTextSize.sm,
                    height: 1.5,
                    color: rc.text,
                  ),
                ),
              ],
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(foregroundColor: rc.accent),
              child: Text(actionLabel),
            ),
        ],
      ),
    );
  }

  Widget _buildLoading(_ReaderColors rc) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Column(
          children: <Widget>[
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: rc.zhihuBlue,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              zhihuReaderLoading,
              style: TextStyle(fontSize: AppTextSize.bodySm, color: rc.muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFallback(_ReaderColors rc) {
    final String text = entry.summary.trim();
    if (text.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            zhihuReaderEmpty,
            style: TextStyle(fontSize: AppTextSize.body, color: rc.muted),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          zhihuReaderExcerptTitle,
          style: TextStyle(
            fontSize: AppTextSize.sm,
            fontWeight: FontWeight.w600,
            color: rc.muted,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          text,
          style: TextStyle(
            fontSize: 17,
            height: 1.9,
            color: rc.text,
          ),
        ),
      ],
    );
  }

  List<Widget> _renderBlocks(_ReaderColors rc, List<ContentBlock> blocks) {
    final List<Widget> out = <Widget>[];
    int i = 0;
    while (i < blocks.length) {
      final ContentBlock block = blocks[i];
      out.add(_buildBlock(rc, block));
      if (i < blocks.length - 1) {
        final double gap = block is HeadingBlock ? 10 : 18;
        out.add(SizedBox(height: gap));
      }
      i++;
    }
    return out;
  }

  Widget _buildBlock(_ReaderColors rc, ContentBlock block) {
    if (block is ParagraphBlock) {
      return _richText(rc, block.spans, baseStyle: _bodyStyle(rc));
    }
    if (block is QuoteBlock) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: rc.quoteBg,
          borderRadius: BorderRadius.circular(8),
          border: Border(
            left: BorderSide(color: rc.zhihuBlue, width: 3),
          ),
        ),
        child: _richText(rc, block.spans, baseStyle: _bodyStyle(rc)),
      );
    }
    if (block is HeadingBlock) {
      final double size = block.level <= 2 ? 21 : 18;
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          block.text,
          style: TextStyle(
            fontSize: size,
            height: 1.45,
            fontWeight: FontWeight.w700,
            color: rc.text,
          ),
        ),
      );
    }
    if (block is ImageBlock) {
      return _buildImage(rc, block);
    }
    if (block is CodeBlock) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: rc.codeBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: rc.line),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Text(
            block.text,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 13,
              height: 1.6,
              color: rc.text,
            ),
          ),
        ),
      );
    }
    if (block is ListBlock) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (int i = 0; i < block.items.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(
                    width: 24,
                    child: Text(
                      block.ordered ? '${i + 1}.' : '·',
                      style: _bodyStyle(rc),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      block.items[i],
                      style: _bodyStyle(rc),
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    }
    if (block is DividerBlock) {
      return Divider(color: rc.line, height: 28);
    }
    return const SizedBox.shrink();
  }

  TextStyle _bodyStyle(_ReaderColors rc) => TextStyle(
        fontSize: 17,
        height: 1.9,
        letterSpacing: 0.15,
        color: rc.text,
      );

  Widget _richText(
    _ReaderColors rc,
    List<ContentSpan> spans, {
    required TextStyle baseStyle,
  }) {
    final List<InlineSpan> children = <InlineSpan>[];
    for (final ContentSpan span in spans) {
      TextStyle style = baseStyle;
      if (span.bold) style = style.copyWith(fontWeight: FontWeight.w700);
      if (span.italic) style = style.copyWith(fontStyle: FontStyle.italic);
      if (span.code) {
        style = style.copyWith(
          fontFamily: 'monospace',
          fontSize: 14.5,
          backgroundColor: rc.codeBg,
        );
      }
      if (span.href != null && span.href!.isNotEmpty) {
        style = style.copyWith(
          color: rc.zhihuBlue,
          decoration: TextDecoration.underline,
          decorationColor: rc.zhihuBlue.withValues(alpha: 0.5),
        );
      }
      children.add(TextSpan(text: span.text, style: style));
    }
    return Text.rich(TextSpan(style: baseStyle, children: children));
  }

  Widget _buildImage(_ReaderColors rc, ImageBlock block) {
    final Widget image = Image.network(
      block.url,
      fit: BoxFit.contain,
      errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
          Container(
        width: double.infinity,
        height: 120,
        alignment: Alignment.center,
        color: rc.codeBg,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.broken_image_outlined, color: rc.muted),
            const SizedBox(height: 6),
            Text(
              zhihuReaderImageFailed,
              style: TextStyle(fontSize: AppTextSize.sm, color: rc.muted),
            ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 520),
            child: image,
          ),
        ),
        if (block.caption != null && block.caption!.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            block.caption!,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: AppTextSize.sm, color: rc.muted),
          ),
        ],
      ],
    );
  }

  Widget _buildMetrics(_ReaderColors rc, ContentMetrics metrics) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: rc.zhihuSoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Wrap(
        spacing: 18,
        runSpacing: 8,
        children: <Widget>[
          if (metrics.voteCount != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(Icons.thumb_up_alt_rounded,
                    size: 16, color: rc.zhihuBlue),
                const SizedBox(width: 6),
                Text(
                  zhihuReaderVotesText(metrics.voteCount!),
                  style: TextStyle(
                    fontSize: AppTextSize.bodySm,
                    fontWeight: FontWeight.w600,
                    color: rc.zhihuBlue,
                  ),
                ),
              ],
            ),
          if (metrics.commentCount != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(Icons.chat_bubble_outline_rounded,
                    size: 16, color: rc.zhihuBlue),
                const SizedBox(width: 6),
                Text(
                  zhihuReaderCommentsText(metrics.commentCount!),
                  style: TextStyle(
                    fontSize: AppTextSize.bodySm,
                    fontWeight: FontWeight.w600,
                    color: rc.zhihuBlue,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildLocalPanel(_ReaderColors rc) {
    final bool canRename =
        widget.onRenameTitle != null && entry.rowId.isNotEmpty;
    final String collectedAt = entry.collectedAt == null
        ? timeUnknown
        : _formatTime(entry.collectedAt!);
    return Container(
      decoration: BoxDecoration(
        color: rc.panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: rc.border),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.tune_rounded, size: 18, color: rc.accent),
              const SizedBox(width: 6),
              Text(
                zhihuReaderLocalTitle,
                style: TextStyle(
                  fontSize: AppTextSize.body,
                  fontWeight: FontWeight.w700,
                  color: rc.text,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _panelSectionTitle(rc, zhihuReaderActions),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              if (canRename)
                OutlinedButton.icon(
                  key: const ValueKey<String>('detail-rename-title'),
                  onPressed: _renameTitle,
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text(renameTitleAction),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: rc.accent,
                    side: BorderSide(color: rc.accent.withValues(alpha: 0.4)),
                  ),
                ),
              if (entry.url.isNotEmpty || (_doc?.sourceUrl.isNotEmpty ?? false))
                OutlinedButton.icon(
                  key: const ValueKey<String>('zhihu-reader-copy-link'),
                  onPressed: _copyLink,
                  icon: const Icon(Icons.link_rounded, size: 16),
                  label: const Text(btnCopyLink),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: rc.text,
                    side: BorderSide(color: rc.border),
                  ),
                ),
              if (widget.contentSource != null)
                OutlinedButton.icon(
                  onPressed: _loading || _refreshing ? null : () => _fetch(),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text(zhihuReaderRefreshTooltip),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: rc.text,
                    side: BorderSide(color: rc.border),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          _panelSectionTitle(rc, zhihuReaderSource),
          const SizedBox(height: 8),
          if (entry.authorName.isNotEmpty)
            _panelRow(
              rc,
              Icons.person_outline_rounded,
              detailAuthorValue.replaceAll('{author}', entry.authorName),
            ),
          if (entry.sourceFolderName.isNotEmpty)
            _panelRow(
              rc,
              Icons.folder_outlined,
              detailFolderValue
                  .replaceAll('{sourceFolder}', entry.sourceFolderName),
            ),
          _panelRow(
            rc,
            Icons.public_rounded,
            detailPlatformValue.replaceAll('{platform}', entry.platform),
          ),
          _panelRow(
            rc,
            Icons.schedule_rounded,
            detailCollectedAtValue.replaceAll('{collectedAt}', collectedAt),
          ),
          if (entry.tags.isNotEmpty) ...<Widget>[
            const SizedBox(height: 18),
            _panelSectionTitle(rc, zhihuReaderTagsTitle),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: entry.tags
                  .map((String tag) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: rc.accentSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          tag,
                          style: TextStyle(
                            fontSize: AppTextSize.sm,
                            fontWeight: FontWeight.w600,
                            color: rc.accent,
                          ),
                        ),
                      ))
                  .toList(),
            ),
          ],
          if (entry.note.isNotEmpty) ...<Widget>[
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: rc.sheet,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: rc.line),
              ),
              child: Text(
                detailNoteValue.replaceAll('{note}', entry.note),
                style: TextStyle(
                  fontSize: AppTextSize.bodySm,
                  height: 1.6,
                  color: rc.text,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _panelSectionTitle(_ReaderColors rc, String text) => Text(
        text,
        style: TextStyle(
          fontSize: AppTextSize.xs,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: rc.muted,
        ),
      );

  Widget _panelRow(_ReaderColors rc, IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 15, color: rc.muted),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: AppTextSize.bodySm,
                height: 1.5,
                color: rc.text,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime value) {
    final DateTime local = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)}';
  }

  String _shortDate(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    final DateTime? parsed = DateTime.tryParse(raw);
    if (parsed != null) return _formatTime(parsed);
    return raw.length >= 10 ? raw.substring(0, 10) : raw;
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.initial});

  final String initial;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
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
        onSubmitted: (String value) => Navigator.of(context).pop(value.trim()),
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

