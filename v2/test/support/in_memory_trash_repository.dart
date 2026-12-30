import 'package:bookmarkhub_android/domain/trash/trash_models.dart';

class InMemoryTrashRepository implements TrashRepository {
  InMemoryTrashRepository({List<TrashItem>? items, this.fixedNow})
      : _items = List<TrashItem>.of(items ?? <TrashItem>[]);

  final List<TrashItem> _items;
  final DateTime? fixedNow;

  /// 已恢复的条目（测试用来断言标签与备注保留）。
  final List<TrashItem> restored = <TrashItem>[];
  int cleanupCalls = 0;

  @override
  DateTime now() => fixedNow ?? DateTime.now();

  @override
  Future<List<TrashItem>> loadItems() async {
    final List<TrashItem> sorted = List<TrashItem>.of(_items)
      ..sort((TrashItem a, TrashItem b) => b.deletedAt.compareTo(a.deletedAt));
    return List<TrashItem>.unmodifiable(sorted);
  }

  @override
  Future<int> cleanupExpired() async {
    cleanupCalls++;
    final DateTime current = now();
    final int before = _items.length;
    _items.removeWhere((TrashItem item) => !item.expiresAt.isAfter(current));
    return before - _items.length;
  }

  @override
  Future<TrashItem?> restore(String id) async {
    final int index = _items.indexWhere((TrashItem item) => item.id == id);
    if (index < 0) return null;
    final TrashItem item = _items.removeAt(index);
    restored.add(item);
    return item;
  }

  @override
  Future<void> purge(String id) async {
    _items.removeWhere((TrashItem item) => item.id == id);
  }

  @override
  Future<void> empty() async {
    _items.clear();
  }
}
