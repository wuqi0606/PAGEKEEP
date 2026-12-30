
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

const String importOtherBackup = '导入失败：这不是本应用的备份文件';

const String importRolledBack = '导入没有完成，已撤回本次写入；你原来的数据没有变';

const String importReloginNote = '备份不含登录凭证，导入后需要重新登录才能同步';

// ── 导入校验的用户可见提示（逐字照 #169 §7.1 的 E6/E7/E9/E10）──────
//
// #252：带占位符的文案一律写成「常量（值逐字等于文案库登记文案，`{name}` 原样保留）
// + replaceAll 填充」。常量值本身不含 `$`，所以它是纯字面量、能直接与文案库逐字比对；
// 填充值仍在调用点算，显示结果与改前逐字相同。

/// `data.row_field_missing`：E6 条目缺必填字段。
const String dataRowFieldMissing = '第 {index} 条缺少「{field}」';

/// E6：条目缺必填字段。
String importItemMissing(int index, String field) => dataRowFieldMissing
    .replaceAll('{index}', '$index')
    .replaceAll('{field}', field);

/// `data.row_field_format_invalid`：E7 字段类型错。
const String dataRowFieldFormatInvalid = '第 {index} 条的「{field}」格式不对';

/// E7：字段类型错。
String importItemFormat(int index, String field) => dataRowFieldFormatInvalid
    .replaceAll('{index}', '$index')
    .replaceAll('{field}', field);

/// `data.backup_dup_item`：E9 文件内重复条目。
const String dataBackupDupItem = '备份里有重复条目（{id}）';

/// E9：文件内重复条目。
String importDuplicateItem(String id) =>
    dataBackupDupItem.replaceAll('{id}', id);

/// E10：集合关联里有找不到的条目。
const String importDanglingLink = '集合关联里有找不到的条目';

// ── 条目校验用的取值范围（照 docs/item.schema.json 的枚举）─────────

/// 条目必填字段（schema 的 `required` 列表，#169 §3.1 逐字对齐）。
const List<String> requiredItemFields = <String>[
  'id',
  'contentKey',
  'sourceType',
  'platform',
  'nativeId',
  'title',
  'url',
  'jumpUrl',
  'timeConfidence',
  'tags',
  'status',
  'favoriteState',
  'likeState',
  'importedAt',
  'lastSeenAt',
];

const Set<String> itemStatusValues = <String>{'available', 'gone'};

const Set<String> itemTimeConfidenceValues = <String>{
  'exact',
  'approx',
  'unknown',
};

const Set<String> itemSourceTypeValues = <String>{
  'favorite',
  'like',
  'bookmark',
};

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

/// `data.imported_unit_name`：集合重名时加「（导入）」后缀。
const String dataImportedUnitName = '{name}（导入）';

/// 导出失败的三种允许取值（#157 §3.6，不出现「未知错误」）。
const String exportFailNotWritable = '目录不可写，换个位置再试';

const String exportFailNoSpace = '磁盘空间不足';

const String exportFailInterrupted = '写入中断，请重试';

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

/// 备份文件名的形状：`backup-YYYYMMDD-HHmmss.json`。
///
/// 「取最新一份备份」这个行为**依赖这个名字的字典序**（时间戳定长且随时间递增），
/// 所以文件名规则一变就得当场发现，而不是悄悄取错文件。
final RegExp backupFileNamePattern = RegExp(r'^backup-\d{8}-\d{6}\.json$');
