part of 'collect_home_page.dart';

extension _CollectHomeViewParts on _CollectHomePageState {
  Widget _buildPage(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    return V2Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool compact = constraints.maxWidth < 720;
            final bool searchInHeader = constraints.maxWidth >= 1040;
            return Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? AppSpacing.s4 : 28,
                compact ? AppSpacing.s3 : 24,
                compact ? AppSpacing.s4 : 28,
                0,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _buildHeader(context, compact, searchInHeader),
                      if (!searchInHeader) ...<Widget>[
                        const SizedBox(height: AppSpacing.s3),
                        _buildSearchBar(context),
                      ],
                      const SizedBox(height: AppSpacing.s3),
                      _buildPlatformFilter(context),
                      if (_searchNotices.isNotEmpty) ...<Widget>[
                        const SizedBox(height: AppSpacing.s2),
                        _buildSearchNotice(context),
                      ],
                      const SizedBox(height: AppSpacing.s3),
                      Expanded(
                        child: _CollectHomeFeedParts(
                          this,
                        )._buildListArea(context, compact),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, bool compact, bool searchInHeader) {
    final V2Palette p = V2Palette.of(context);
    final Widget titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          navInbox,
          style: TextStyle(
            fontSize: compact ? 24 : 28,
            height: 1.2,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: p.text,
          ),
        ),
        if (_countText != null) ...<Widget>[
          const SizedBox(height: 4),
          Text(_countText!, style: TextStyle(fontSize: 12.5, color: p.muted)),
        ],
      ],
    );

    final Widget actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (searchInHeader) ...<Widget>[
          SizedBox(width: 280, child: _buildSearchBar(context)),
          const SizedBox(width: AppSpacing.s2),
        ],
        if (!_loading && _loadError == null) ...<Widget>[
          Flexible(child: _buildSyncBanner(context)),
          const SizedBox(width: AppSpacing.s2),
        ],
        _buildSortButton(context),
        const SizedBox(width: AppSpacing.s2),
        _buildFilterButton(context),
        if (widget.linkAddRepository != null) ...<Widget>[
          const SizedBox(width: AppSpacing.s2),
          _buildAddButton(context),
        ],
      ],
    );

    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[Expanded(child: titleBlock)],
          ),
          const SizedBox(height: AppSpacing.s3),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: actions,
          ),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(child: titleBlock),
        actions,
      ],
    );
  }

  Widget _buildSearchBar(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    return SizedBox(
      height: 40,
      child: f.TextBox(
        key: const ValueKey<String>('inbox-search-box'),
        controller: _search,
        placeholder: searchPlaceholder,
        placeholderStyle: TextStyle(fontSize: 13.5, color: p.muted),
        style: TextStyle(fontSize: 13.5, color: p.text),
        unfocusedColor: p.surface,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        prefix: Icon(V2Icons.search, size: 15, color: p.muted),
        suffix: _keyword.isEmpty
            ? null
            : MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  key: const ValueKey<String>('inbox-search-clear'),
                  onTap: () {
                    _search.clear();
                    _rebuild(() {
                      _keyword = '';
                      _searchNotices = <String>[];
                    });
                  },
                  child: Icon(V2Icons.cancel, size: 15, color: p.muted),
                ),
              ),
        onChanged: (String value) => _searchBy(value),
      ),
    );
  }

  Widget _buildSearchNotice(BuildContext context) {
    if (_searchNotices.isEmpty) return const SizedBox.shrink();
    final V2Palette p = V2Palette.of(context);
    return Container(
      key: const ValueKey<String>('search-limit-notice'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      decoration: BoxDecoration(
        color: p.warningSoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Icon(V2Icons.info, size: 14, color: p.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final String notice in _searchNotices)
                  Text(
                    notice,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: p.warning,
                    ),
                  ),
              ],
            ),
          ),
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              key: const ValueKey<String>('search-notice-close'),
              onTap: () => _rebuild(() => _searchNotices = <String>[]),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(V2Icons.cancel, size: 12, color: p.warning),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlatformFilter(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    if (_allEntries.isEmpty) {
      return SizedBox(
        height: 34,
        child: Text(
          v2AutoParseHint,
          style: TextStyle(fontSize: 12, color: p.muted),
        ),
      );
    }
    final Map<String, int> counts = <String, int>{};
    for (final FavEntry entry in _allEntries) {
      final String key = platformFilterKey(entry);
      counts[key] = (counts[key] ?? 0) + 1;
    }
    final List<String> keys = counts.keys.toList()
      ..sort((String a, String b) {
        const List<String> order = <String>[
          'xiaoheihe',
          'zhihu',
          'bilibili',
          'xiaohongshu',
          'tieba',
          'browser',
        ];
        final int ai = order.indexOf(a);
        final int bi = order.indexOf(b);
        if (ai >= 0 && bi >= 0) return ai.compareTo(bi);
        if (ai >= 0) return -1;
        if (bi >= 0) return 1;
        return a.compareTo(b);
      });

    return SizedBox(
      height: 34,
      child: Row(
        children: <Widget>[
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  _FilterChip(
                    key: const ValueKey<String>('platform-filter-all'),
                    label: platformFilterAll,
                    count: _allEntries.length,
                    selected: _platformFilter.isEmpty,
                    onTap: () => _selectPlatform(''),
                  ),
                  for (final String key in keys)
                    _FilterChip(
                      key: ValueKey<String>('platform-filter-$key'),
                      label: _platformLabelOf(key),
                      count: counts[key] ?? 0,
                      selected: _platformFilter == key,
                      platformKey: key,
                      platform: _platformLabelOf(key),
                      onTap: () => _selectPlatform(key),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 10),
            child: Text(
              _mediaFilter == 1
                  ? '只看有图'
                  : _mediaFilter == 2
                  ? '只看纯文字'
                  : '自动解析标题与正文',
              style: TextStyle(fontSize: 12, color: p.muted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSortButton(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    const List<String> labels = <String>['最近收藏', '最早收藏', '按标题'];
    return V2MenuButton<int>(
      key: const ValueKey<String>('sort-menu-button'),
      onSelected: (int value) => _rebuild(() => _sortMode = value),
      items: <({int value, Widget child})>[
        for (int i = 0; i < labels.length; i++)
          (
            value: i,
            child: Row(
              children: <Widget>[
                Icon(
                  i == _sortMode ? V2Icons.checkMark : V2Icons.filter,
                  size: 14,
                  color: i == _sortMode ? p.primary : p.muted,
                ),
                const SizedBox(width: 8),
                Text(labels[i], style: TextStyle(fontSize: 13, color: p.text)),
              ],
            ),
          ),
      ],
      child: _OutlinePill(icon: V2Icons.sort, label: labels[_sortMode]),
    );
  }

  Widget _buildFilterButton(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    const List<String> labels = <String>['筛选', '只看有图', '只看纯文字'];
    return V2MenuButton<int>(
      key: const ValueKey<String>('media-filter-button'),
      onSelected: (int value) => _rebuild(() => _mediaFilter = value),
      items: <({int value, Widget child})>[
        for (int i = 0; i < labels.length; i++)
          (
            value: i,
            child: Row(
              children: <Widget>[
                Icon(
                  i == _mediaFilter ? V2Icons.checkMark : V2Icons.filter,
                  size: 14,
                  color: i == _mediaFilter ? p.primary : p.muted,
                ),
                const SizedBox(width: 8),
                Text(labels[i], style: TextStyle(fontSize: 13, color: p.text)),
              ],
            ),
          ),
      ],
      child: _OutlinePill(icon: V2Icons.filter, label: labels[_mediaFilter]),
    );
  }

  Widget _buildAddButton(BuildContext context) {
    return SizedBox(
      height: 36,
      child: f.FilledButton(
        key: const ValueKey<String>('add-link-button'),
        onPressed: _openAddLink,
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(V2Icons.add, size: 14, color: Colors.white),
            SizedBox(width: 6),
            Text(
              linkAddTitle,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 同步状态胶囊：未同步 / 同步中 / 失败 / 上次同步时间，点击触发同步。
  Widget _buildSyncBanner(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    final bool failed = _syncFailed && !_syncing;
    final Color fg = _syncing
        ? p.info
        : failed
        ? p.danger
        : (_lastSyncAt == null ? p.muted : p.success);
    final Color bg = _syncing
        ? p.infoSoft
        : failed
        ? p.dangerSoft
        : (_lastSyncAt == null ? p.surfaceAlt : p.successSoft);
    final String text = _syncing
        ? '正在同步…'
        : failed
        ? '上次同步失败，点击重试'
        : _lastSyncAt == null
        ? '还没有同步过，点击开始同步'
        : emptySyncLast.replaceAll('{lastSyncAt}', _formatTime(_lastSyncAt));
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        key: const ValueKey<String>('sync-banner'),
        onTap: _syncing ? null : _sync,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: fg.withValues(alpha: 0.16)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                _syncing
                    ? V2Icons.sync
                    : failed
                    ? V2Icons.errorBadge
                    : V2Icons.cloud,
                size: 14,
                color: fg,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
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
