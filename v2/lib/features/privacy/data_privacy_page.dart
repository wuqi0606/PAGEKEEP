import 'package:material_ui/material_ui.dart';
import 'package:bookmarkhub_android/ui/theme/app_theme.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/widgets/cmp.dart';
import 'package:bookmarkhub_android/features/privacy/privacy_strings.dart';
import 'package:bookmarkhub_android/domain/backup/backup_models.dart';
import 'package:bookmarkhub_android/domain/backup/data_privacy_controller.dart';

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
        dataFileSize.replaceAll('{bytes}', '${result.bytes}'),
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
        title: const Text(btnImportBackup),
        content: const Text(dataImportMergeNote),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(btnCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(btnStartImport),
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
    final CmpPalette p = cmpPaletteOf(context);
    return Scaffold(
      appBar: AppBar(title: const Text(navDataPrivacy)),
      body: CmpPageBody(
        maxWidth: 760,
        child: ListView(
          children: <Widget>[
            const CmpSectionLabel(dataOverview),
            CmpSurface(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s2, vertical: AppSpacing.s4),
              child: Row(
                children: <Widget>[
                  _statCell(dataStatItems, _stats!.items),
                  _statCell(dataStatTags, _stats!.tags),
                  _statCell(dataStatCollections, _stats!.collections),
                  _statCell(dataStatRecycle, _stats!.trash),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s3),
            const CmpBanner(message: dataPrivacyBody, tone: CmpTone.info),
            const SizedBox(height: AppSpacing.s4),
            Wrap(
              spacing: AppSpacing.s3,
              runSpacing: AppSpacing.s2,
              children: <Widget>[
                FilledButton.icon(
                  onPressed:
                      _stats!.items == 0 || _exporting ? null : _export,
                  icon: const Icon(Icons.file_download_outlined, size: 18),
                  label: Text(_exporting ? exportRunning : btnExportData),
                ),
                OutlinedButton.icon(
                  onPressed: _importing ? null : _import,
                  icon: const Icon(Icons.file_upload_outlined, size: 18),
                  label: const Text(btnImportBackup),
                ),
              ],
            ),
            if (_stats!.items == 0)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.s3),
                child: Text(
                  exportEmpty,
                  style: TextStyle(fontSize: AppTextSize.bodySm, color: p.muted),
                ),
              ),
            if (_exportError != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.s3),
                child: CmpBanner(
                  message: failExport(_exportError!),
                  tone: CmpTone.danger,
                ),
              ),
            if (_importMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.s3),
                child: CmpBanner(
                  message: _importMessage!,
                  tone: CmpTone.danger,
                ),
              ),
            if (_importSummary != null) ...<Widget>[
              const SizedBox(height: AppSpacing.s3),
              CmpSurface(
                padding: const EdgeInsets.all(AppSpacing.s4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      importResultSummary(
                        added: _importSummary!.added,
                        skipped: _importSummary!.skipped,
                      ),
                      style: TextStyle(
                        fontSize: AppTextSize.body,
                        fontWeight: FontWeight.w600,
                        color: p.text,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s2),
                    Text(
                      importReloginNote,
                      style: TextStyle(
                        fontSize: AppTextSize.bodySm,
                        color: p.muted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s1),
                    TextButton(
                      onPressed: widget.onRelogin,
                      child: const Text(btnRelogin),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statCell(String label, int value) => Expanded(
        child: CmpStatBlock(label: label, value: formatStat(value)),
      );
}
