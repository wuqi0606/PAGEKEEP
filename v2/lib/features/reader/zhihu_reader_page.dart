/// 阅读页：平台内容层 + 本软件外壳层。
///
/// 内容区按统一内容模型呈现标题、作者、正文段落/图片/引用/代码与互动数据，
/// 应用外壳负责顶部栏、本机信息栏（备注、标签、来源、复制链接）与
/// 亮暗主题下的自有「纸页」风格。
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:bookmarkhub_android/domain/content/content_source.dart';
import 'package:bookmarkhub_android/domain/content/content_document.dart';
import 'package:bookmarkhub_android/features/inbox/detail_strings.dart';
import 'package:bookmarkhub_android/features/inbox/entry_detail_models.dart';
import 'package:bookmarkhub_android/features/inbox/link_add_strings.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/features/reader/xiaoheihe_reader_strings.dart';
import 'package:bookmarkhub_android/features/reader/zhihu_reader_strings.dart';

part 'zhihu_reader_content.dart';
part 'zhihu_reader_local_panel.dart';

/// 阅读器平台类型：内容渲染共用一套纸页外壳，仅强调色与少数文案按平台区分。
enum ReaderPlatform { zhihu, xiaoheihe }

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

  static _ReaderColors of(BuildContext context, ReaderPlatform platform) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final bool xhh = platform == ReaderPlatform.xiaoheihe;
    if (dark) {
      return _ReaderColors(
        page: const Color(0xFF0F1115),
        sheet: const Color(0xFF181B22),
        panel: const Color(0xFF14171D),
        border: const Color(0xFF2C313B),
        line: const Color(0xFF2A2F39),
        text: const Color(0xFFECE9E2),
        muted: const Color(0xFF9B978F),
        accent: const Color(0xFF5EEAD4),
        accentSoft: const Color(0xFF12312D),
        platformAccent: xhh ? const Color(0xFFFF9A6B) : const Color(0xFF77B7FF),
        platformSoft: xhh ? const Color(0xFF3A2118) : const Color(0xFF14263D),
        quoteBg: const Color(0xFF1E232C),
        codeBg: const Color(0xFF20252E),
      );
    }
    return _ReaderColors(
      page: AppColors.bg,
      sheet: const Color(0xFFFFFDF8),
      panel: const Color(0xFFF9F6EF),
      border: const Color(0xFFE8E1D4),
      line: const Color(0xFFEDE6DA),
      text: const Color(0xFF1F1D1A),
      muted: const Color(0xFF7B756B),
      accent: const Color(0xFF0F766E),
      accentSoft: const Color(0xFFE4F3F0),
      platformAccent: xhh ? const Color(0xFFD9552F) : const Color(0xFF056DE8),
      platformSoft: xhh ? const Color(0xFFFFEDE6) : const Color(0xFFEAF3FF),
      quoteBg: const Color(0xFFF7F4EE),
      codeBg: const Color(0xFFF2EEE6),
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

  FavEntry get entry => widget.entry;

  bool get _isXiaoheihe => widget.platform == ReaderPlatform.xiaoheihe;

  String _identityOf(FavEntry value) =>
      value.rowId.isNotEmpty ? 'row:${value.rowId}' : '${value.platformKey}:${value.id}';

  String get _itemId => entry.rowId.isNotEmpty
      ? entry.rowId
      : '${_isXiaoheihe ? 'xiaoheihe' : 'zhihu'}:${entry.id}:favorite';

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
            ? (_isXiaoheihe ? 'link' : 'answer')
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
        return _isXiaoheihe
            ? xiaoheiheReaderLoginRequired
            : zhihuReaderLoginRequired;
      case ContentFailureKind.riskControl:
        return _isXiaoheihe
            ? xiaoheiheReaderRiskControl
            : zhihuReaderRiskControl;
      case ContentFailureKind.network:
        return zhihuReaderNetworkError;
      case ContentFailureKind.empty:
        return zhihuReaderEmpty;
      case null:
        return zhihuReaderNetworkError;
    }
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

  String get _loadingText =>
      _isXiaoheihe ? xiaoheiheReaderLoading : zhihuReaderLoading;

  String get _authorUnknownText =>
      _isXiaoheihe ? xiaoheiheReaderAuthorUnknown : zhihuReaderAuthorUnknown;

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

}

