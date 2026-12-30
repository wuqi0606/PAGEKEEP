export 'package:bookmarkhub_android/domain/backup/backup_models.dart'
    show
        backupAppVersion,
        backupFileNamePattern,
        backupGenerator,
        backupSchemaVersion,
        dataBackupDupItem,
        dataImportedUnitName,
        dataRowFieldFormatInvalid,
        dataRowFieldMissing,
        exportFailInterrupted,
        exportFailNoSpace,
        exportFailNotWritable,
        importDanglingLink,
        importDuplicateItem,
        importItemFormat,
        importItemMissing,
        importOtherBackup,
        itemSourceTypeValues,
        itemStatusValues,
        itemTimeConfidenceValues,
        requiredItemFields;


// ── 文案（逐字照 #157《数据与隐私业务口径及文案》）────────────────

const String dataOverview = '数据概览';

const String dataStatItems = '条目';

const String dataStatTags = '标签';

const String dataStatCollections = '集合';

const String dataStatRecycle = '回收站';

const String btnExportData = '导出';

/// `btn.import_backup`：导入备份入口与确认框标题。
const String btnImportBackup = '导入备份';

/// `data.import_merge_note`：导入确认框正文（#241 收口，原为内联字面量）。
const String dataImportMergeNote = '导入只做合并，不会删除你现有的数据；开始前会自动生成一份导入前备份。';

/// `btn.cancel`：通用次按钮「取消」。
const String btnCancel = '取消';

/// `btn.start_import`：导入确认框主按钮。
const String btnStartImport = '开始导入';

/// `nav.data_privacy`：数据与隐私页标题。
const String navDataPrivacy = '数据与隐私';

const String dataPrivacyBody = '本机数据只存在这台设备；导出文件含你的收藏内容、标签与备注，请妥善保管。';

const String exportEmpty = '还没有可导出的条目';

const String exportRunning = '正在导出…';

const String exportPrivacyNote = '备份文件含你的收藏内容、标签与备注，请妥善保管';

const String btnRelogin = '重新登录';

const String importTooNew = '这个备份来自更新的版本，请先升级应用再导入';

const String importRolledBack = '导入没有完成，已撤回本次写入；你原来的数据没有变';

const String importReloginNote = '备份不含登录凭证，导入后需要重新登录才能同步';

/// `data.export_done`：导出完成。
const String dataExportDone = '已导出 {count} 条到 {path}';

String exportDone(int count, String path) =>
    dataExportDone.replaceAll('{count}', '$count').replaceAll('{path}', path);

/// `data.backup_excludes_trash`：回收站条目不入备份。
const String dataBackupExcludesTrash = '回收站里的 {count} 条不包含在备份里';

String exportRecycleNote(int count) =>
    dataBackupExcludesTrash.replaceAll('{count}', '$count');

/// `fail.export_reason`：导出失败原因前缀。
const String failExportReason = '导出失败：{reason}';

String failExport(String reason) =>
    failExportReason.replaceAll('{reason}', reason);

/// `fail.import_reason`：导入失败原因前缀。
const String failImportReason = '导入失败：{reason}';

String failImport(String reason) =>
    failImportReason.replaceAll('{reason}', reason);

/// `data.import_done`：导入完成汇总。
const String dataImportDone = '导入完成：新增 {added} 条，跳过 {skipped} 条';

String importResultSummary({required int added, required int skipped}) =>
    dataImportDone
        .replaceAll('{added}', '$added')
        .replaceAll('{skipped}', '$skipped');

/// `data.file_size`：导出完成提示里的文件大小。
const String dataFileSize = '文件大小：{bytes} 字节';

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
