import 'package:material_ui/material_ui.dart';
import 'package:bookmarkhub_android/ui/theme/app_theme.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/widgets/cmp.dart';
import 'package:bookmarkhub_android/features/tags/tag_strings.dart';
import 'package:bookmarkhub_android/features/tags/tag_models.dart';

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
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openNewDialog() async {
    final TextEditingController name = TextEditingController();
    Color selected = tagPresetColors[_tags.length % tagPresetColors.length];
    String? error;
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setDialogState) {
          final bool valid = validateTagName(name.text) == null;
          return AlertDialog(
            title: const Text(btnNewTag),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                TextField(
                  controller: name,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: '标签名'),
                  onChanged: (String value) =>
                      setDialogState(() => error = null),
                ),
                const SizedBox(height: AppSpacing.s3),
                Wrap(
                  spacing: 8,
                  children: tagPresetColors
                      .map((Color color) => GestureDetector(
                            onTap: () => setDialogState(() => selected = color),
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: selected == color
                                      ? Colors.black54
                                      : Colors.transparent,
                                  width: 2,
                                ),
                              ),
                            ),
                          ))
                      .toList(),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.s2),
                    child: Text(error!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error)),
                  ),
                const SizedBox(height: AppSpacing.s1),
                Text(tagNamingRule,
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
            actions: <Widget>[
              TextButton(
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
                          final Tag tag = await widget.repository
                              .createTag(name.text, selected.toARGB32());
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
            AlertDialog(
          title: const Text(dialogTagRenameTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TextField(
                controller: name,
                autofocus: true,
                decoration: const InputDecoration(labelText: '标签名'),
                onChanged: (String value) => setDialogState(() => error = null),
              ),
              const SizedBox(height: AppSpacing.s2),
              const Text(dialogTagRenameBody),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.s2),
                  child: Text(error!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                ),
            ],
          ),
          actions: <Widget>[
            TextButton(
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
    final List<Tag> others =
        _tags.where((Tag tag) => tag.id != from.id).toList();
    if (others.isEmpty) return;
    Tag target = others.first;
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setDialogState) =>
            AlertDialog(
          title: const Text(dialogTagMergeTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              DropdownButton<Tag>(
                value: target,
                items: others
                    .map((Tag tag) => DropdownMenuItem<Tag>(
                          value: tag,
                          child: Text(tagRowWithCount
                              .replaceAll('{name}', tag.name)
                              .replaceAll('{itemCount}', '${tag.itemCount}')),
                        ))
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
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(btnCancel),
            ),
            FilledButton(
              onPressed: () async {
                final TagMergeResult result =
                    await widget.repository.mergeTag(from.id, target.id);
                if (!context.mounted) return;
                Navigator.of(context).pop();
                _toast(toastTagMerged(
                  from.name,
                  result.target.name,
                  result.target.itemCount,
                ));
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
      builder: (BuildContext context) => AlertDialog(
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
          TextButton(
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
    return Scaffold(
      appBar: AppBar(title: const Text(navTagsManage)),
      body: CmpPageBody(
        maxWidth: 860,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (widget.offline) ...<Widget>[
              _buildBanner(context, offlineTags),
              const SizedBox(height: AppSpacing.s2),
            ],
            if (_failure) ...<Widget>[
              _buildFailure(context),
              const SizedBox(height: AppSpacing.s2),
            ],
            _buildHeader(context, filtered.length),
            if (_tags.length > 50) _buildSearch(context),
            Expanded(child: _buildBody(context, filtered, visible)),
          ],
        ),
      ),
    );
  }

  Widget _buildBanner(BuildContext context, String text) {
    return CmpBanner(message: text, tone: CmpTone.info);
  }

  Widget _buildFailure(BuildContext context) {
    return CmpBanner(
      message: failLoadRetry,
      tone: CmpTone.danger,
      actionLabel: btnRetry,
      onAction: _load,
    );
  }

  Widget _buildHeader(BuildContext context, int count) {
    final CmpPalette p = cmpPaletteOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s3),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              tagHeader(count),
              style: TextStyle(
                fontSize: AppTextSize.bodySm,
                fontWeight: FontWeight.w600,
                color: p.muted,
              ),
            ),
          ),
          FilledButton.icon(
            onPressed: _openNewDialog,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text(btnNewTag),
          ),
        ],
      ),
    );
  }

  Widget _buildSearch(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s3),
      child: TextField(
        controller: _search,
        decoration: InputDecoration(
          hintText: tagSearchPlaceholder,
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  tooltip: btnClearSearch,
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _search.clear();
                    setState(() => _query = '');
                  },
                ),
        ),
        onChanged: (String value) => setState(() {
          _query = value;
          _visibleCount = 100;
        }),
      ),
    );
  }

  Widget _buildBody(
      BuildContext context, List<Tag> filtered, List<Tag> visible) {
    if (_loading) {
      return ListView.builder(
        itemCount: 5,
        itemBuilder: (BuildContext context, int index) => const ListTile(
          title: LinearProgressIndicator(),
        ),
      );
    }
    if (_tags.isEmpty) {
      return CmpEmptyState(
        icon: Icons.sell_outlined,
        title: emptyTagsTitle,
        description: emptyTagsDesc,
        primary: FilledButton(
          onPressed: widget.onGoInbox,
          child: const Text(btnGoTagInbox),
        ),
      );
    }
    if (filtered.isEmpty) {
      return CmpEmptyState(
        icon: Icons.search_off_rounded,
        title: emptySearchQuery(_query),
        description: emptyTagSearchDesc,
        primary: TextButton(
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
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s2),
      child: CmpSurface(
        child: ListTile(
          leading: Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: Color(tag.colorValue), shape: BoxShape.circle),
          ),
          title: Text(tag.name),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(tagItemCount.replaceAll('{itemCount}', '${tag.itemCount}')),
              PopupMenuButton<String>(
                tooltip: tagMenuHint,
                onSelected: (String action) {
                  if (action == 'rename') _openRenameDialog(tag);
                  if (action == 'merge') _openMergeDialog(tag);
                  if (action == 'delete') _openDeleteDialog(tag);
                },
                itemBuilder: (BuildContext context) =>
                    const <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(
                      value: 'rename', child: Text(btnRename)),
                  PopupMenuItem<String>(
                      value: 'merge', child: Text(btnMergeConfirm)),
                  PopupMenuItem<String>(
                      value: 'delete', child: Text(btnDeleteConfirm)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
