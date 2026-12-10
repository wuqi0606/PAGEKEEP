/// 导入域（P-16/P-17/P-18）的共享基础：文案表、外部依赖、数据模型。
///
/// 三件事收在这里：
/// - [ImportCopy]：界面文案一律按 key 从 copy/ui-strings.json 取（快照见
///   copy_bundle.dart），页面代码不写字面量中文；
/// - [ImportDeps]：页面需要的全部外部依赖（数据层装配图、书签来源、宿主
///   回调）走构造注入，页面自己不探测网络、不直接弹系统文件框；
/// - 入口数据：[BookmarkSourceCandidate] / [BookmarkFilePayload] 由
///   [ImportSource] 实现产出（桌面默认实现见 bookmark_source.dart）。
library;

import 'package:bookmark_hub/bootstrap/bootstrap.dart';
import 'package:bookmark_hub/importers/bookmarks_importer.dart';

import 'bookmark_source.dart';
import 'copy_bundle.dart';

/// 界面文案表：key → 文本，值来自 copy/ui-strings.json（#38 已验收）。
///
/// 取不到 key 时返回 `⟪key⟫`（显式暴露缺文案）；测试断言页面用到的 key
/// 都在表里、表里的值与源文件一致。
class ImportCopy {
  /// 用给定映射建文案表（测试可传自己的表）。
  const ImportCopy(this._strings);

  /// 标准文案表（copy/ui-strings.json 中本域的快照）。
  const ImportCopy.standard() : _strings = importCopyBundle;

  final Map<String, String> _strings;

  /// 按 key 取文案；[vars] 替换文本里的 `{name}` 占位符。
  String text(String key, [Map<String, Object?>? vars]) {
    final String? raw = _strings[key];
    if (raw == null) {
      return '⟪$key⟫';
    }
    if (vars == null || vars.isEmpty) {
      return raw;
    }
    String out = raw;
    vars.forEach((String name, Object? value) {
      out = out.replaceAll('{$name}', '${value ?? ''}');
    });
    return out;
  }

  /// 表里是否有该 key（测试与防御用）。
  bool has(String key) => _strings.containsKey(key);

  /// 表内 key 集合（防漂移测试用）。
  Iterable<String> get keys => _strings.keys;

  /// 表内条目数。
  int get length => _strings.length;
}

/// 页面依赖：数据层装配图 + 书签来源 + 宿主回调（全部构造注入）。
class ImportDeps {
  /// 创建依赖。
  const ImportDeps({
    required this.graph,
    this.copy = const ImportCopy.standard(),
    this.source = const DesktopBookmarkSource(),
    this.offline = false,
    this.parseContent = BookmarkImporter.parse,
    this.batchId,
    this.onViewBookmarks,
    this.onImportAgain,
    this.onCancel,
    this.onPreviewReady,
    this.onResultReady,
    this.onRetryFailed,
  });

  /// 数据层装配图（条目仓储从这里取）。
  final AppGraph graph;

  /// 文案表。
  final ImportCopy copy;

  /// 书签来源：检测本机浏览器书签、读取用户选的文件。
  final ImportSource source;

  /// 是否离线（导入读本机文件，不受网络影响；页面不因离线改行为）。
  final bool offline;

  /// 内容解析入口；默认 [BookmarkImporter.parse]。测试可注入假解析器。
  final BookmarkParseResult Function(String content) parseContent;

  /// 本批次的批次号；为空时页面按时间生成（`import-<微秒>`）。
  final String? batchId;

  /// 「查看导入的书签」回调（跳收藏箱）。
  final void Function()? onViewBookmarks;

  /// 「再次导入」回调（回到 P-16）。
  final void Function()? onImportAgain;

  /// 取消/返回回调（回到 P-16 或上一页）。
  final void Function()? onCancel;

  /// 解析完成后回调；有值时页面不自己 push P-17（供宿主/测试接管）。
  final void Function(BookmarkParseResult result)? onPreviewReady;

  /// 导入完成后回调；有值时页面不自己 push P-18。
  final void Function(ImportOutcome outcome)? onResultReady;

  /// 结果页「重试失败项」回调。
  final void Function(List<ImportFailure> failures)? onRetryFailed;
}

/// 导入结果（P-18 的展示数据）。
class ImportOutcome {
  /// 创建结果。
  const ImportOutcome({
    required this.batchId,
    required this.added,
    required this.skipped,
    required this.invalid,
    required this.failed,
    required this.failures,
    this.total,
  });

  /// 批次号（写入条目的 `import_batch_id`）。
  final String batchId;

  /// 新增条数。
  final int added;

  /// 重复跳过条数（数据库里已存在、内容未变化）。
  final int skipped;

  /// 解析阶段跳过的无效条目数（URL 无效等）。
  final int invalid;

  /// 写入失败的条数。
  final int failed;

  /// 失败明细，可重试。
  final List<ImportFailure> failures;

  /// 本次计划导入的总条数（新增+重复+无效，不含失败重试）。
  final int? total;

  /// 是否有失败项。
  bool get hasFailures => failed > 0;
}

/// 一条写入失败记录。
class ImportFailure {
  /// 创建失败记录。
  const ImportFailure({required this.entry, required this.message});

  /// 失败的条目。
  final BookmarkEntry entry;

  /// 失败原因（宿主/数据层给的说明）。
  final String message;
}
