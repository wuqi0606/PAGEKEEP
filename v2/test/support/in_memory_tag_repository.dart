import 'package:bookmarkhub_android/domain/tags/tag.dart';

class InMemoryTagRepository implements TagRepository {
  InMemoryTagRepository({
    List<Tag>? tags,
    Map<String, Set<String>>? links,
    Set<String>? itemIds,
  }) : _tags = <String, Tag>{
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
    final List<Tag> tags =
        _tags.values
            .map(
              (Tag tag) => tag.copyWith(itemCount: _links[tag.id]?.length ?? 0),
            )
            .toList()
          ..sort(
            (Tag a, Tag b) =>
                a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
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
  Future<Tag> createTag(String name, int colorValue) async {
    final String trimmed = name.trim();
    final Tag? duplicate = _byName(trimmed);
    if (duplicate != null) throw TagDuplicateException(duplicate.name);
    final Tag tag = Tag(
      id: 'tag-${_next++}',
      name: trimmed,
      colorValue: colorValue,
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
    final Set<String> merged = <String>{...?_links[toId], ...?_links[fromId]};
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
