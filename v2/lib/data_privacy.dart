import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

// ── 文案（逐字照 #157《数据与隐私业务口径及文案》）────────────────

const String dataOverview = '数据概览';
const String dataStatItems = '条目';
const String dataStatTags = '标签';
const String dataStatCollections = '集合';
const String dataStatRecycle = '回收站';
const String btnExportData = '导出';
const String btnImportBackup = '导入备份';
const String dataPrivacyBody = '本机数据只存在这台设备；导出文件含你的收藏内容、标签与备注，请妥善保管。';
const String exportEmpty = '还没有可导出的条目';
const String exportRunning = '正在导出…';
const String exportPrivacyNote = '备份文件含你的收藏内容、标签与备注，请妥善保管';
const String btnRelogin = '重新登录';
const String importTooNew = '这个备份来自更新的版本，请先升级应用再导入';
const String importOtherBackup = '导入失败：这不是本应用的备份文件';
const String importRolledBack = '导入没有完成，已撤回本次写入；你原来的数据没有变';
const String importReloginNote = '备份不含登录凭证，导入后需要重新登录才能同步';

String exportDone(int count, String path) => '已导出 $count 条到 $path';

String exportRecycleNote(int count) => '回收站里的 $count 条不包含在备份里';

String failExport(String reason) => '导出失败：$reason';

String failImport(String reason) => '导入失败：$reason';

String importResultSummary({required int added, required int skipped}) =>
    '导入完成：新增 $added 条，跳过 $skipped 条';

/// 导出失败的三种允许取值（#157 §3.6，不出现「未知错误」）。
const String exportFailNotWritable = '目录不可写，换个位置再试';
const String exportFailNoSpace = '磁盘空间不足';
const String exportFailInterrupted = '写入中断，请重试';

// ── 统计 ───────────────────────────────────────────────────────────

class LibraryStats {
  const LibraryStats({
    required this.items,
    required this.tags,
    required this.collections,
    required this.trash,
  });

  final int items;
  final int tags;
  final int collections;
  final int trash;
}

/// 千分位整数（#157 §2.2：1,234，不缩写）。
String formatStat(int value) {
  final String digits = value.toString();
  final StringBuffer buffer = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

// ── 备份文件模型（格式照 #169）────────────────────────────────────

const int backupSchemaVersion = 1;
const String backupAppVersion = '2.0.10';
const String backupGenerator = 'bookmark_hub';

class BackupTooNewException implements Exception {
  const BackupTooNewException();
}

class InvalidBackupException implements Exception {
  const InvalidBackupException(this.reason);

  final String reason;
}

class ExportFailure implements Exception {
  const ExportFailure(this.reason);

  final String reason;
}

class BackupSnapshot {
  const BackupSnapshot({
    this.items = const <Map<String, Object?>>[],
    this.tags = const <Map<String, Object?>>[],
    this.collections = const <Map<String, Object?>>[],
    this.collectionItems = const <Map<String, Object?>>[],
    this.syncUnits = const <Map<String, Object?>>[],
    this.settings = const <String, Object?>{},
    this.trashCount = 0,
  });

  final List<Map<String, Object?>> items;
  final List<Map<String, Object?>> tags;
  final List<Map<String, Object?>> collections;
  final List<Map<String, Object?>> collectionItems;
  final List<Map<String, Object?>> syncUnits;
  final Map<String, Object?> settings;
  final int trashCount;

  Map<String, Object?> toJson(DateTime exportedAt) => <String, Object?>{
        'schemaVersion': backupSchemaVersion,
        'appVersion': backupAppVersion,
        'exportedAt': exportedAt.toIso8601String(),
        'generator': backupGenerator,
        'counts': <String, Object?>{
          'items': items.length,
          'tags': tags.length,
          'collections': collections.length,
          'collectionItems': collectionItems.length,
          'syncUnits': syncUnits.length,
        },
        'items': items,
        'tags': tags,
        'collections': collections,
        'collectionItems': collectionItems,
        'syncUnits': syncUnits,
        'settings': settings,
      };
}

class ExportResult {
  const ExportResult({
    required this.path,
    required this.bytes,
    required this.itemCount,
    this.trashCount = 0,
  });

  final String path;
  final int bytes;
  final int itemCount;
  final int trashCount;
}

class ImportSummary {
  const ImportSummary({required this.added, required this.skipped});

  final int added;
  final int skipped;
}

/// 内存版合并策略（#157 §4.1/§4.2）：只合并不覆盖；同 id 跳过、标签同名复用、
/// 集合重名加「（导入）」后缀、设置只补缺不覆盖。
class InMemoryImportSink implements ImportSink {
  InMemoryImportSink({
    Set<String>? itemIds,
    Set<String>? tagNames,
    Set<String>? collectionNames,
    Map<String, Object?>? settings,
    Set<String>? unitKeys,
  })  : itemIds = itemIds ?? <String>{},
        tagNames = tagNames ?? <String>{},
        collectionNames = collectionNames ?? <String>{},
        settings = settings ?? <String, Object?>{},
        unitKeys = unitKeys ?? <String>{};

  final Set<String> itemIds;
  final Set<String> tagNames;
  final Set<String> collectionNames;
  final Map<String, Object?> settings;
  final Set<String> unitKeys;

  @override
  Future<ImportSummary> merge(Map<String, dynamic> backup) async {
    int added = 0;
    int skipped = 0;
    for (final Object? raw in backup['items'] as List<dynamic>) {
      final Map<String, dynamic> item = raw as Map<String, dynamic>;
      final String id = '${item['id']}';
      if (itemIds.contains(id)) {
        skipped++;
      } else {
        itemIds.add(id);
        added++;
      }
    }
    for (final Object? raw in backup['tags'] as List<dynamic>) {
      final Map<String, dynamic> tag = raw as Map<String, dynamic>;
      final String name = '${tag['name']}'.toLowerCase();
      if (!tagNames.contains(name)) tagNames.add(name);
    }
    for (final Object? raw in backup['collections'] as List<dynamic>) {
      final Map<String, dynamic> collection = raw as Map<String, dynamic>;
      String name = '${collection['name']}';
      if (collectionNames.contains(name)) name = '$name（导入）';
      collectionNames.add(name);
    }
    for (final Object? raw in backup['syncUnits'] as List<dynamic>) {
      final Map<String, dynamic> unit = raw as Map<String, dynamic>;
      unitKeys.add('${unit['platform']}:${unit['folderId']}');
    }
    (backup['settings'] as Map<String, dynamic>).forEach(
      (String key, dynamic value) {
        if (!settings.containsKey(key)) settings[key] = value;
      },
    );
    return ImportSummary(added: added, skipped: skipped);
  }
}

abstract class ImportSink {
  Future<ImportSummary> merge(Map<String, dynamic> backup);
}

class BackupService {
  BackupService({
    required this.snapshot,
    this.now,
  });

  final Future<BackupSnapshot> Function() snapshot;
  final DateTime Function()? now;

  /// 导出到指定目录（#157 §3.5 快照语义；文件名 backup-YYYYMMDD-HHmmss.json）。
  Future<ExportResult> exportTo(Directory dir) async {
    final BackupSnapshot data = await snapshot();
    final DateTime time = now?.call() ?? DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final String name = 'backup-${time.year}${two(time.month)}${two(time.day)}-'
        '${two(time.hour)}${two(time.minute)}${two(time.second)}.json';
    final File file = File('${dir.path}${Platform.pathSeparator}$name');
    final String content =
        const JsonEncoder.withIndent('  ').convert(data.toJson(time));
    try {
      await file.writeAsString(content, encoding: utf8, flush: true);
    } on FileSystemException catch (error) {
      final String message = error.message.toLowerCase();
      if (message.contains('space')) {
        throw const ExportFailure(exportFailNoSpace);
      }
      throw const ExportFailure(exportFailNotWritable);
    }
    return ExportResult(
      path: file.path,
      bytes: utf8.encode(content).length,
      itemCount: data.items.length,
      trashCount: data.trashCount,
    );
  }

  /// 导入：版本/合法性校验后交给 sink 合并；不做部分导入。
  Future<ImportSummary> importFrom(FileReader reader, ImportSink sink) async {
    Map<String, dynamic> doc;
    try {
      final String raw = await reader.read();
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        throw const InvalidBackupException(importOtherBackup);
      }
      doc = decoded;
    } on FormatException {
      throw const InvalidBackupException(importOtherBackup);
    }
    _validate(doc);
    return sink.merge(doc);
  }

  void _validate(Map<String, dynamic> doc) {
    if (doc['generator'] != backupGenerator) {
      throw const InvalidBackupException(importOtherBackup);
    }
    final Object? version = doc['schemaVersion'];
    if (version is! int || version < 1) {
      throw const InvalidBackupException(importOtherBackup);
    }
    if (version > backupSchemaVersion) {
      throw const BackupTooNewException();
    }
    const List<String> required = <String>[
      'appVersion',
      'exportedAt',
      'counts',
      'items',
      'tags',
      'collections',
      'collectionItems',
      'syncUnits',
      'settings',
    ];
    for (final String key in required) {
      if (!doc.containsKey(key)) {
        throw const InvalidBackupException(importOtherBackup);
      }
    }
    final Object? counts = doc['counts'];
    if (counts is! Map<String, dynamic>) {
      throw const InvalidBackupException(importOtherBackup);
    }
    for (final String key in <String>[
      'items',
      'tags',
      'collections',
      'collectionItems',
      'syncUnits'
    ]) {
      final Object? list = doc[key];
      if (list is! List<dynamic>) {
        throw const InvalidBackupException(importOtherBackup);
      }
      if (counts[key] != list.length) {
        throw const InvalidBackupException(importOtherBackup);
      }
    }
    if (doc['settings'] is! Map<String, dynamic>) {
      throw const InvalidBackupException(importOtherBackup);
    }
  }
}

/// 文件读取抽象：测试可直接传字符串。
abstract class FileReader {
  Future<String> read();
}

class PathFileReader implements FileReader {
  PathFileReader(this.path);

  final String path;

  @override
  Future<String> read() => File(path).readAsString(encoding: utf8);
}

// ── 页面控制器（测试可注入）────────────────────────────────────────

abstract class DataPrivacyController {
  Future<LibraryStats> loadStats();

  Future<ExportResult> exportBackup();

  Future<ImportSummary> importBackup();
}

class InMemoryDataPrivacyController implements DataPrivacyController {
  InMemoryDataPrivacyController({
    LibraryStats? stats,
    this.exportResult,
    this.importResult,
    this.exportError,
    this.importError,
  }) : stats = stats ??
            const LibraryStats(items: 0, tags: 0, collections: 0, trash: 0);

  LibraryStats stats;
  ExportResult? exportResult;
  ImportSummary? importResult;
  Object? exportError;
  Object? importError;

  @override
  Future<LibraryStats> loadStats() async => stats;

  @override
  Future<ExportResult> exportBackup() async {
    if (exportError != null) throw exportError!;
    return exportResult ??
        const ExportResult(path: 'backup.json', bytes: 0, itemCount: 0);
  }

  @override
  Future<ImportSummary> importBackup() async {
    if (importError != null) throw importError!;
    return importResult ?? const ImportSummary(added: 0, skipped: 0);
  }
}

// ── 数据与隐私页 ───────────────────────────────────────────────────

class DataPrivacyPage extends StatefulWidget {
  const DataPrivacyPage({
    super.key,
    required this.controller,
    this.onRelogin,
  });

  final DataPrivacyController controller;
  final VoidCallback? onRelogin;

  @override
  State<DataPrivacyPage> createState() => _DataPrivacyPageState();
}

class _DataPrivacyPageState extends State<DataPrivacyPage> {
  LibraryStats? _stats;
  bool _loading = true;
  bool _exporting = false;
  bool _importing = false;
  String? _exportError;
  String? _importMessage;
  ImportSummary? _importSummary;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    final LibraryStats stats = await widget.controller.loadStats();
    if (!mounted) return;
    setState(() {
      _stats = stats;
      _loading = false;
    });
  }

  Future<void> _export() async {
    if (_exporting) return;
    setState(() {
      _exporting = true;
      _exportError = null;
    });
    try {
      final ExportResult result = await widget.controller.exportBackup();
      if (!mounted) return;
      setState(() => _exporting = false);
      final List<String> messages = <String>[
        exportDone(result.itemCount, result.path),
        '文件大小：${result.bytes} 字节',
        if (result.trashCount > 0) exportRecycleNote(result.trashCount),
        exportPrivacyNote,
      ];
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: messages.map((String line) => Text(line)).toList(),
          ),
        ),
      );
    } on ExportFailure catch (error) {
      if (!mounted) return;
      setState(() {
        _exporting = false;
        _exportError = error.reason;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _exporting = false;
        _exportError = exportFailInterrupted;
      });
    }
  }

  Future<void> _import() async {
    if (_importing) return;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('导入备份'),
        content: const Text('导入只做合并，不会删除你现有的数据；开始前会自动生成一份导入前备份。'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('开始导入'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _importing = true;
      _importMessage = null;
      _importSummary = null;
    });
    try {
      final ImportSummary summary = await widget.controller.importBackup();
      if (!mounted) return;
      setState(() {
        _importing = false;
        _importSummary = summary;
        _importMessage = null;
      });
      await _loadStats();
    } on BackupTooNewException {
      if (!mounted) return;
      setState(() {
        _importing = false;
        _importMessage = importTooNew;
      });
    } on InvalidBackupException {
      if (!mounted) return;
      setState(() {
        _importing = false;
        _importMessage = importOtherBackup;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _importing = false;
        _importMessage = failImport(importRolledBack);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _stats == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('数据与隐私')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          const Text(dataOverview,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: <Widget>[
                  _statCell(dataStatItems, _stats!.items),
                  _statCell(dataStatTags, _stats!.tags),
                  _statCell(dataStatCollections, _stats!.collections),
                  _statCell(dataStatRecycle, _stats!.trash),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(dataPrivacyBody,
              style: TextStyle(color: scheme.onSurfaceVariant)),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              FilledButton(
                onPressed: _stats!.items == 0 || _exporting ? null : _export,
                child: Text(_exporting ? exportRunning : btnExportData),
              ),
              const SizedBox(width: 12),
              OutlinedButton(
                onPressed: _importing ? null : _import,
                child: const Text(btnImportBackup),
              ),
            ],
          ),
          if (_stats!.items == 0)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(exportEmpty),
            ),
          if (_exportError != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(failExport(_exportError!),
                  style: TextStyle(color: scheme.error)),
            ),
          if (_importMessage != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child:
                  Text(_importMessage!, style: TextStyle(color: scheme.error)),
            ),
          if (_importSummary != null) ...<Widget>[
            const SizedBox(height: 12),
            Text(importResultSummary(
              added: _importSummary!.added,
              skipped: _importSummary!.skipped,
            )),
            const SizedBox(height: 4),
            const Text(importReloginNote),
            TextButton(
              onPressed: widget.onRelogin,
              child: const Text(btnRelogin),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statCell(String label, int value) => Expanded(
        child: Column(
          children: <Widget>[
            Text(formatStat(value),
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontSize: 12)),
          ],
        ),
      );
}
