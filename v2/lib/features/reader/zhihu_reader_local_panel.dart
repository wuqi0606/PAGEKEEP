part of 'zhihu_reader_page.dart';

extension _ZhihuReaderLocalPanel on _ZhihuReaderPageState {
  Widget _buildLocalPanel(_ReaderColors rc) {
    final String collectedAt = entry.collectedAt == null
        ? timeUnknown
        : _formatTime(entry.collectedAt!);
    final bool hasLink =
        entry.url.isNotEmpty || (_doc?.sourceUrl.isNotEmpty ?? false);
    final bool canRefresh = widget.contentSource != null;
    final bool busy = _loading || _refreshing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Row(
            children: <Widget>[
              Icon(V2Icons.bookmarks, size: 14, color: rc.muted),
              const SizedBox(width: 6),
              Text(
                zhihuReaderLocalTitle,
                style: TextStyle(
                  fontSize: AppTextSize.sm,
                  fontWeight: FontWeight.w700,
                  color: rc.muted,
                ),
              ),
            ],
          ),
        ),
        Container(
          key: const ValueKey<String>('reader-info-panel'),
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
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // 身份栏：官方平台图标 + 平台名，右侧只放这一栏用得到的动作。
              Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: <Color>[rc.platformSoft, rc.sheet],
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: rc.sheet,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: rc.border),
                      ),
                      alignment: Alignment.center,
                      child: V2PlatformBadge(
                        platformKey: entry.platformKey,
                        platform: entry.platform,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        entry.platform,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppTextSize.body,
                          fontWeight: FontWeight.w700,
                          color: rc.text,
                        ),
                      ),
                    ),
                    if (_hasBodyText)
                      _panelAction(
                        rc,
                        key: const ValueKey<String>('zhihu-reader-copy-text'),
                        tooltip: zhihuReaderCopyTextTooltip,
                        icon: V2Icons.copy,
                        onTap: _copyBody,
                      ),
                    if (hasLink)
                      _panelAction(
                        rc,
                        key: const ValueKey<String>('zhihu-reader-copy-link'),
                        tooltip: btnCopyLink,
                        icon: V2Icons.link,
                        onTap: _copyLink,
                      ),
                    if (canRefresh)
                      _panelAction(
                        rc,
                        key: const ValueKey<String>(
                          'zhihu-reader-panel-refresh',
                        ),
                        tooltip: zhihuReaderRefreshTooltip,
                        icon: V2Icons.refresh,
                        busy: busy,
                        onTap: busy ? null : () => _fetch(),
                      ),
                  ],
                ),
              ),
              Container(height: 1, color: rc.line),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (entry.sourceFolderName.isNotEmpty)
                      _panelMetaRow(
                        rc,
                        zhihuReaderInfoFolder,
                        entry.sourceFolderName,
                      ),
                    if (entry.authorName.isNotEmpty)
                      _panelMetaRow(
                        rc,
                        zhihuReaderInfoAuthor,
                        entry.authorName,
                      ),
                    _panelMetaRow(rc, zhihuReaderInfoSavedAt, collectedAt),
                    if (widget.syncUnits.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 12),
                      _panelDivider(rc),
                      const SizedBox(height: 12),
                      _panelSectionTitle(rc, zhihuReaderInfoSyncUnits),
                      const SizedBox(height: 8),
                      for (
                        int i = 0;
                        i < widget.syncUnits.length;
                        i++
                      ) ...<Widget>[
                        if (i > 0) const SizedBox(height: 8),
                        _panelUnitCard(rc, widget.syncUnits[i]),
                      ],
                    ],
                    if (entry.tags.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 14),
                      _panelSectionTitle(rc, zhihuReaderTagsTitle),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: entry.tags
                            .map((String tag) => _panelTag(rc, tag))
                            .toList(),
                      ),
                    ],
                    if (entry.note.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 14),
                      _panelSectionTitle(rc, zhihuReaderInfoNote),
                      const SizedBox(height: 8),
                      _panelNote(rc, entry.note),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _panelAction(
    _ReaderColors rc, {
    required Key key,
    required String tooltip,
    required IconData icon,
    required VoidCallback? onTap,
    bool busy = false,
  }) {
    final bool enabled = onTap != null && !busy;
    return Padding(
      padding: const EdgeInsets.only(left: 2),
      child: Tooltip(
        message: tooltip,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: V2Pressable(
            key: key,
            onTap: enabled ? onTap : null,
            hoverColor: rc.accentSoft.withValues(alpha: 0.75),
            child: SizedBox(
              width: 30,
              height: 30,
              child: Center(
                child: busy
                    ? SizedBox(
                        width: 15,
                        height: 15,
                        child: ProgressRing(
                          strokeWidth: 2,
                          activeColor: rc.accent,
                        ),
                      )
                    : Icon(
                        icon,
                        size: 16,
                        color: enabled
                            ? rc.text
                            : rc.muted.withValues(alpha: 0.45),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _panelMetaRow(_ReaderColors rc, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 46,
            child: Text(
              label,
              style: TextStyle(
                fontSize: AppTextSize.sm,
                height: 1.5,
                fontWeight: FontWeight.w500,
                color: rc.muted,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: AppTextSize.bodySm,
                height: 1.5,
                fontWeight: FontWeight.w500,
                color: rc.text,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _panelDivider(_ReaderColors rc) =>
      Container(height: 1, color: rc.line);

  Widget _panelSectionTitle(_ReaderColors rc, String text) => Text(
    text,
    style: TextStyle(
      fontSize: AppTextSize.sm,
      fontWeight: FontWeight.w700,
      color: rc.muted,
    ),
  );

  Widget _panelUnitCard(_ReaderColors rc, DetailSyncUnit unit) {
    const Color danger = Color(0xFFD92D20);
    const Color dangerSoft = Color(0xFFFDECEB);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: rc.panel,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: rc.line),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: unit.failed ? dangerSoft : rc.accentSoft,
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            child: Icon(
              V2Icons.sync,
              size: 15,
              color: unit.failed ? danger : rc.accent,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              unit.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppTextSize.bodySm,
                fontWeight: FontWeight.w600,
                color: rc.text,
              ),
            ),
          ),
          if (unit.failed) ...<Widget>[
            const SizedBox(width: 6),
            _panelUnitBadge(
              text: zhihuReaderInfoSyncFailed,
              foreground: danger,
              background: dangerSoft,
            ),
          ] else if (unit.itemCount > 0) ...<Widget>[
            const SizedBox(width: 6),
            _panelUnitBadge(
              text: zhihuReaderInfoUnitCount(unit.itemCount),
              foreground: rc.muted,
              background: rc.sheet,
              border: rc.line,
            ),
          ],
        ],
      ),
    );
  }

  Widget _panelUnitBadge({
    required String text,
    required Color foreground,
    required Color background,
    Color? border,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: border == null ? null : Border.all(color: border),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          height: 1.4,
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
      ),
    );
  }

  Widget _panelTag(_ReaderColors rc, String tag) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: rc.accentSoft,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        tag,
        style: TextStyle(
          fontSize: AppTextSize.sm,
          fontWeight: FontWeight.w600,
          color: rc.accent,
        ),
      ),
    );
  }

  Widget _panelNote(_ReaderColors rc, String note) {
    return Container(
      decoration: BoxDecoration(
        color: rc.quoteBg,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: rc.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(width: 3, color: rc.accent),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
                child: Text(
                  note,
                  style: TextStyle(
                    fontSize: AppTextSize.bodySm,
                    height: 1.6,
                    color: rc.text,
                  ),
                ),
              ),
            ),
          ],
        ),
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
