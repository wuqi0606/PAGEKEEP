part of 'collect_home_page.dart';

extension _CollectHomeViewParts on _CollectHomePageState {
  Widget _buildWideWorkspace(
    BuildContext context,
    BoxConstraints constraints,
    FavEntry? selected,
  ) {
    final CmpPalette p = cmpPaletteOf(context);
    final double listWidth =
        (constraints.maxWidth * 0.32).clamp(320.0, 400.0).toDouble();
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.s5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: listWidth,
            child: Container(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(AppRadius.xxl),
                border: Border.all(color: p.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                navInbox,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 20,
                                  height: 1.25,
                                  fontWeight: FontWeight.w700,
                                  color: p.text,
                                ),
                              ),
                              if (_countText != null) ...<Widget>[
                                const SizedBox(height: 2),
                                Text(
                                  _countText!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: AppTextSize.sm,
                                    color: p.muted,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (!_loading && _loadError == null) ...<Widget>[
                          const SizedBox(width: AppSpacing.s2),
                          Flexible(child: _buildSyncBanner(context)),
                        ],
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: _buildSearchBar(context),
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: _buildPlatformFilter(context),
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: Row(
                      children: <Widget>[
                        _buildViewToggle(context),
                        const Spacer(),
                        if (widget.linkAddRepository != null)
                          _buildAddButton(context, compact: true),
                      ],
                    ),
                  ),
                  if (_searchNotices.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                      child: _buildSearchNotice(context),
                    ),
                  Divider(height: 1, color: p.line),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                      child: _buildListArea(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.s4),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(AppRadius.xxl),
                border: Border.all(color: p.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: selected == null
                  ? const CmpEmptyState(
                      icon: Icons.menu_book_rounded,
                      title: inboxSelectTitle,
                      description: inboxSelectDesc,
                    )
                  : _detailPage(
                      selected,
                      embedded: true,
                      onClose: _clearSelection,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  FavEntry? get _selectedEntry {
    final String? key = _selectedKey;
    if (key == null) return null;
    for (final FavEntry entry in _entries) {
      if (_entryKey(entry) == key) return entry;
    }
    return null;
  }

  /// 「添加链接」入口（#199）：小红书/小黑盒/贴吧本轮没有自动同步，这是它们唯一的进库路径。
  Widget _buildAddButton(BuildContext context, {required bool compact}) {
    if (compact) {
      return IconButton.filledTonal(
        key: const ValueKey<String>('add-link-button'),
        tooltip: linkAddTitle,
        onPressed: _openAddLink,
        icon: const Icon(Icons.add_link, size: 20),
      );
    }
    return FilledButton.icon(
      key: const ValueKey<String>('add-link-button'),
      onPressed: _openAddLink,
      icon: const Icon(Icons.add_link, size: 18),
      label: const Text(linkAddTitle),
    );
  }

  Widget _buildSearchBar(BuildContext context) {
    return TextField(
      controller: _search,
      decoration: InputDecoration(
        hintText: searchPlaceholder,
        prefixIcon: const Icon(Icons.search, size: 20),
        suffixIcon: _keyword.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close, size: 18),
                tooltip: btnClearInput,
                onPressed: () {
                  _search.clear();
                  // 「清除」要连提示一起清掉：#221 墨渊 seq 3 要求提示
                  // 「能关或自动消失」。只清关键词不清提示时，提示会一直挂着。
                  _rebuild(() {
                    _keyword = '';
                    _searchNotices = <String>[];
                  });
                },
              ),
      ),
      onChanged: (String value) => _searchBy(value),
    );
  }

  /// 检索提示条（#221）：**只在真被截断时出现**，未截断时界面上没有这一行。
  ///
  /// 按墨渊 seq 3 的口径，提示**「能关或自动消失」，不许一直挂着**：
  /// 右侧有一个关闭按钮，点掉后本条搜索不再显示提示；点搜索框的「清除」
  /// 也会一并清掉（见 [_buildSearchBar] 的 onPressed）。
  Widget _buildSearchNotice(BuildContext context) {
    if (_searchNotices.isEmpty) return const SizedBox.shrink();
    final CmpPalette p = cmpPaletteOf(context);
    return Container(
      key: const ValueKey<String>('search-limit-notice'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.s3, AppSpacing.s2, 4, AppSpacing.s2),
      decoration: BoxDecoration(
        color: p.warnSoft,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: p.warn.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Icon(Icons.info_outline, size: 16, color: p.warn),
          const SizedBox(width: AppSpacing.s2),
          // 两个截断事实可能同时成立，**两条都给**。
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final String notice in _searchNotices)
                  Text(
                    notice,
                    style: TextStyle(
                        fontSize: AppTextSize.sm,
                        height: 1.5,
                        color: p.warn),
                  ),
              ],
            ),
          ),
          IconButton(
            key: const ValueKey<String>('search-notice-close'),
            iconSize: 16,
            visualDensity: VisualDensity.compact,
            tooltip: btnDismissHint,
            icon: const Icon(Icons.close),
            color: p.warn,
            onPressed: () => _rebuild(() => _searchNotices = <String>[]),
          ),
        ],
      ),
    );
  }

  Widget _buildViewToggle(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    return SegmentedButton<bool>(
      showSelectedIcon: false,
      style: ButtonStyle(
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        side: WidgetStatePropertyAll<BorderSide>(BorderSide(color: p.line)),
        backgroundColor: WidgetStateProperty.resolveWith(
            (Set<WidgetState> states) =>
                states.contains(WidgetState.selected) ? p.primarySoft : p.surface),
        foregroundColor: WidgetStateProperty.resolveWith(
            (Set<WidgetState> states) =>
                states.contains(WidgetState.selected) ? p.primary : p.muted),
        textStyle: const WidgetStatePropertyAll<TextStyle>(
            TextStyle(fontSize: AppTextSize.sm, fontWeight: FontWeight.w600)),
      ),
      segments: const <ButtonSegment<bool>>[
        ButtonSegment<bool>(
          value: true,
          label: Text(btnViewCard),
          icon: Icon(Icons.grid_view_rounded, size: 16),
        ),
        ButtonSegment<bool>(
          value: false,
          label: Text(btnViewTable),
          icon: Icon(Icons.view_list_rounded, size: 16),
        ),
      ],
      selected: <bool>{_cardView},
      onSelectionChanged: (Set<bool> selection) => _switchView(selection.first),
    );
  }

  /// 同步状态胶囊：未同步 / 同步中 / 失败 / 上次同步时间，点击触发同步（key 保持 `sync-banner`）。
  Widget _buildSyncBanner(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    final bool failed = _syncFailed && !_syncing;
    final CmpTone tone = _syncing
        ? CmpTone.info
        : failed
            ? CmpTone.danger
            : (_lastSyncAt == null ? CmpTone.neutral : CmpTone.success);
    final ({Color fg, Color bg}) c = cmpToneColors(p, tone);
    final String text = _syncing
        ? '正在同步…'
        : failed
            ? '上次同步失败，点击重试'
            : _lastSyncAt == null
                ? '还没有同步过，点击开始同步'
                : emptySyncLast.replaceAll(
                    '{lastSyncAt}', _formatTime(_lastSyncAt));
    return Material(
      key: const ValueKey<String>('sync-banner'),
      color: c.bg,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        onTap: _syncing ? null : _sync,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: c.fg.withValues(alpha: 0.16)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                _syncing
                    ? Icons.sync
                    : failed
                        ? Icons.error_outline
                        : _lastSyncAt == null
                            ? Icons.cloud_outlined
                            : Icons.cloud_done_outlined,
                size: 15,
                color: c.fg,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: c.fg,
                    fontSize: AppTextSize.xs,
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

  Widget _buildListArea(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadError != null) {
      return CmpEmptyState(
        icon: Icons.cloud_off_rounded,
        title: failLoadRetry,
        primary: FilledButton(onPressed: _reload, child: const Text(btnRetry)),
      );
    }
    if (_entries.isEmpty) {
      return CmpEmptyState(
        icon: Icons.inbox_rounded,
        title: emptyInboxV2Title,
        description: emptyFoldersDesc,
        primary: FilledButton(onPressed: _sync, child: const Text(btnSyncNow)),
      );
    }
    final List<FavEntry> entries = _visibleEntries;
    if (entries.isEmpty) {
      return const CmpEmptyState(
        icon: Icons.search_off_rounded,
        title: emptySearchTitle,
      );
    }
    return _cardView ? _buildCardList(entries) : _buildTableList(entries);
  }

  Widget _buildCardList(List<FavEntry> entries) {
    return ListView.builder(
      key: const ValueKey<String>('entry-card-list'),
      controller: _cardScroll,
      padding: const EdgeInsets.only(bottom: AppSpacing.s6),
      itemCount: entries.length,
      itemBuilder: (BuildContext context, int index) =>
          _buildEntryCard(context, entries[index]),
    );
  }

  Widget _buildEntryCard(BuildContext context, FavEntry entry) {
    final CmpPalette p = cmpPaletteOf(context);
    final bool selected = _entryKey(entry) == _selectedKey;
    final BorderRadius radius = BorderRadius.circular(AppRadius.xxl);
    return Opacity(
      opacity: entry.available ? 1 : 0.72,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.s2),
        child: Material(
          key: ValueKey<String>('entry-card-${entry.id}'),
          color: selected
              ? Color.alphaBlend(p.primarySoft.withValues(alpha: 0.65), p.surface)
              : p.surface,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            borderRadius: radius,
            onTap: () => _openEntry(entry),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(
                  color: selected ? p.primary : p.line,
                  width: selected ? 1.5 : 1,
                ),
              ),
              padding: const EdgeInsets.all(10),
              child: Row(
                children: <Widget>[
                  _buildThumbnail(context, entry.coverUrl),
                  const SizedBox(width: AppSpacing.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                entry.title.isEmpty
                                    ? itemPlaceholderTitle
                                    : entry.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: AppTextSize.body,
                                  height: 1.4,
                                  fontWeight: FontWeight.w600,
                                  color: p.text,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${entry.platform} · '
                          '${itemRowFolder.replaceAll('{sourceFolderName}', entry.sourceFolderName.isEmpty ? '未分类' : entry.sourceFolderName)}'
                          '${_formatTime(entry.collectedAt)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: AppTextSize.sm,
                            color: p.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (selected)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Icon(Icons.check_circle,
                          size: 18, color: p.primary),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildThumbnail(BuildContext context, String? coverUrl) {
    final CmpPalette p = cmpPaletteOf(context);
    final Widget placeholder = Container(
      width: 96,
      height: 64,
      decoration: BoxDecoration(
        color: p.surface2,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Icon(Icons.image, size: 22, color: p.muted),
    );
    if (coverUrl == null || coverUrl.isEmpty) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.xl),
      child: Image.network(
        coverUrl,
        width: 96,
        height: 64,
        fit: BoxFit.cover,
        errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
            placeholder,
      ),
    );
  }

  Widget _buildTableList(List<FavEntry> entries) {
    final CmpPalette p = cmpPaletteOf(context);
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppRadius.xxl),
        border: Border.all(color: p.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListView.builder(
        key: const ValueKey<String>('entry-table-list'),
        controller: _tableScroll,
        itemCount: entries.length + 1,
        itemBuilder: (BuildContext context, int index) {
          if (index == 0) {
            return Container(
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),
              decoration: BoxDecoration(
                color: p.surface2,
                border: Border(bottom: BorderSide(color: p.line)),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                      flex: 4,
                      child: Text(guideColumnTitle,
                          style: TextStyle(
                              fontSize: AppTextSize.sm,
                              fontWeight: FontWeight.w600,
                              color: p.muted))),
                  Expanded(
                      flex: 1,
                      child: Text(guideFieldPlatform,
                          style: TextStyle(
                              fontSize: AppTextSize.sm,
                              fontWeight: FontWeight.w600,
                              color: p.muted))),
                  Expanded(
                      flex: 2,
                      child: Text(detailFieldFolder,
                          style: TextStyle(
                              fontSize: AppTextSize.sm,
                              fontWeight: FontWeight.w600,
                              color: p.muted))),
                  Expanded(
                      flex: 2,
                      child: Text(guideFieldTime,
                          style: TextStyle(
                              fontSize: AppTextSize.sm,
                              fontWeight: FontWeight.w600,
                              color: p.muted))),
                ],
              ),
            );
          }
          final FavEntry entry = entries[index - 1];
          final bool selected = _entryKey(entry) == _selectedKey;
          return Material(
            key: ValueKey<String>('entry-row-${entry.id}'),
            color: selected ? p.primarySoft.withValues(alpha: 0.65) : p.surface,
            child: InkWell(
              onTap: () => _openEntry(entry),
              child: Container(
                height: 64,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),
                decoration: BoxDecoration(
                  border: Border(
                    left: selected
                        ? BorderSide(color: p.primary, width: 3)
                        : BorderSide.none,
                    bottom: index == entries.length
                        ? BorderSide.none
                        : BorderSide(color: p.line),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      flex: 4,
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              entry.title.isEmpty
                                  ? itemPlaceholderTitle
                                  : entry.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: AppTextSize.body,
                                fontWeight: FontWeight.w500,
                                color: p.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 1,
                      child: Text(
                        entry.platform,
                        style: TextStyle(
                            fontSize: AppTextSize.bodySm, color: p.muted),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        entry.sourceFolderName.isEmpty
                            ? '未分类'
                            : entry.sourceFolderName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: AppTextSize.bodySm, color: p.muted),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        _formatTime(entry.collectedAt),
                        style: TextStyle(
                            fontSize: AppTextSize.bodySm, color: p.muted),
                      ),
                    ),
                    if (selected)
                      Icon(Icons.check_circle, size: 16, color: p.primary),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
