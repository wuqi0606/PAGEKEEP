part of 'zhihu_reader_page.dart';

extension _ZhihuReaderContent on _ZhihuReaderPageState {
  Widget _buildReaderHeader(_ReaderColors rc) {
    final ContentDocument? doc = _doc;
    final ContentAuthor? author = doc != null && !doc.author.isEmpty
        ? doc.author
        : null;
    final String authorName = author?.name ?? entry.authorName;
    final String authorHeadline = author?.headline ?? '';
    final String avatarUrl = author?.avatarUrl ?? '';
    final String date = _shortDate(doc?.publishedAt ?? doc?.updatedAt);
    final Widget badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: rc.platformSoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(V2Icons.document, size: 14, color: rc.platformAccent),
          const SizedBox(width: 5),
          Text(
            _typeLabel,
            style: TextStyle(
              fontSize: AppTextSize.xs,
              fontWeight: FontWeight.w600,
              color: rc.platformAccent,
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
                      authorName.isEmpty ? _authorUnknownText : authorName,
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
    final String initial = name.trim().isEmpty
        ? (_isXiaohongshu ? '红' : (_isXiaoheihe ? '黑' : '知'))
        : name.trim().substring(0, 1);
    final Widget fallback = Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: rc.platformSoft, shape: BoxShape.circle),
      child: Text(
        initial,
        style: TextStyle(
          fontSize: AppTextSize.body,
          fontWeight: FontWeight.w700,
          color: rc.platformAccent,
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
      banners.add(
        _buildInlineBanner(
          rc,
          _errorText!,
          title: zhihuReaderFailedTitle,
          actionLabel: widget.contentSource == null ? null : zhihuReaderRetry,
          onAction: widget.contentSource == null ? null : () => _fetch(),
        ),
      );
    }
    if (_cacheRefreshFailed) {
      banners.add(
        _buildInlineBanner(
          rc,
          zhihuReaderCacheFailed,
          actionLabel: zhihuReaderRetry,
          onAction: () => _fetch(),
        ),
      );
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
            child: Icon(V2Icons.info, size: 16, color: rc.accent),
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
            Button(
              onPressed: onAction,
              style: v2ButtonStyle(foreground: rc.accent),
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
              child: ProgressRing(
                strokeWidth: 2.2,
                activeColor: rc.platformAccent,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _loadingText,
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
        Text(text, style: TextStyle(fontSize: 17, height: 1.9, color: rc.text)),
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
    switch (block) {
      case ParagraphBlock(spans: final List<ContentSpan> spans):
        return _richText(rc, spans, baseStyle: _bodyStyle(rc));
      case QuoteBlock(spans: final List<ContentSpan> spans):
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: rc.quoteBg,
            borderRadius: BorderRadius.circular(8),
            border: Border(
              left: BorderSide(color: rc.platformAccent, width: 3),
            ),
          ),
          child: _richText(rc, spans, baseStyle: _bodyStyle(rc)),
        );
      case HeadingBlock(text: final String text, level: final int level):
        final double size = level <= 2 ? 21 : 18;
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            text,
            style: TextStyle(
              fontSize: size,
              height: 1.45,
              fontWeight: FontWeight.w700,
              color: rc.text,
            ),
          ),
        );
      case ImageBlock():
        return _buildImage(rc, block);
      case CodeBlock(text: final String text):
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
              text,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 13,
                height: 1.6,
                color: rc.text,
              ),
            ),
          ),
        );
      case ListBlock(
        items: final List<String> items,
        ordered: final bool ordered,
      ):
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (int i = 0; i < items.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(
                      width: 24,
                      child: Text(
                        ordered ? '${i + 1}.' : '·',
                        style: _bodyStyle(rc),
                      ),
                    ),
                    Expanded(child: Text(items[i], style: _bodyStyle(rc))),
                  ],
                ),
              ),
          ],
        );
      case DividerBlock():
        return V2Divider(color: rc.line, height: 28);
    }
  }

  TextStyle _bodyStyle(_ReaderColors rc) =>
      TextStyle(fontSize: 17, height: 1.9, letterSpacing: 0.15, color: rc.text);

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
          color: rc.platformAccent,
          decoration: TextDecoration.underline,
          decorationColor: rc.platformAccent.withValues(alpha: 0.5),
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
                Icon(V2Icons.photoError, color: rc.muted),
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
        GestureDetector(
          key: ValueKey<String>('reader-image-${block.url}'),
          behavior: HitTestBehavior.opaque,
          onSecondaryTapDown: (TapDownDetails details) =>
              _showImageMenu(context, details.globalPosition, block),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 520),
              child: image,
            ),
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
        color: rc.platformSoft,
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
                Icon(V2Icons.like, size: 16, color: rc.platformAccent),
                const SizedBox(width: 6),
                Text(
                  zhihuReaderVotesText(metrics.voteCount!),
                  style: TextStyle(
                    fontSize: AppTextSize.bodySm,
                    fontWeight: FontWeight.w600,
                    color: rc.platformAccent,
                  ),
                ),
              ],
            ),
          if (metrics.commentCount != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(V2Icons.comment, size: 16, color: rc.platformAccent),
                const SizedBox(width: 6),
                Text(
                  zhihuReaderCommentsText(metrics.commentCount!),
                  style: TextStyle(
                    fontSize: AppTextSize.bodySm,
                    fontWeight: FontWeight.w600,
                    color: rc.platformAccent,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _ReaderMenuItem {
  const _ReaderMenuItem({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
}

/// 阅读页选区右键菜单：按锚点定位，外观与设置页浮层一致。
class _ReaderContextMenu extends StatelessWidget {
  const _ReaderContextMenu({required this.anchor, required this.items});

  final Offset anchor;
  final List<_ReaderMenuItem> items;

  @override
  Widget build(BuildContext context) {
    const double screenPadding = 10;
    final double paddingAbove =
        MediaQuery.paddingOf(context).top + screenPadding;
    final Offset localAdjustment = Offset(screenPadding, paddingAbove);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        screenPadding,
        paddingAbove,
        screenPadding,
        screenPadding,
      ),
      child: CustomSingleChildLayout(
        delegate: DesktopTextSelectionToolbarLayoutDelegate(
          anchor: anchor - localAdjustment,
        ),
        child: _ReaderMenuSurface(items: items),
      ),
    );
  }
}

/// 阅读页浮层菜单面板：图片右键与文字右键共用。
class _ReaderMenuSurface extends StatelessWidget {
  const _ReaderMenuSurface({
    required this.items,
    this.width = 176,
    this.onDismiss,
  });

  final List<_ReaderMenuItem> items;
  final double width;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    final Widget panel = Container(
      width: width,
      padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.border),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final _ReaderMenuItem item in items)
            _ReaderMenuTile(item: item),
        ],
      ),
    );
    if (onDismiss == null) return panel;
    return Focus(
      autofocus: true,
      onKeyEvent: (FocusNode node, KeyEvent event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          onDismiss!();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: panel,
    );
  }
}

class _ReaderMenuTile extends StatefulWidget {
  const _ReaderMenuTile({required this.item});

  final _ReaderMenuItem item;

  @override
  State<_ReaderMenuTile> createState() => _ReaderMenuTileState();
}

class _ReaderMenuTileState extends State<_ReaderMenuTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.item.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: _hover ? p.hover : p.hover.withValues(alpha: 0),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            children: <Widget>[
              Icon(widget.item.icon, size: 15, color: p.textSecondary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.item.label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: p.text,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
