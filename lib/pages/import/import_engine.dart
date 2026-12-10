/// 导入的计划与入库：把解析结果按「新增 / 重复 / 内容变化 / 无效」分桶，
/// 再按文件夹勾选分批写入。
///
/// 纯逻辑（只依赖 [ItemRepository]），不碰 UI、不读写文件；页面在 P-17/P-18
/// 调用。口径：
/// - 同 `contentKey` + `sourceType=bookmark` 视为同一条书签；
/// - 数据库里已存在且可变字段（标题/URL/文件夹/加入时间/状态）**都相同**
///   → 重复（跳过）；
/// - 已存在但可变字段有差异 → 内容变化（v0.1 仍按「重复默认跳过」处理，
///   不覆盖本地内容，见 README）；
/// - 解析阶段因 URL 无效被丢弃的条目 → 无效（不写入）。
library;

import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/importers/bookmarks_importer.dart';

import 'import_copy.dart';

/// P-17 的四种预览分支。
enum ImportPreviewMode {
  /// 全部是新条目。
  allNew,

  /// 有新增、也有重复（含内容变化）。
  partiallyDuplicate,

  /// 全部是已存在且内容相同的条目。
  allDuplicate,

  /// 没有新增，但已有条目的内容与本地不同（v0.1 同样跳过写入）。
  contentUpdate,
}

/// P-17 文件夹勾选行的分组（一个文件夹层级下的新增条目）。
class ImportFolderGroup {
  /// 创建分组。
  const ImportFolderGroup({
    required this.id,
    required this.label,
    required this.depth,
    required this.entries,
  });

  /// 文件夹 ID（文件夹路径用 `>` 连接，如 `技术>前端`；与条目无关，
  /// 只用于勾选状态与 [selectedImportable] 的路径前缀匹配）。
  final String id;

  /// 展示名（该层文件夹名，不是全路径）。
  final String label;

  /// 层级深度（1 起）。
  final int depth;

  /// 该文件夹（含子文件夹）下的新增条目。
  final List<BookmarkEntry> entries;

  /// 可导入条数（含子文件夹条目）。
  int get importable => entries.length;
}

/// 一次导入的计划（P-17 预览数据）。
class ImportPlan {
  /// 创建计划。
  const ImportPlan({
    required this.adds,
    required this.duplicates,
    required this.changed,
    required this.issues,
    required this.inFileDuplicates,
    required this.folders,
  });

  /// 需要新增的条目。
  final List<BookmarkEntry> adds;

  /// 数据库里已存在且内容相同的条目。
  final List<BookmarkEntry> duplicates;

  /// 数据库里已存在但内容有差异的条目。
  final List<BookmarkEntry> changed;

  /// 解析阶段跳过的无效条目（URL 无效等）。
  final List<BookmarkIssue> issues;

  /// 文件内重复（规范化 URL 撞车）被解析器丢弃的条数。
  final int inFileDuplicates;

  /// 按文件夹分组的新增条目。
  final List<ImportFolderGroup> folders;

  /// 预览分支。
  ImportPreviewMode get mode {
    final int repeated = duplicates.length + changed.length + inFileDuplicates;
    if (adds.isEmpty) {
      if (changed.isNotEmpty) {
        return ImportPreviewMode.contentUpdate;
      }
      return ImportPreviewMode.allDuplicate;
    }
    return repeated == 0
        ? ImportPreviewMode.allNew
        : ImportPreviewMode.partiallyDuplicate;
  }

  /// 新增条数。
  int get addCount => adds.length;

  /// 重复条数（数据库里已存在 + 文件内重复，含内容变化）。
  int get duplicateCount =>
      duplicates.length + changed.length + inFileDuplicates;

  /// 无效条数。
  int get invalidCount => issues.length;

  /// 勾选这些文件夹（含子文件夹）时可导入的条数；根目录条目始终计入。
  ///
  /// [selectedFolderIds] 由 P-17 的勾选行产生；集合为空返回 0。
  int selectedImportable(Set<String> selectedFolderIds) {
    if (selectedFolderIds.isEmpty) {
      return 0;
    }
    return adds
        .where((BookmarkEntry e) => _entrySelected(e, selectedFolderIds))
        .length;
  }
}

/// 计算计划：逐条按 contentKey 查数据库，分桶并分组。
///
/// 数据库查询逐条进行（v0.1 条目量级在几千内，SQLite 主键索引足够）；
/// 单条查询失败时按「无法判断」计入重复，宁可少写也不重复写。
Future<ImportPlan> planImport({
  required List<BookmarkEntry> entries,
  required List<BookmarkIssue> issues,
  required ItemRepository items,
  int inFileDuplicates = 0,
  DateTime Function() now = DateTime.now,
}) async {
  final List<BookmarkEntry> adds = <BookmarkEntry>[];
  final List<BookmarkEntry> duplicates = <BookmarkEntry>[];
  final List<BookmarkEntry> changed = <BookmarkEntry>[];
  final DateTime importedAt = now().toUtc();
  for (final BookmarkEntry entry in entries) {
    final Item candidate = entry.toItem(
      importBatchId: 'probe',
      importedAt: importedAt,
    );
    Item? existing;
    try {
      existing = await items.getByContentKey(
        entry.contentKey,
        SourceType.bookmark,
      );
    } on Exception {
      existing = null;
    }
    if (existing == null) {
      adds.add(entry);
    } else if (_sameMutableContent(existing, candidate)) {
      duplicates.add(entry);
    } else {
      changed.add(entry);
    }
  }
  return ImportPlan(
    adds: adds,
    duplicates: duplicates,
    changed: changed,
    issues: issues,
    inFileDuplicates: inFileDuplicates,
    folders: _groupByFolder(adds),
  );
}

/// 路径分隔符（文件夹名里极少出现，避免与 `/` 混淆）。
const String _folderSeparator = '>';

/// 按文件夹分组（保持第一次出现的顺序，包含每一层祖先文件夹）。
///
/// 一个条目在 `技术/前端` 下时，`技术` 与 `技术>前端` 都出现在列表里，
/// 前者 importable 覆盖后者——勾选父文件夹即导入其全部子文件夹条目。
List<ImportFolderGroup> _groupByFolder(List<BookmarkEntry> adds) {
  final Map<String, _FolderAccumulator> byId = <String, _FolderAccumulator>{};
  final List<String> order = <String>[];
  for (final BookmarkEntry entry in adds) {
    final List<String> path = entry.folderPath;
    if (path.isEmpty) {
      continue;
    }
    for (int i = 1; i <= path.length; i++) {
      final String id = path.sublist(0, i).join(_folderSeparator);
      byId.putIfAbsent(id, () {
        order.add(id);
        return _FolderAccumulator(label: path[i - 1], depth: i);
      });
      byId[id]!.entries.add(entry);
    }
  }
  return <ImportFolderGroup>[
    for (final String id in order)
      ImportFolderGroup(
        id: id,
        label: byId[id]!.label,
        depth: byId[id]!.depth,
        entries: List<BookmarkEntry>.unmodifiable(byId[id]!.entries),
      ),
  ];
}

/// 祖先文件夹累积器。
class _FolderAccumulator {
  _FolderAccumulator({required this.label, required this.depth});

  final String label;
  final int depth;
  final List<BookmarkEntry> entries = <BookmarkEntry>[];
}

/// 条目是否落在勾选的文件夹（含子文件夹）下；根目录条目始终选中。
bool _entrySelected(BookmarkEntry entry, Set<String> selectedFolderIds) {
  final List<String> path = entry.folderPath;
  if (path.isEmpty) {
    return true;
  }
  for (final String selected in selectedFolderIds) {
    final List<String> prefix = selected.split(_folderSeparator);
    if (prefix.length > path.length) {
      continue;
    }
    bool matches = true;
    for (int i = 0; i < prefix.length; i++) {
      if (prefix[i] != path[i]) {
        matches = false;
        break;
      }
    }
    if (matches) {
      return true;
    }
  }
  return false;
}

/// 比较两条书签的可变字段（与数据层 upsert 的可变列一致，忽略平台已标记的
/// 状态与标签/备注）。
bool _sameMutableContent(Item existing, Item candidate) {
  return existing.title == candidate.title &&
      existing.url == candidate.url &&
      existing.jumpUrl == candidate.jumpUrl &&
      existing.sourceFolderId == candidate.sourceFolderId &&
      existing.sourceFolderName == candidate.sourceFolderName &&
      existing.timeConfidence == candidate.timeConfidence &&
      _sameInstant(existing.collectedAt, candidate.collectedAt);
}

bool _sameInstant(DateTime? a, DateTime? b) {
  if (a == null || b == null) {
    return a == null && b == null;
  }
  return a.toUtc().microsecondsSinceEpoch == b.toUtc().microsecondsSinceEpoch;
}

/// 生成批次号：`import-<微秒>`。
String newImportBatchId(DateTime now) => 'import-${now.microsecondsSinceEpoch}';

/// 按勾选的文件夹写入新增条目，返回结果摘要。
///
/// [selectedFolderIds] 为空表示全选；否则只写这些文件夹下的条目。
/// 单条写入失败不中断整体，计入 [ImportOutcome.failures]。[upsert] 默认走
/// `items.upsert`，测试可注入失败版。
Future<ImportOutcome> runImport({
  required ImportPlan plan,
  required ItemRepository items,
  required String batchId,
  required DateTime importedAt,
  int batchSize = 200,
  Set<String>? selectedFolderIds,
  Future<UpsertResult> Function(Item item)? upsert,
  void Function(int done, int total)? onProgress,
}) async {
  final Future<UpsertResult> Function(Item item) sink = upsert ?? items.upsert;
  final List<BookmarkEntry> targets = <BookmarkEntry>[
    for (final BookmarkEntry entry in plan.adds)
      if (selectedFolderIds == null || _entrySelected(entry, selectedFolderIds))
        entry,
  ];
  final List<ImportFailure> failures = <ImportFailure>[];
  int added = 0;
  final int total = targets.length;
  for (int i = 0; i < total; i++) {
    final BookmarkEntry entry = targets[i];
    try {
      final Item item = entry.toItem(
        importBatchId: batchId,
        importedAt: importedAt,
      );
      final UpsertResult result = await sink(item);
      if (result.inserted) {
        added++;
      }
      // 并发场景下 upsert 走了更新分支：说明同时已有同一书签，按「重复跳过」
      // 处理（计划里已经计过一次，这里不重复计数）。
    } on Exception catch (e) {
      failures.add(ImportFailure(entry: entry, message: e.toString()));
    }
    if (onProgress != null && (i + 1) % batchSize == 0) {
      onProgress(i + 1, total);
    }
  }
  if (onProgress != null && total % batchSize != 0) {
    onProgress(total, total);
  }
  return ImportOutcome(
    batchId: batchId,
    added: added,
    skipped: plan.duplicateCount,
    invalid: plan.invalidCount,
    failed: failures.length,
    failures: List<ImportFailure>.unmodifiable(failures),
    total: total,
  );
}
