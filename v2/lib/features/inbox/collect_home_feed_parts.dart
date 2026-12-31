part of 'collect_home_page.dart';

extension _CollectHomeFeedParts on _CollectHomePageState {
  Widget _buildListArea(BuildContext context, bool compact) {
    final V2Palette p = V2Palette.of(context);
    if (_loading) {
      return Center(
        child: f.ProgressRing(strokeWidth: 3, activeColor: p.primary),
      );
    }
    if (_loadError != null) {
      return V2EmptyState(
        icon: V2Icons.cloud,
        title: failLoadRetry,
        action: f.FilledButton(onPressed: _reload, child: const Text(btnRetry)),
      );
    }
    if (_allEntries.isEmpty) {
      return V2EmptyState(
        icon: V2Icons.inbox,
        title: emptyInboxV2Title,
        description: emptyFoldersDesc,
        action: f.FilledButton(onPressed: _sync, child: const Text(btnSyncNow)),
      );
    }
    final List<FavEntry> entries = _visibleEntries;
    if (entries.isEmpty) {
      return const V2EmptyState(icon: V2Icons.search, title: emptySearchTitle);
    }
    return V2Card(
      child: ListView.separated(
        key: const ValueKey<String>('entry-card-list'),
        controller: _scroll,
        padding: const EdgeInsets.only(bottom: AppSpacing.s4),
        itemCount: entries.length,
        separatorBuilder: (BuildContext context, int index) =>
            V2Divider(height: 1, thickness: 1, color: p.divider),
        itemBuilder: (BuildContext context, int index) =>
            _buildEntryCard(context, entries[index], compact),
      ),
    );
  }

  Widget _buildEntryCard(BuildContext context, FavEntry entry, bool compact) {
    final V2Palette p = V2Palette.of(context);
    final bool hasCover = entry.coverUrl != null && entry.coverUrl!.isNotEmpty;
    final List<String> metaParts = <String>[
      entry.platform,
      if (entry.sourceFolderName.trim().isNotEmpty)
        entry.sourceFolderName.trim(),
      if (entry.authorName.trim().isNotEmpty) entry.authorName.trim(),
      _formatTime(entry.collectedAt),
    ];
    return Opacity(
      opacity: entry.available ? 1 : 0.62,
      child: V2Pressable(
        key: ValueKey<String>('entry-card-${entry.id}'),
        onTap: () => _openEntry(entry),
        hoverColor: p.hover,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            compact ? 16 : 22,
            compact ? 14 : 18,
            compact ? 16 : 18,
            compact ? 14 : 18,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        V2PlatformBadge(
                          platformKey: entry.platformKey,
                          platform: entry.platform,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            metaParts.join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: p.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      entry.title.trim().isEmpty
                          ? itemPlaceholderTitle
                          : entry.title.trim(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 15.5 : 16.5,
                        height: 1.42,
                        fontWeight: FontWeight.w600,
                        color: p.text,
                      ),
                    ),
                    if (entry.summary.trim().isNotEmpty) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        entry.summary.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.58,
                          color: p.textSecondary,
                        ),
                      ),
                    ],
                    if (entry.tags.isNotEmpty || !entry.available) ...<Widget>[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          for (final String tag in entry.tags.take(4))
                            _HashTag(label: tag),
                          if (!entry.available)
                            const _MetaChip(label: v2GoneBadge),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (hasCover) ...<Widget>[
                SizedBox(width: compact ? 12 : 20),
                _CoverThumb(
                  url: entry.coverUrl!,
                  title: entry.title,
                  width: compact ? 96 : 168,
                  height: compact ? 72 : 108,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
