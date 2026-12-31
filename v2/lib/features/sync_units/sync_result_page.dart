import 'package:flutter/services.dart';
import 'package:fluent_ui/fluent_ui.dart';

import 'package:bookmarkhub_android/domain/sync/sync_result_models.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_result_strings.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_common.dart';

// ── 同步结果页 ─────────────────────────────────────────────────────

class SyncResultPage extends StatefulWidget {
  const SyncResultPage({
    super.key,
    required this.result,
    this.onGoInbox,
    this.onClose,
    this.onRetryFailed,
    this.onRetryOne,
    this.onContinueSync,
    this.onCopyFailures,
  });

  final SyncBatchResult result;
  final VoidCallback? onGoInbox;
  final VoidCallback? onClose;
  final VoidCallback? onRetryFailed;
  final void Function(SyncFailure failure)? onRetryOne;
  final VoidCallback? onContinueSync;
  final Future<void> Function(String text)? onCopyFailures;

  @override
  State<SyncResultPage> createState() => _SyncResultPageState();
}

class _SyncResultPageState extends State<SyncResultPage> {
  bool _expanded = false;

  SyncBatchResult get _result => widget.result;

  Future<void> _copyFailures() async {
    final String text = _result.failures
        .map(
          (SyncFailure failure) => resultFailureRow(
            failure.platform,
            failure.itemId,
            failure.kind.message(failure.platform),
          ),
        )
        .join('\n');
    if (widget.onCopyFailures != null) {
      await widget.onCopyFailures!(text);
    } else {
      await Clipboard.setData(ClipboardData(text: text));
    }
    if (!mounted) return;
    showV2Toast(context, toastFailuresCopied(_result.failures.length));
  }

  @override
  Widget build(BuildContext context) {
    final SyncOutcomeTier tier = _result.tier;
    final List<Widget> children = <Widget>[
      _buildBanner(context, tier),
      const SizedBox(height: AppSpacing.s4),
      _buildNumbers(context),
      if (tier == SyncOutcomeTier.partial ||
          (tier == SyncOutcomeTier.truncated && _result.failed > 0))
        _buildFailureDetails(context),
      const SizedBox(height: AppSpacing.s4),
      _buildActions(context, tier),
    ];
    final V2Palette p = V2Palette.of(context);
    return ensureFluentTheme(
      context,
      V2Scaffold(
        backgroundColor: p.bg,
        appBar: V2AppBar(
          backgroundColor: p.bg,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          title: const Text(syncResultTitle),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: children,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBanner(BuildContext context, SyncOutcomeTier tier) {
    final V2Palette p = V2Palette.of(context);
    final (String title, Color background, Color foreground) = switch (tier) {
      SyncOutcomeTier.failed => (
        _result.wholeRunFailed
            ? _result.runFailure.message('B站')
            : failReasonRetryLater('B站'),
        p.dangerSoft,
        p.danger,
      ),
      SyncOutcomeTier.truncated => (
        failTruncated(_result.totalCount, _result.syncedCount),
        p.warningSoft,
        p.warning,
      ),
      SyncOutcomeTier.partial => (
        failPartial(_result.failed),
        p.warningSoft,
        p.warning,
      ),
      SyncOutcomeTier.success => (
        _result.isEmpty ? resultSyncEmpty : resultSyncTitle,
        p.successSoft,
        p.success,
      ),
    };
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: foreground.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: TextStyle(
              color: foreground,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (tier == SyncOutcomeTier.partial)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                failPartialResult(_result.failed),
                style: TextStyle(color: foreground),
              ),
            ),
          if (tier == SyncOutcomeTier.success && _result.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(resultEmptyHint, style: TextStyle(color: foreground)),
            ),
          if (tier == SyncOutcomeTier.truncated) ...<Widget>[
            const SizedBox(height: AppSpacing.s2),
            Text(
              resultTruncatedFolders(_result.missingFolders),
              style: TextStyle(color: foreground),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Button(
                onPressed: widget.onContinueSync,
                child: const Text(btnContinueSync),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNumbers(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    Widget cell(String label, int value, {V2Tone? tone}) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s2),
        decoration: BoxDecoration(
          color: tone == null ? Colors.transparent : v2ToneColors(p, tone).bg,
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        child: V2StatBlock(label: label, value: '$value', tone: tone),
      ),
    );
    return V2Card(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: <Widget>[
          cell('新增', _result.added),
          cell('更新', _result.updated),
          cell('跳过重复', _result.skipped),
          cell(
            '失败',
            _result.failed,
            tone: _result.failed > 0 ? V2Tone.danger : null,
          ),
        ],
      ),
    );
  }

  Widget _buildFailureDetails(BuildContext context) {
    final List<SyncFailure> failures = _result.failures;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const V2Divider(height: 24),
        if (!_expanded)
          Button(
            onPressed: () => setState(() => _expanded = true),
            child: Text(resultDetailsSummary(failures.length)),
          )
        else ...<Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text(resultDetailsSummary(failures.length))),
              Button(
                onPressed: _copyFailures,
                child: const Text(btnCopyFailures),
              ),
            ],
          ),
          for (final SyncFailure failure in failures.take(200))
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                resultFailureRow(
                  failure.platform,
                  failure.itemId,
                  failure.kind.message(failure.platform),
                ),
              ),
              trailing: failure.kind.retryable
                  ? Button(
                      onPressed: () => widget.onRetryOne?.call(failure),
                      child: const Text(btnRetry),
                    )
                  : null,
            ),
          if (failures.length > 200)
            Text(resultFailureMore(failures.length - 200)),
        ],
      ],
    );
  }

  Widget _buildActions(BuildContext context, SyncOutcomeTier tier) {
    final List<Widget> actions = <Widget>[];
    if (tier == SyncOutcomeTier.failed) {
      final SyncFailureKind kind = _result.wholeRunFailed
          ? _result.runFailure
          : SyncFailureKind.retryLater;
      if (kind == SyncFailureKind.login) {
        actions.add(
          FilledButton(
            onPressed: widget.onRetryFailed,
            child: const Text(btnRelogin),
          ),
        );
      } else if (kind != SyncFailureKind.rateLimit) {
        actions.add(
          FilledButton(
            onPressed: widget.onRetryFailed,
            child: const Text(btnRetryFailed),
          ),
        );
      }
    }
    if (tier == SyncOutcomeTier.partial) {
      actions.add(
        FilledButton(
          onPressed: widget.onRetryFailed,
          child: const Text(btnRetryFailed),
        ),
      );
    }
    actions.add(
      OutlinedButton(
        onPressed: widget.onGoInbox,
        child: const Text(btnGoInbox),
      ),
    );
    actions.add(Button(onPressed: widget.onClose, child: const Text(btnClose)));
    return Wrap(
      spacing: AppSpacing.s2,
      runSpacing: AppSpacing.s2,
      children: actions,
    );
  }
}
