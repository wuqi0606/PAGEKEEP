import 'dart:io';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:bookmarkhub_android/features/privacy/privacy_strings.dart';
import 'package:bookmarkhub_android/features/privacy/backup_models.dart';
import 'package:bookmarkhub_android/data/backup_service.dart';
import 'package:bookmarkhub_android/data/db/database.dart';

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

// ── 真实库版页面控制器 ─────────────────────────────────────────────

/// 真实库版的数据与隐私控制器：导出落真实文件、导入写真实库、统计走真实表。
class SqliteDataPrivacyController implements DataPrivacyController {
  SqliteDataPrivacyController({
    required this.db,
    required this.backupDirectory,
    this.dbPath,
    this.now,
  });

  final AppDatabase db;

  /// 导出目录。
  final Directory backupDirectory;

  /// 库文件路径（导入前拿来做文件级备份）。
  final String? dbPath;

  final DateTime Function()? now;

  /// 导入前生成的备份文件路径（最近一次）。
  String? lastBackupPath;

  @override
  Future<LibraryStats> loadStats() async {
    // 四格都从真实表 count(*) 读；**回收站不计入条目数**（#157 §2）。
    final Expression<int> itemExpr = db.items.id.count();
    final Expression<int> tagExpr = db.tags.id.count();
    final Expression<int> collectionExpr = db.collections.id.count();
    final Expression<int> trashExpr = db.trashItems.id.count();
    final TypedResult itemsRow = await (db.selectOnly(db.items)
          ..addColumns(<Expression<Object>>[itemExpr]))
        .getSingle();
    final TypedResult tagsRow = await (db.selectOnly(db.tags)
          ..addColumns(<Expression<Object>>[tagExpr]))
        .getSingle();
    final TypedResult collectionsRow = await (db.selectOnly(db.collections)
          ..addColumns(<Expression<Object>>[collectionExpr]))
        .getSingle();
    final TypedResult trashRow = await (db.selectOnly(db.trashItems)
          ..addColumns(<Expression<Object>>[trashExpr]))
        .getSingle();
    return LibraryStats(
      items: itemsRow.read(itemExpr) ?? 0,
      tags: tagsRow.read(tagExpr) ?? 0,
      collections: collectionsRow.read(collectionExpr) ?? 0,
      trash: trashRow.read(trashExpr) ?? 0,
    );
  }

  @override
  Future<ExportResult> exportBackup() async {
    final BackupSnapshot snapshot = await SqliteBackupSnapshot(db).build();
    final BackupService service = BackupService(
      snapshot: () async => snapshot,
      now: now,
    );
    return service.exportTo(backupDirectory);
  }

  @override
  Future<ImportSummary> importBackup() async {
    final File? file = await _pickBackupFile();
    if (file == null) {
      throw const InvalidBackupException(importOtherBackup);
    }
    // 导入前自动备份：把现有库复制一份，失败时可回滚（#201 第 3 条）。
    await _backupLibrary();
    final BackupService service = BackupService(
      snapshot: () async => const BackupSnapshot(),
      now: now,
    );
    return service.importFrom(PathFileReader(file.path), SqliteImportSink(db));
  }

  /// 导入前把库文件复制一份备份。
  Future<void> _backupLibrary() async {
    final String? path = dbPath;
    if (path == null) return;
    final File source = File(path);
    if (!await source.exists()) return;
    final File backup =
        File('$path.bak-${DateTime.now().millisecondsSinceEpoch}');
    await source.copy(backup.path);
    lastBackupPath = backup.path;
  }

  /// 选要导入的备份文件（取目录里最新的一份）。
  ///
  /// **「最新」是靠文件名 `backup-YYYYMMDD-HHmmss.json` 的字典序成立的**
  /// （时间戳定长且随时间递增，所以路径倒序取第一个就是最新）。
  /// **文件名规则一变，这个「取最新」就会悄悄取错文件**——所以下面用
  /// [backupFileNamePattern] 断言文件名形状：规则变了当场红，而不是悄悄失效。
  Future<File?> _pickBackupFile() async {
    if (!await backupDirectory.exists()) return null;
    final List<FileSystemEntity> entries =
        await backupDirectory.list().toList();
    final List<File> files = entries
        .whereType<File>()
        .where((File file) => file.path.endsWith('.json'))
        .toList()
      ..sort((File a, File b) => b.path.compareTo(a.path));
    if (files.isEmpty) return null;
    final File newest = files.first;
    // 断言：文件名必须匹配 backup-YYYYMMDD-HHmmss.json ——「取最新」依赖这个形状。
    assert(
      backupFileNamePattern.hasMatch(p.basename(newest.path)),
      '备份文件名必须匹配 backup-YYYYMMDD-HHmmss.json（「取最新」依赖这个形状）',
    );
    return newest;
  }
}
