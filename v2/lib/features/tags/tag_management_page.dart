import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_common.dart';
import 'package:bookmarkhub_android/features/tags/tag_strings.dart';
import 'package:bookmarkhub_android/features/tags/tag_models.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_icons.dart';

// ── 标签管理页 ─────────────────────────────────────────────────────

class TagManagementPage extends StatefulWidget {
  const TagManagementPage({
    super.key,
    required this.repository,
    this.offline = false,
    this.onGoInbox,
  });

  final TagRepository repository;
  final bool offline;
  final VoidCallback? onGoInbox;

  @override
  State<TagManagementPage> createState() => _TagManagementPageState();
}

class _TagManagementPageState extends State<TagManagementPage> {
  final TextEditingController _search = TextEditingController();
  final ScrollController _scroll = ScrollController();

  List<Tag> _tags = <Tag>[];
  bool _loading = true;
  bool _failure = false;
  String _query = '';
  int _visibleCount = 100;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = false;
    });
    try {
      final List<Tag> tags = await widget.repository.loadTags();
      if (!mounted) return;
      setState(() {
        _tags = tags;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failure = true; // 失败保留已加载内容
      });
    }
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 80) {
      final int total = _filteredTags.length;
      if (_visibleCount < total) {
        setState(() => _visibleCount += 100);
      }
    }
  }

  List<Tag> get _filteredTags {
    final String query = _query.trim().toLowerCase();
    if (query.isEmpty) return _tags;
    return _tags
        .where((Tag tag) => tag.name.toLowerCase().contains(query))
        .toList();
  }

  void _toast(String message) {
    if (!mounted) return;
    showV2Toast(context, message);
  }

  Future<void> _openNewDialog() async {
    final TextEditingController name = TextEditingController();
    Color selected = v2TagPresetColors[_tags.length % v2TagPresetColors.length];
    String? error;
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setDialogState) {
          final bool valid = validateTagName(name.text) == null;
          return ContentDialog(
            constraints: const BoxConstraints(maxWidth: 460),
            style: v2DialogStyle(V2Palette.of(context)),
            title: const Text(btnNewTag),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                TextBox(
                  controller: name,
                  autofocus: true,
                  placeholder: '标签名',
                  onChanged: (String value) =>
                      setDialogState(() => error = null),
                ),
                const SizedBox(height: AppSpacing.s3),
                Wrap(
                  spacing: 8,
                  children: v2TagPresetColors
                      .map(
                        (Color color) => GestureDetector(
                          onTap: () => setDialogState(() => selected = color),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: selected == color
                                    ? const Color(0x8A000000)
                                    : const Color(0x00000000),
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.s2),
                    child: Text(
                      error!,
                      style: TextStyle(color: V2Palette.of(context).danger),
                    ),
                  ),
                const SizedBox(height: AppSpacing.s1),
                Text(
                  tagNamingRule,
                  style: TextStyle(
                    fontSize: AppTextSize.xs,
                    color: V2Palette.of(context).muted,
                  ),
                ),
              ],
            ),
            actions: <Widget>[
              Button(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text(btnCancel),
              ),
              FilledButton(
                onPressed: valid
                    ? () async {
                        final String? validation = validateTagName(name.text);
                        if (validation != null) {
                          setDialogState(() => error = validation);
                          return;
                        }
                        try {
                          final Tag tag = await widget.repository.createTag(
                            name.text,
                            selected.toARGB32(),
                          );
                          if (!context.mounted) return;
                          Navigator.of(context).pop();
                          _toast(toastTagCreated(tag.name));
                          await _load();
                        } on TagDuplicateException catch (e) {
                          setDialogState(() => error = failTagDup(e.name));
                        }
                      }
                    : null,
                child: const Text(btnCreate),
              ),
            ],
          );
        },
      ),
    );
    // 控制器的生命周期交给弹窗动画结束后再回收；测试里不引入定时器。
  }

  Future<void> _openRenameDialog(Tag tag) async {
    final TextEditingController name = TextEditingController(text: tag.name);
    String? error;
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setDialogState) =>
            ContentDialog(
              constraints: const BoxConstraints(maxWidth: 460),
              style: v2DialogStyle(V2Palette.of(context)),
              title: const Text(dialogTagRenameTitle),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  TextBox(
                    controller: name,
                    autofocus: true,
                    placeholder: '标签名',
                    onChanged: (String value) =>
                        setDialogState(() => error = null),
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  const Text(dialogTagRenameBody),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.s2),
                      child: Text(
                        error!,
                        style: TextStyle(color: V2Palette.of(context).danger),
                      ),
                    ),
                ],
              ),
              actions: <Widget>[
                Button(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(btnCancel),
                ),
                FilledButton(
                  onPressed: () async {
                    final String? validation = validateTagName(name.text);
                    if (validation != null) {
                      setDialogState(() => error = validation);
                      return;
                    }
                    try {
                      await widget.repository.renameTag(tag.id, name.text);
                      if (!context.mounted) return;
                      Navigator.of(context).pop();
                      _toast(toastTagRenamed);
                      await _load();
                    } on TagDuplicateException catch (e) {
                      setDialogState(() => error = failTagDup(e.name));
                    }
                  },
                  child: const Text(btnSaveTagRename),
                ),
              ],
            ),
      ),
    );
    // 控制器的生命周期交给弹窗动画结束后再回收；测试里不引入定时器。
  }

  Future<void> _openMergeDialog(Tag from) async {
    final List<Tag> others = _tags
        .where((Tag tag) => tag.id != from.id)
        .toList();
    if (others.isEmpty) return;
    Tag target = others.first;
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setDialogState) =>
            ContentDialog(
              constraints: const BoxConstraints(maxWidth: 460),
              style: v2DialogStyle(V2Palette.of(context)),
              title: const Text(dialogTagMergeTitle),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  ComboBox<Tag>(
                    value: target,
                    isExpanded: true,
                    items: others
                        .map(
                          (Tag tag) => ComboBoxItem<Tag>(
                            value: tag,
                            child: Text(
                              tagRowWithCount
                                  .replaceAll('{name}', tag.name)
                                  .replaceAll(
                                    '{itemCount}',
                                    '${tag.itemCount}',
                                  ),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (Tag? value) {
                      if (value != null) setDialogState(() => target = value);
                    },
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  Text(dialogTagMergeBody(from.name, target.name)),
                  const SizedBox(height: AppSpacing.s2),
                  const Text(tagIrreversible),
                ],
              ),
              actions: <Widget>[
                Button(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(btnCancel),
                ),
                FilledButton(
                  onPressed: () async {
                    final TagMergeResult result = await widget.repository
                        .mergeTag(from.id, target.id);
                    if (!context.mounted) return;
                    Navigator.of(context).pop();
                    _toast(
                      toastTagMerged(
                        from.name,
                        result.target.name,
                        result.target.itemCount,
                      ),
                    );
                    await _load();
                  },
                  child: const Text(btnMergeConfirm),
                ),
              ],
            ),
      ),
    );
  }

  Future<void> _openDeleteDialog(Tag tag) async {
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => ContentDialog(
        constraints: const BoxConstraints(maxWidth: 460),
        style: v2DialogStyle(V2Palette.of(context)),
        title: const Text(dialogTagDeleteTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(dialogTagDeleteBody(tag.name, tag.itemCount)),
            const SizedBox(height: AppSpacing.s2),
            const Text(tagIrreversible),
          ],
        ),
        actions: <Widget>[
          Button(
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(btnCancel),
          ),
          FilledButton(
            onPressed: () async {
              await widget.repository.deleteTag(tag.id);
              if (!context.mounted) return;
              Navigator.of(context).pop();
              _toast(toastTagDeleted(tag.name));
              await _load();
            },
            child: const Text(btnDeleteConfirm),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Tag> filtered = _filteredTags;
    final List<Tag> visible = filtered.take(_visibleCount).toList();
    final V2Palette p = V2Palette.of(context);
    return ensureFluentTheme(
      context,
      V2Scaffold(
        backgroundColor: p.bg,
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    V2PageHeader(
                      title: navTagsManage,
                      subtitle: tagHeader(filtered.length),
                      actions: <Widget>[
                        FilledButton(
                          style: v2ButtonStyle(
                            background: p.primary,
                            foreground: Colors.white,
                          ),
                          onPressed: _openNewDialog,
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(V2Icons.add, size: 18),
                              SizedBox(width: 6),
                              Text(btnNewTag),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (widget.offline) ...<Widget>[
                      _buildBanner(context, offlineTags),
                      const SizedBox(height: AppSpacing.s2),
                    ],
                    if (_failure) ...<Widget>[
                      _buildFailure(context),
                      const SizedBox(height: AppSpacing.s2),
                    ],
                    if (_tags.length > 50) _buildSearch(context),
                    Expanded(child: _buildBody(context, filtered, visible)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBanner(BuildContext context, String text) {
    return V2Banner(message: text, tone: V2Tone.info);
  }

  Widget _buildFailure(BuildContext context) {
    return V2Banner(
      message: failLoadRetry,
      tone: V2Tone.danger,
      actionLabel: btnRetry,
      onAction: _load,
    );
  }

  Widget _buildSearch(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s3),
      child: Row(
        children: <Widget>[
          Expanded(
            child: TextBox(
              controller: _search,
              placeholder: tagSearchPlaceholder,
              onChanged: (String value) => setState(() {
                _query = value;
                _visibleCount = 100;
              }),
            ),
          ),
          if (_query.isNotEmpty)
            IconButton(
              icon: const Icon(V2Icons.cancel),
              onPressed: () {
                _search.clear();
                setState(() => _query = '');
              },
            ),
        ],
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    List<Tag> filtered,
    List<Tag> visible,
  ) {
    if (_loading) {
      return ListView.builder(
        itemCount: 5,
        itemBuilder: (BuildContext context, int index) =>
            const ListTile(title: ProgressBar()),
      );
    }
    if (_tags.isEmpty) {
      return V2EmptyState(
        icon: V2Icons.tag,
        title: emptyTagsTitle,
        description: emptyTagsDesc,
        primary: FilledButton(
          onPressed: widget.onGoInbox,
          child: const Text(btnGoTagInbox),
        ),
      );
    }
    if (filtered.isEmpty) {
      return V2EmptyState(
        icon: V2Icons.search,
        title: emptySearchQuery(_query),
        description: emptyTagSearchDesc,
        primary: Button(
          onPressed: () {
            _search.clear();
            setState(() => _query = '');
          },
          child: const Text(btnClearSearch),
        ),
      );
    }
    return Column(
      children: <Widget>[
        Expanded(
          child: ListView.builder(
            controller: _scroll,
            itemCount: visible.length,
            itemBuilder: (BuildContext context, int index) =>
                _buildRow(context, visible[index]),
          ),
        ),
        if (_visibleCount >= filtered.length)
          const Padding(
            padding: EdgeInsets.all(AppSpacing.s3),
            child: Text(listNoMore),
          ),
      ],
    );
  }

  Widget _buildRow(BuildContext context, Tag tag) {
    final V2Palette p = V2Palette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: V2Card(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: ListTile(
          leading: Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: Color(tag.colorValue),
              shape: BoxShape.circle,
              border: Border.all(color: p.border),
            ),
          ),
          title: Text(
            tag.name,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: p.text,
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              V2Pill(
                label: tagItemCount.replaceAll(
                  '{itemCount}',
                  '${tag.itemCount}',
                ),
                color: p.textSecondary,
                background: p.surfaceAlt,
              ),
              const SizedBox(width: 4),
              V2MenuButton<String>(
                onSelected: (String action) {
                  if (action == 'rename') _openRenameDialog(tag);
                  if (action == 'merge') _openMergeDialog(tag);
                  if (action == 'delete') _openDeleteDialog(tag);
                },
                items: const <({String value, Widget child})>[
                  (value: 'rename', child: Text(btnRename)),
                  (value: 'merge', child: Text(btnMergeConfirm)),
                  (value: 'delete', child: Text(btnDeleteConfirm)),
                ],
                child: const Icon(V2Icons.more, size: 16),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
