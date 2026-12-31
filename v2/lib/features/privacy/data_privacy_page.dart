import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_common.dart';
import 'package:bookmarkhub_android/features/privacy/privacy_strings.dart';
import 'package:bookmarkhub_android/domain/backup/backup_models.dart';
import 'package:bookmarkhub_android/domain/backup/data_privacy_controller.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_icons.dart';

// ── 数据与隐私页 ───────────────────────────────────────────────────

class DataPrivacyPage extends StatefulWidget {
  const DataPrivacyPage({super.key, required this.controller, this.onRelogin});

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
      showV2Toast(context, messages.join('\n'));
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
      builder: (BuildContext context) => ContentDialog(
        title: const Text(btnImportBackup),
        content: const Text(dataImportMergeNote),
        actions: <Widget>[
          Button(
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
      return const V2Scaffold(body: Center(child: ProgressRing()));
    }
    final V2Palette p = V2Palette.of(context);
    return ensureFluentTheme(
      context,
      V2Scaffold(
        backgroundColor: p.bg,
        appBar: V2AppBar(
          backgroundColor: p.bg,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          title: const Text(navDataPrivacy),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: <Widget>[
                const V2SectionLabel(dataOverview),
                V2SectionCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: AppSpacing.s4,
                  ),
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
                const V2Banner(message: dataPrivacyBody, tone: V2Tone.info),
                const SizedBox(height: AppSpacing.s4),
                Wrap(
                  spacing: AppSpacing.s3,
                  runSpacing: AppSpacing.s2,
                  children: <Widget>[
                    FilledButton(
                      style: v2ButtonStyle(
                        background: p.primary,
                        foreground: Colors.white,
                      ),
                      onPressed: _stats!.items == 0 || _exporting
                          ? null
                          : _export,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const Icon(V2Icons.download, size: 18),
                          const SizedBox(width: 6),
                          Text(_exporting ? exportRunning : btnExportData),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      onPressed: _importing ? null : _import,
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(V2Icons.upload, size: 18),
                          SizedBox(width: 6),
                          Text(btnImportBackup),
                        ],
                      ),
                    ),
                  ],
                ),
                if (_stats!.items == 0)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.s3),
                    child: Text(
                      exportEmpty,
                      style: TextStyle(
                        fontSize: AppTextSize.bodySm,
                        color: p.muted,
                      ),
                    ),
                  ),
                if (_exportError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.s3),
                    child: V2Banner(
                      message: failExport(_exportError!),
                      tone: V2Tone.danger,
                    ),
                  ),
                if (_importMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.s3),
                    child: V2Banner(
                      message: _importMessage!,
                      tone: V2Tone.danger,
                    ),
                  ),
                if (_importSummary != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.s3),
                  V2Card(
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
                        Button(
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
        ),
      ),
    );
  }

  Widget _statCell(String label, int value) => Expanded(
    child: V2StatBlock(label: label, value: formatStat(value)),
  );
}
