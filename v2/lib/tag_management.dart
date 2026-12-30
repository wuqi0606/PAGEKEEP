import 'package:material_ui/material_ui.dart';
import 'ui/theme/tokens.dart';

// ── 文案（逐字照 #156《V2.0.10 标签管理页规格》）────────────────

const String tagListHeader = '标签 · 共 {n} 个';
const String btnNewTag = '新建标签';
const String tagMenuHint = '重命名、合并、删除都在菜单里；删除只解除关联，不删条目';
const String tagColorRule = '颜色只用 8 个预设色，同色不重复计数；新建时按标签名取默认色';
const String tagNamingRule = '标签名 1–24 个字符，不能只用空格；同名标签不能并存';
const String emptyTagsTitle = '还没有标签';
const String emptyTagsDesc = '给条目打标签后，可以在这里统一管理、合并与重命名。';
const String btnGoTagInbox = '去收藏箱打标签';
const String dialogTagRenameTitle = '重命名标签';
const String dialogTagRenameBody = '改名后所有关联条目同步显示新名字';
const String dialogTagMergeTitle = '合并标签';
const String dialogTagDeleteTitle = '删除标签';
const String toastTagRenamed = '标签已改名';
const String offlineTags = '离线：标签管理可用，变更只存本机';

/// `fail.load_retry`：加载失败横幅的提示。
const String failLoadRetry = '加载失败，请重试';
const String btnRetry = '重试';
const String btnCancel = '取消';
const String tagSearchPlaceholder = '搜索标签';
const String emptyTagSearchDesc = '换个关键词，或新建一个同名标签后合并。';
const String btnClearSearch = '清除搜索';
const String tagIrreversible = '此操作不可撤销';
const String listNoMore = '没有更多了';
const String btnCreate = '创建';

/// `btn.merge`：标签行菜单里的合并。
const String btnMergeConfirm = '合并';

/// `btn.delete`：标签行菜单里的删除。
const String btnDeleteConfirm = '删除';

// ── 本文件界面用到的通用文案键（#241 收口：界面中文一律按名引用）──────────

/// `nav.tags_manage`：标签管理页标题。
const String navTagsManage = '标签管理';

/// `btn.rename`：标签行菜单里的重命名。
const String btnRename = '重命名';

/// `unit.rename_save`：改名对话框的保存。
const String btnSaveTagRename = '保存';

// ── #252：带占位符的文案常量（值逐字等于 copy/ui-strings.json 的登记文案）──

/// `tag.list_header_count`：标签列表表头计数。
const String tagListHeaderCount = '标签 · 共 {count} 个';

String tagHeader(int count) =>
    tagListHeaderCount.replaceAll('{count}', '$count');

String failTagDup(String name) => '标签重名：已有同名标签「$name」，可以合并';

/// `tag.search_no_match`：搜索无结果。
const String tagSearchNoMatch = '没有找到「{query}」';

String emptySearchQuery(String query) =>
    tagSearchNoMatch.replaceAll('{query}', query);

String dialogTagMergeBody(String from, String to) =>
    '合并后「$from」的条目并入「$to」，条目本身不删除';

/// `tag.delete_rel_note`：删除标签只解除关联。
const String tagDeleteRelNote = '删除只解除「{name}」与 {count} 条条目的关联，条目本身不删除';

String dialogTagDeleteBody(String name, int count) =>
    tagDeleteRelNote.replaceAll('{name}', name).replaceAll('{count}', '$count');

/// `tag.created`：新建标签成功。
const String tagCreated = '已新建标签「{name}」';

String toastTagCreated(String name) => tagCreated.replaceAll('{name}', name);

/// `tag.merged`：合并标签成功。
const String tagMerged = '已合并：{from} 并入 {to}，共 {count} 条';

String toastTagMerged(String from, String to, int count) => tagMerged
    .replaceAll('{from}', from)
    .replaceAll('{to}', to)
    .replaceAll('{count}', '$count');

/// `tag.row_with_count`：标签行「名称（N 条）」。
const String tagRowWithCount = '{name}（{itemCount} 条）';

/// `tag.item_count`：标签行右侧条数。
const String tagItemCount = '{itemCount} 条';

String toastTagDeleted(String name) => '已删除标签「$name」，条目保留';

/// 8 个预设色（#156 `tag.color_rule`）。
const List<Color> tagPresetColors = <Color>[
  Color(0xFFE57373),
  Color(0xFFFFB74D),
  Color(0xFFFFF176),
  Color(0xFF81C784),
  Color(0xFF4FC3F7),
  Color(0xFF7986CB),
  Color(0xFFBA68C8),
  Color(0xFFA1887F),
];

const int tagNameMaxLength = 24;

/// 名称校验：空白、长度、控制字符；重名由仓库判断。
String? validateTagName(String raw) {
  final String name = raw.trim();
  if (name.isEmpty) return tagNamingRule;
  if (name.runes.length > tagNameMaxLength) return tagNamingRule;
  if (RegExp(r'[\x00-\x1F\x7F]').hasMatch(name)) return tagNamingRule;
  return null;
}

// ── 模型与仓库 ─────────────────────────────────────────────────────

class Tag {
  const Tag({
    required this.id,
    required this.name,
    required this.color,
    this.itemCount = 0,
  });

  final String id;
  final String name;
  final Color color;
  final int itemCount;

  Tag copyWith({String? name, Color? color, int? itemCount}) => Tag(
        id: id,
        name: name ?? this.name,
        color: color ?? this.color,
        itemCount: itemCount ?? this.itemCount,
      );
}

class TagDuplicateException implements Exception {
  const TagDuplicateException(this.name);

  final String name;
}

class TagMergeResult {
  const TagMergeResult({
    required this.target,
    required this.movedItems,
  });

  final Tag target;
  final int movedItems;
}

abstract class TagRepository {
  Future<List<Tag>> loadTags();

  Future<Tag> createTag(String name, Color color);

  Future<Tag> renameTag(String tagId, String name);

  Future<TagMergeResult> mergeTag(String fromId, String toId);

  /// 只解除引用，不删条目。
  Future<void> deleteTag(String tagId);
}

class InMemoryTagRepository implements TagRepository {
  InMemoryTagRepository({
    List<Tag>? tags,
    Map<String, Set<String>>? links,
    Set<String>? itemIds,
  })  : _tags = <String, Tag>{
          for (final Tag tag in tags ?? <Tag>[]) tag.id: tag,
        },
        _links = <String, Set<String>>{
          for (final MapEntry<String, Set<String>> entry
              in (links ?? <String, Set<String>>{}).entries)
            entry.key: Set<String>.of(entry.value),
        },
        _itemIds = Set<String>.of(itemIds ?? <String>{});

  final Map<String, Tag> _tags;
  final Map<String, Set<String>> _links;
  final Set<String> _itemIds;
  int _next = 1;

  int get itemCount => _itemIds.length;

  @override
  Future<List<Tag>> loadTags() async {
    final List<Tag> tags = _tags.values
        .map((Tag tag) => tag.copyWith(itemCount: _links[tag.id]?.length ?? 0))
        .toList()
      ..sort((Tag a, Tag b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return tags;
  }

  Tag? _byName(String name, {String? exceptId}) {
    final String key = name.trim().toLowerCase();
    for (final Tag tag in _tags.values) {
      if (tag.id != exceptId && tag.name.toLowerCase() == key) return tag;
    }
    return null;
  }

  @override
  Future<Tag> createTag(String name, Color color) async {
    final String trimmed = name.trim();
    final Tag? duplicate = _byName(trimmed);
    if (duplicate != null) throw TagDuplicateException(duplicate.name);
    final Tag tag = Tag(
      id: 'tag-${_next++}',
      name: trimmed,
      color: color,
    );
    _tags[tag.id] = tag;
    _links[tag.id] = <String>{};
    return tag;
  }

  @override
  Future<Tag> renameTag(String tagId, String name) async {
    final String trimmed = name.trim();
    final Tag? duplicate = _byName(trimmed, exceptId: tagId);
    if (duplicate != null) throw TagDuplicateException(duplicate.name);
    final Tag tag = _tags[tagId]!;
    final Tag renamed = tag.copyWith(name: trimmed);
    _tags[tagId] = renamed;
    return renamed.copyWith(itemCount: _links[tagId]?.length ?? 0);
  }

  @override
  Future<TagMergeResult> mergeTag(String fromId, String toId) async {
    final Tag to = _tags[toId]!;
    final Set<String> merged = <String>{
      ...?_links[toId],
      ...?_links[fromId],
    };
    _links[toId] = merged;
    _links.remove(fromId);
    _tags.remove(fromId);
    return TagMergeResult(
      target: to.copyWith(itemCount: merged.length),
      movedItems: _links[toId]!.length,
    );
  }

  @override
  Future<void> deleteTag(String tagId) async {
    _links.remove(tagId);
    _tags.remove(tagId);
  }
}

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
                              .createTag(name.text, selected);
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
      body: Column(
        children: <Widget>[
          if (widget.offline) _buildBanner(context, offlineTags),
          if (_failure) _buildFailure(context),
          _buildHeader(context, filtered.length),
          if (_tags.length > 50) _buildSearch(context),
          Expanded(child: _buildBody(context, filtered, visible)),
        ],
      ),
    );
  }

  Widget _buildBanner(BuildContext context, String text) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: scheme.secondaryContainer,
      padding: const EdgeInsets.all(AppSpacing.s3),
      child: Text(text, style: TextStyle(color: scheme.onSecondaryContainer)),
    );
  }

  Widget _buildFailure(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: scheme.errorContainer,
      padding: const EdgeInsets.all(AppSpacing.s3),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(failLoadRetry,
                style: TextStyle(color: scheme.onErrorContainer)),
          ),
          TextButton(onPressed: _load, child: const Text(btnRetry)),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.s4, AppSpacing.s3, AppSpacing.s4, AppSpacing.s2),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(tagHeader(count))),
          FilledButton(
            onPressed: _openNewDialog,
            child: const Text(btnNewTag),
          ),
        ],
      ),
    );
  }

  Widget _buildSearch(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.s4, AppSpacing.s0, AppSpacing.s4, AppSpacing.s2),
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
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Text(emptyTagsTitle),
            const SizedBox(height: AppSpacing.s2),
            const Text(emptyTagsDesc),
            const SizedBox(height: AppSpacing.s3),
            FilledButton(
              onPressed: widget.onGoInbox,
              child: const Text(btnGoTagInbox),
            ),
          ],
        ),
      );
    }
    if (filtered.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(emptySearchQuery(_query)),
            const SizedBox(height: AppSpacing.s2),
            const Text(emptyTagSearchDesc),
            TextButton(
              onPressed: () {
                _search.clear();
                setState(() => _query = '');
              },
              child: const Text(btnClearSearch),
            ),
          ],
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
    return ListTile(
      leading: Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(color: tag.color, shape: BoxShape.circle),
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
              PopupMenuItem<String>(value: 'rename', child: Text(btnRename)),
              PopupMenuItem<String>(
                  value: 'merge', child: Text(btnMergeConfirm)),
              PopupMenuItem<String>(
                  value: 'delete', child: Text(btnDeleteConfirm)),
            ],
          ),
        ],
      ),
    );
  }
}
