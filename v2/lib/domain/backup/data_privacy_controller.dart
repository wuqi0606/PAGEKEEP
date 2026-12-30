import 'package:bookmarkhub_android/domain/backup/backup_models.dart';

// ── 页面控制器（测试可注入）────────────────────────────────────────

abstract class DataPrivacyController {
  Future<LibraryStats> loadStats();

  Future<ExportResult> exportBackup();

  Future<ImportSummary> importBackup();
}
