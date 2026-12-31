part of 'zhihu_reader_page.dart';

extension _ZhihuReaderLocalPanel on _ZhihuReaderPageState {
  Widget _buildLocalPanel(_ReaderColors rc) {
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
              Icon(V2Icons.settings, size: 18, color: rc.accent),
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
              if (entry.url.isNotEmpty || (_doc?.sourceUrl.isNotEmpty ?? false))
                OutlinedButton(
                  key: const ValueKey<String>('zhihu-reader-copy-link'),
                  onPressed: _copyLink,
                  style: v2ButtonStyle(foreground: rc.text),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(V2Icons.link, size: 16),
                      SizedBox(width: 6),
                      Text(btnCopyLink),
                    ],
                  ),
                ),
              if (widget.contentSource != null)
                OutlinedButton(
                  onPressed: _loading || _refreshing ? null : () => _fetch(),
                  style: v2ButtonStyle(foreground: rc.text),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(V2Icons.refresh, size: 16),
                      SizedBox(width: 6),
                      Text(zhihuReaderRefreshTooltip),
                    ],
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
              V2Icons.contact,
              detailAuthorValue.replaceAll('{author}', entry.authorName),
            ),
          if (entry.sourceFolderName.isNotEmpty)
            _panelRow(
              rc,
              V2Icons.folder,
              detailFolderValue.replaceAll(
                '{sourceFolder}',
                entry.sourceFolderName,
              ),
            ),
          _panelRow(
            rc,
            V2Icons.globe,
            detailPlatformValue.replaceAll('{platform}', entry.platform),
          ),
          _panelRow(
            rc,
            V2Icons.clock,
            detailCollectedAtValue.replaceAll('{collectedAt}', collectedAt),
          ),
          if (widget.syncUnits.isNotEmpty) ...<Widget>[
            const SizedBox(height: 18),
            for (final DetailSyncUnit unit in widget.syncUnits)
              _panelUnitRow(rc, unit),
          ],
          if (entry.tags.isNotEmpty) ...<Widget>[
            const SizedBox(height: 18),
            _panelSectionTitle(rc, zhihuReaderTagsTitle),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: entry.tags
                  .map(
                    (String tag) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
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
                    ),
                  )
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

  Widget _panelUnitRow(_ReaderColors rc, DetailSyncUnit unit) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(V2Icons.sync, size: 15, color: rc.muted),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  unit.name,
                  style: TextStyle(
                    fontSize: AppTextSize.bodySm,
                    height: 1.5,
                    color: rc.text,
                  ),
                ),
                if (unit.lastSync.isNotEmpty)
                  Text(
                    unit.lastSync,
                    style: TextStyle(
                      fontSize: AppTextSize.xs,
                      height: 1.4,
                      color: rc.muted,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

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
