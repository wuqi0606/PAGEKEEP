/// P-16 书签导入-选择来源、P-17 书签导入-预览与去重、P-18 书签导入-结果。
///
/// 依据 pages.csv P-16/P-17/P-18、docs 4.6（导入流程）与原型对应页：
/// - P-16：检测本机浏览器书签（桌面 Chrome/Edge）+ 手动选 HTML + 拖拽落点，
///   解析中给进度，解析失败给统一格式横幅与可重试入口；
/// - P-17：新增 / 重复 / 无效统计、文件夹勾选、层级过深折叠、四分支
///   （全部导入 / 部分重复 / 全部重复 / 内容变化）与入库；
/// - P-18：导入结果（新增 / 重复跳过 / 无效 / 失败）、失败明细与重试。
///
/// 页面不碰网络、不直接弹系统文件框：文件读取与选择经 [ImportSource] 注入，
/// 文案一律从 [ImportCopy] 取 key。
library;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:bookmark_hub/importers/bookmarks_importer.dart';
import 'package:bookmark_hub/ui/cmp_ui.dart';

import 'bookmark_source.dart';
import 'import_copy.dart';
import 'import_engine.dart';

/// P-16：选择书签来源并解析。
class P16ImportPage extends StatefulWidget {
  /// 创建选择来源页。
  const P16ImportPage({super.key, required this.deps, this.dropHover});

  /// 页面依赖。
  final ImportDeps deps;

  /// 桌面端拖拽悬停状态（宿主把系统拖拽事件写进来；测试可手动驱动）。
  final ValueListenable<bool>? dropHover;

  @override
  State<P16ImportPage> createState() => _P16ImportPageState();
}

class _P16ImportPageState extends State<P16ImportPage> {
  ImportCopy get _copy => widget.deps.copy;
  ImportDeps get _deps => widget.deps;

  bool _loading = true;
  List<BookmarkSourceCandidate> _candidates = const <BookmarkSourceCandidate>[];
  BookmarkSourceCandidate? _selected;
  BookmarkFilePayload? _file;
  bool _parsing = false;
  bool _failed = false;
  List<BookmarkIssue> _failureIssues = const <BookmarkIssue>[];

  @override
  void initState() {
    super.initState();
    _loadDetection();
  }

  Future<void> _loadDetection() async {
    List<BookmarkSourceCandidate> candidates;
    try {
      candidates = await _deps.source.detect();
    } on Exception {
      candidates = const <BookmarkSourceCandidate>[];
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _candidates = candidates;
      _loading = false;
    });
  }

  void _selectCandidate(BookmarkSourceCandidate candidate) {
    setState(() {
      _selected = candidate;
      _file = null;
    });
  }

  Future<void> _pickFile() async {
    BookmarkFilePayload? payload;
    try {
      payload = await _deps.source.pickFile();
    } on Exception {
      payload = null;
    }
    if (payload == null || !mounted) {
      return;
    }
    setState(() {
      _file = payload;
      _selected = null;
    });
    await _parse(payload.content);
  }

  Future<void> _onDropPath(String path) async {
    if (_parsing) {
      return;
    }
    try {
      final BookmarkFilePayload payload = await _deps.source.readPath(path);
      if (!mounted) {
        return;
      }
      setState(() {
        _file = payload;
        _selected = null;
      });
      await _parse(payload.content);
    } on Exception catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _failed = true;
        _failureIssues = <BookmarkIssue>[BookmarkIssue(e.toString())];
      });
    }
  }

  Future<void> _parseSelection() async {
    final BookmarkSourceCandidate? candidate = _selected;
    if (candidate == null || _parsing) {
      return;
    }
    setState(() {
      _parsing = true;
      _failed = false;
      _failureIssues = const <BookmarkIssue>[];
    });
    try {
      final List<BookmarkEntry> entries = <BookmarkEntry>[];
      final List<BookmarkIssue> issues = <BookmarkIssue>[];
      int duplicates = 0;
      int folders = 0;
      BookmarkFormat? format;
      for (final String path in candidate.files) {
        final BookmarkFilePayload payload = await _deps.source.readPath(path);
        final BookmarkParseResult result = _deps.parseContent(payload.content);
        entries.addAll(result.entries);
        issues.addAll(result.issues);
        duplicates += result.duplicateCount;
        folders += result.folderCount;
        format ??= result.format;
      }
      if (!mounted) {
        return;
      }
      _handleParsed(
        BookmarkParseResult(
          format: format ?? BookmarkFormat.chromiumJson,
          entries: entries,
          issues: issues,
          duplicateCount: duplicates,
          folderCount: folders,
        ),
      );
    } on Object catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _parsing = false;
        _failed = true;
        _failureIssues = <BookmarkIssue>[BookmarkIssue(e.toString())];
      });
    }
  }

  Future<void> _parse(String content) async {
    if (!mounted) {
      return;
    }
    setState(() {
      _parsing = true;
      _failed = false;
      _failureIssues = const <BookmarkIssue>[];
    });
    try {
      final BookmarkParseResult result = _deps.parseContent(content);
      if (!mounted) {
        return;
      }
      _handleParsed(result);
    } on FormatException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _parsing = false;
        _failed = true;
        _failureIssues = <BookmarkIssue>[BookmarkIssue(e.message)];
      });
    } on Object catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _parsing = false;
        _failed = true;
        _failureIssues = <BookmarkIssue>[BookmarkIssue(e.toString())];
      });
    }
  }

  /// 解析成功后的统一处理：空结果按格式不符，否则进入 P-17。
  void _handleParsed(BookmarkParseResult result) {
    if (result.entries.isEmpty) {
      setState(() {
        _parsing = false;
        _failed = true;
        _failureIssues = result.issues;
      });
      return;
    }
    setState(() => _parsing = false);
    if (_deps.onPreviewReady != null) {
      _deps.onPreviewReady!(result);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => Scaffold(
          body: SafeArea(
            child: P17PreviewPage(deps: _deps, parsed: result),
          ),
        ),
      ),
    );
  }

  void _clearFailure() {
    setState(() {
      _failed = false;
      _failureIssues = const <BookmarkIssue>[];
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final bool hasSelection = _selected != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (_failed)
          _FailedState(
            copy: _copy,
            issues: _failureIssues,
            onRepick: _clearFailure,
          )
        else ...<Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const SizedBox(height: AppSpacing.s4),
                if (_candidates.isEmpty)
                  CmpEmptyState(
                    title: _copy.text('empty.bookmarks.title'),
                    description: _copy.text('empty.bookmarks.desc'),
                    actionLabel: _copy.text('guide.bookmark_source_file'),
                    onAction: _pickFile,
                  )
                else ...<Widget>[
                  for (final BookmarkSourceCandidate candidate in _candidates)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.s2),
                      child: _BrowserSourceCard(
                        copy: _copy,
                        candidate: candidate,
                        selected: _selected == candidate,
                        onTap: () => _selectCandidate(candidate),
                      ),
                    ),
                  _FilePickCard(
                    copy: _copy,
                    fileName: _file?.path,
                    onTap: _pickFile,
                  ),
                ],
                const SizedBox(height: AppSpacing.s3),
                BookmarkDropZone(
                  hint: _copy.text('guide.bookmark_file_hint'),
                  actionLabel: _copy.text('guide.bookmark_source_file'),
                  onPick: _pickFile,
                  onDropPath: _onDropPath,
                  externalHover: widget.dropHover,
                ),
                const SizedBox(height: AppSpacing.s3),
                CmpNote(text: _copy.text('guide.bookmark_firefox')),
                const SizedBox(height: AppSpacing.s4),
                if (_parsing) ...<Widget>[
                  const LinearProgressIndicator(
                    key: ValueKey<String>('import-parsing'),
                  ),
                  const SizedBox(height: AppSpacing.s2),
                ],
                Row(
                  children: <Widget>[
                    CmpButton(
                      label: _copy.text('btn.parse_bookmarks'),
                      variant: CmpButtonVariant.primary,
                      onPressed: hasSelection && !_parsing
                          ? _parseSelection
                          : null,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s4),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// 解析失败态：统一格式横幅 + 失败明细 + 重新选择。
class _FailedState extends StatelessWidget {
  const _FailedState({
    required this.copy,
    required this.issues,
    required this.onRepick,
  });

  final ImportCopy copy;
  final List<BookmarkIssue> issues;
  final VoidCallback onRepick;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          CmpBanner(
            tone: CmpBannerTone.error,
            message: copy.text('fail.bookmark_format'),
          ),
          if (issues.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.s2),
            CmpFailureDetails(
              summaryLabel: copy.text('fail.details_summary', <String, Object?>{
                'n': issues.length,
              }),
              entries: <CmpFailureEntry>[
                for (final BookmarkIssue issue in issues.take(20))
                  CmpFailureEntry(
                    title: issue.location ?? issue.message,
                    reasonText: issue.location == null ? '' : issue.message,
                  ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.s3),
          CmpButton(
            label: copy.text('btn.repick_file'),
            variant: CmpButtonVariant.primary,
            onPressed: onRepick,
          ),
        ],
      ),
    );
  }
}

/// 检测到的浏览器书签卡（选中时描边高亮）。
class _BrowserSourceCard extends StatelessWidget {
  const _BrowserSourceCard({
    required this.copy,
    required this.candidate,
    required this.selected,
    required this.onTap,
  });

  final ImportCopy copy;
  final BookmarkSourceCandidate candidate;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    return Semantics(
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.xl),
            border: Border.all(
              color: selected ? palette.primary : Colors.transparent,
              width: 2,
            ),
          ),
          child: CmpSourceCard(
            platform: CmpPlatform.browser,
            title: copy.text(candidate.titleKey),
            statusText: copy.text('status.importable'),
            status: CmpSourceCardStatus.connected,
            subtitle: copy.text('guide.bookmark_detected', <String, Object?>{
              'n': candidate.files.length,
              'count': candidate.folderCount,
            }),
            onOpen: onTap,
          ),
        ),
      ),
    );
  }
}

/// 手动选择 HTML 文件卡。
class _FilePickCard extends StatelessWidget {
  const _FilePickCard({
    required this.copy,
    required this.fileName,
    required this.onTap,
  });

  final ImportCopy copy;
  final String? fileName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    return Semantics(
      button: true,
      label: copy.text('guide.bookmark_source_file'),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.s3),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(AppRadius.xl),
            border: Border.all(color: palette.line),
          ),
          child: Row(
            children: <Widget>[
              Text(
                copy.text('guide.bookmark_source_file'),
                style: TextStyle(
                  fontSize: AppTextSize.body,
                  fontWeight: FontWeight.w600,
                  color: palette.text,
                ),
              ),
              const SizedBox(width: AppSpacing.s2),
              Expanded(
                child: Text(
                  fileName ?? copy.text('guide.bookmark_file_hint'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTextSize.sm,
                    color: palette.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 拖拽落点：接收文件路径（宿主把系统拖拽事件转成路径写入）。
class BookmarkDropZone extends StatefulWidget {
  /// 创建拖拽区。
  const BookmarkDropZone({
    super.key,
    required this.hint,
    required this.actionLabel,
    required this.onPick,
    required this.onDropPath,
    this.externalHover,
  });

  /// 提示文字（“也可以手动选择…”）。
  final String hint;

  /// 选择文件按钮文字。
  final String actionLabel;

  /// 点按钮选文件。
  final VoidCallback onPick;

  /// 收到路径后读取并解析。
  final void Function(String path) onDropPath;

  /// 宿主注入的系统拖拽悬停状态。
  final ValueListenable<bool>? externalHover;

  @override
  State<BookmarkDropZone> createState() => _BookmarkDropZoneState();
}

class _BookmarkDropZoneState extends State<BookmarkDropZone> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    return ValueListenableBuilder<bool>(
      valueListenable: widget.externalHover ?? _NeverTrue.instance,
      builder: (BuildContext context, bool external, Widget? _) {
        final bool active = _hover || external;
        return DragTarget<String>(
          onWillAcceptWithDetails: (_) {
            setState(() => _hover = true);
            return true;
          },
          onLeave: (_) => setState(() => _hover = false),
          onAcceptWithDetails: (DragTargetDetails<String> details) {
            setState(() => _hover = false);
            widget.onDropPath(details.data);
          },
          builder:
              (
                BuildContext context,
                List<String?> candidateData,
                List<dynamic> rejectedData,
              ) {
                return Semantics(
                  container: true,
                  label: widget.hint,
                  child: Container(
                    key: const ValueKey<String>('import-drop-zone'),
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.s5),
                    decoration: BoxDecoration(
                      color: active ? palette.primarySoft : palette.surface2,
                      borderRadius: BorderRadius.circular(AppRadius.xl),
                      border: Border.all(
                        color: active ? palette.primary : palette.line,
                        width: active ? 2 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          widget.hint,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: AppTextSize.bodySm,
                            color: active ? palette.primary : palette.muted,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s2),
                        CmpButton(
                          label: widget.actionLabel,
                          variant: CmpButtonVariant.ghost,
                          onPressed: widget.onPick,
                        ),
                        if (active)
                          Container(
                            key: const ValueKey<String>(
                              'import-drop-highlight',
                            ),
                            margin: const EdgeInsets.only(top: AppSpacing.s2),
                            width: double.infinity,
                            height: 2,
                            color: palette.primary,
                          ),
                      ],
                    ),
                  ),
                );
              },
        );
      },
    );
  }
}

/// 永远为 false 的监听（未接系统拖拽时的占位，避免拆 widget 树）。
class _NeverTrue extends ValueNotifier<bool> {
  _NeverTrue() : super(false);

  /// 共享实例（只读，不释放）。
  static final _NeverTrue instance = _NeverTrue();
}

/// P-17：解析结果预览、去重分支与导入。
class P17PreviewPage extends StatefulWidget {
  /// 创建预览页。
  const P17PreviewPage({super.key, required this.deps, required this.parsed});

  /// 页面依赖。
  final ImportDeps deps;

  /// 解析结果（P-16 传入）。
  final BookmarkParseResult parsed;

  @override
  State<P17PreviewPage> createState() => _P17PreviewPageState();
}

class _P17PreviewPageState extends State<P17PreviewPage> {
  ImportCopy get _copy => widget.deps.copy;

  bool _loading = true;
  ImportPlan? _plan;
  bool _importing = false;
  bool _allSelected = true;
  final Set<String> _selectedFolders = <String>{};

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    final ImportPlan plan = await planImport(
      entries: widget.parsed.entries,
      issues: widget.parsed.issues,
      items: widget.deps.graph.items,
      inFileDuplicates: widget.parsed.duplicateCount,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _plan = plan;
      _loading = false;
      _allSelected = true;
      _selectedFolders
        ..clear()
        ..addAll(plan.folders.map((ImportFolderGroup g) => g.id));
    });
  }

  bool _isFolderSelected(String id) =>
      _allSelected || _selectedFolders.contains(id);

  int get _selectedImportable {
    final ImportPlan? plan = _plan;
    if (plan == null) {
      return 0;
    }
    if (_allSelected) {
      return plan.addCount;
    }
    return plan.selectedImportable(_selectedFolders);
  }

  void _toggleFolder(String id, bool selected) {
    setState(() {
      _allSelected = false;
      if (selected) {
        _selectedFolders.add(id);
      } else {
        _selectedFolders.remove(id);
      }
    });
  }

  Future<void> _startImport() async {
    final ImportPlan? plan = _plan;
    if (plan == null || _importing) {
      return;
    }
    setState(() => _importing = true);
    final DateTime importedAt = DateTime.now().toUtc();
    final String batchId = widget.deps.batchId ?? newImportBatchId(importedAt);
    final ImportOutcome outcome = await runImport(
      plan: plan,
      items: widget.deps.graph.items,
      batchId: batchId,
      importedAt: importedAt,
      selectedFolderIds: _allSelected ? null : Set<String>.of(_selectedFolders),
    );
    if (!mounted) {
      return;
    }
    setState(() => _importing = false);
    if (widget.deps.onResultReady != null) {
      widget.deps.onResultReady!(outcome);
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => Scaffold(
          body: SafeArea(
            child: P18ResultPage(deps: widget.deps, outcome: outcome),
          ),
        ),
      ),
    );
  }

  void _cancel() {
    if (widget.deps.onCancel != null) {
      widget.deps.onCancel!();
      return;
    }
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final ImportPlan plan = _plan!;
    final bool emptyBranch =
        plan.mode == ImportPreviewMode.allDuplicate ||
        plan.mode == ImportPreviewMode.contentUpdate;
    if (emptyBranch) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.s6),
        child: CmpEmptyState(
          title: _copy.text('empty.dupes.title'),
          description: _copy.text('empty.dupes.desc'),
          actionLabel: _copy.text('btn.back'),
          onAction: _cancel,
        ),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              CmpStatBlock(
                valueText: '${plan.addCount}',
                labelText: _copy.text('filter.stat_added'),
                tone: CmpResultTone.success,
              ),
              const SizedBox(width: AppSpacing.s6),
              CmpStatBlock(
                valueText: '${plan.duplicateCount}',
                labelText: _copy.text('filter.stat_dupes'),
              ),
              const SizedBox(width: AppSpacing.s6),
              CmpStatBlock(
                valueText: '${plan.invalidCount}',
                labelText: _copy.text('filter.stat_invalid'),
                tone: plan.invalidCount > 0
                    ? CmpResultTone.warn
                    : CmpResultTone.info,
              ),
            ],
          ),
          if (plan.invalidCount > 0) ...<Widget>[
            const SizedBox(height: AppSpacing.s3),
            CmpBanner(
              tone: CmpBannerTone.warn,
              message: _copy.text('fail.bookmark_invalid', <String, Object?>{
                'n': plan.invalidCount,
              }),
            ),
          ],
          if (plan.folders.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.s4),
            _FolderChecks(
              copy: _copy,
              allSelected: _allSelected,
              folders: plan.folders,
              isSelected: _isFolderSelected,
              onToggleFolder: _toggleFolder,
            ),
          ],
          const SizedBox(height: AppSpacing.s3),
          CmpNote(text: _copy.text('guide.bookmark_folder')),
          const SizedBox(height: AppSpacing.s4),
          if (_importing) ...<Widget>[
            const LinearProgressIndicator(
              key: ValueKey<String>('import-progress'),
            ),
            const SizedBox(height: AppSpacing.s2),
          ],
          Row(
            children: <Widget>[
              CmpButton(
                label: plan.invalidCount > 0
                    ? _copy.text('btn.import_continue')
                    : _copy.text('btn.import_n', <String, Object?>{
                        'n': _selectedImportable,
                      }),
                variant: CmpButtonVariant.primary,
                onPressed: _importing || _selectedImportable == 0
                    ? null
                    : _startImport,
              ),
              const SizedBox(width: AppSpacing.s3),
              CmpButton(
                label: _copy.text('btn.cancel'),
                variant: CmpButtonVariant.ghost,
                onPressed: _importing ? null : _cancel,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 文件夹勾选列表：超过 10 层折叠并提示。
class _FolderChecks extends StatelessWidget {
  const _FolderChecks({
    required this.copy,
    required this.allSelected,
    required this.folders,
    required this.isSelected,
    required this.onToggleFolder,
  });

  static const int _maxDepth = 10;

  final ImportCopy copy;
  final bool allSelected;
  final List<ImportFolderGroup> folders;
  final bool Function(String id) isSelected;
  final void Function(String id, bool selected) onToggleFolder;

  @override
  Widget build(BuildContext context) {
    final List<ImportFolderGroup> visible = <ImportFolderGroup>[
      for (final ImportFolderGroup group in folders)
        if (group.depth <= _maxDepth) group,
    ];
    final bool folded = visible.length < folders.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final ImportFolderGroup group in visible)
          Padding(
            padding: EdgeInsets.only(
              left: ((group.depth - 1).clamp(0, _maxDepth) * AppSpacing.s4)
                  .toDouble(),
            ),
            child: CmpCheckRow(
              label: copy.text('filter.folder_row', <String, Object?>{
                'label': group.label,
                'n': group.importable,
              }),
              checked: allSelected || isSelected(group.id),
              onChanged: (bool checked) => onToggleFolder(group.id, checked),
            ),
          ),
        if (folded) ...<Widget>[
          const SizedBox(height: AppSpacing.s2),
          CmpNote(text: copy.text('guide.folder_deep')),
        ],
      ],
    );
  }
}

/// P-18：导入结果。
class P18ResultPage extends StatelessWidget {
  /// 创建结果页。
  const P18ResultPage({super.key, required this.deps, required this.outcome});

  /// 页面依赖。
  final ImportDeps deps;

  /// 导入结果。
  final ImportOutcome outcome;

  ImportCopy get _copy => deps.copy;

  bool get _partial => outcome.hasFailures;

  @override
  Widget build(BuildContext context) {
    final CmpResultTone tone = _partial
        ? CmpResultTone.warn
        : outcome.added > 0
        ? CmpResultTone.success
        : CmpResultTone.info;
    final String title = _partial
        ? _copy.text('status.result_bookmark_partial')
        : outcome.added > 0
        ? _copy.text('status.result_bookmark_done')
        : _copy.text('status.result_bookmark_empty');
    final List<String> lines = <String>[
      if (outcome.added > 0)
        _copy.text('status.result_sync_added', <String, Object?>{
          'n': outcome.added,
        }),
      if (outcome.skipped > 0)
        _copy.text('status.result_bookmark_skipped', <String, Object?>{
          'n': outcome.skipped,
        }),
      if (outcome.invalid > 0)
        _copy.text('status.result_bookmark_invalid', <String, Object?>{
          'n': outcome.invalid,
        }),
      if (_partial)
        _copy.text('status.result_bookmark_failed', <String, Object?>{
          'n': outcome.failed,
          'reason': outcome.failures.first.message,
        }),
      if (!_partial && outcome.added == 0 && outcome.failures.isEmpty)
        _copy.text('empty.bookmark_all_exists'),
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          CmpResultBlock(tone: tone, title: title, lines: lines),
          if (_partial) ...<Widget>[
            const SizedBox(height: AppSpacing.s3),
            CmpFailureDetails(
              summaryLabel: _copy.text(
                'fail.details_summary',
                <String, Object?>{'n': outcome.failed},
              ),
              entries: <CmpFailureEntry>[
                for (final ImportFailure failure in outcome.failures.take(20))
                  CmpFailureEntry(
                    title: failure.entry.title,
                    reasonText: failure.message,
                  ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.s4),
          Row(
            children: <Widget>[
              if (_partial)
                CmpButton(
                  label: _copy.text('btn.retry_failed'),
                  variant: CmpButtonVariant.primary,
                  onPressed: deps.onRetryFailed == null
                      ? null
                      : () => deps.onRetryFailed!(outcome.failures),
                )
              else ...<Widget>[
                CmpButton(
                  label: outcome.added > 0
                      ? _copy.text('btn.view_bookmarks')
                      : _copy.text('btn.view_bookmarks_short'),
                  variant: CmpButtonVariant.primary,
                  onPressed: deps.onViewBookmarks,
                ),
                if (outcome.added > 0) ...<Widget>[
                  const SizedBox(width: AppSpacing.s3),
                  CmpButton(
                    label: _copy.text('btn.import_again'),
                    variant: CmpButtonVariant.ghost,
                    onPressed: deps.onImportAgain,
                  ),
                ],
              ],
            ],
          ),
        ],
      ),
    );
  }
}
