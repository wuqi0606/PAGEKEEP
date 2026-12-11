import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

// ── 文案（逐字照 #154《通知设置与同步结果业务口径及文案》）────────

const String resultSyncTitle = '同步完成';
const String resultSyncEmpty = '本次没有新增';
const String resultEmptyHint = '平台侧收藏夹为空，或已有条目都是最新。';
const String btnGoInbox = '去收藏箱';
const String btnClose = '关闭';
const String btnRetryFailed = '重试失败项';
const String btnCopyFailures = '复制失败明细';
const String btnRelogin = '重新登录';
const String btnContinueSync = '继续同步';

String failPartial(int count) => '部分成功：有 $count 条没同步上';

String failPartialResult(int count) => '同步完成，但有 $count 条失败';

String resultDetailsSummary(int count) => '展开失败明细（$count 条）';

String resultFailureRow(String platform, String itemId, String reason) =>
    '$platform · $itemId · $reason';

String resultFailureMore(int count) => '还有 $count 条，可复制明细查看';

String failTruncated(int total, int synced) => '本次只同步了 $total 条中的 $synced 条';

String resultTruncatedFolders(List<String> folders) =>
    '还没同步的收藏夹：${folders.join('、')}';

String toastFailuresCopied(int count) => '已复制 $count 条失败明细';

String failReasonLogin(String platform) => '$platform 登录已过期，需要重新登录';

String failReasonNetwork(String platform) => '连不上$platform，检查网络后再试';

String failReasonLimit(String platform) => '$platform 暂时限制了访问，过 30 分钟再试';

String failReasonRetryLater(String platform) => '$platform 这次没成功，稍后再试';

// ── 结果模型 ───────────────────────────────────────────────────────

/// 失败原因四类（引 #138 判定信号）。
enum SyncFailureKind { login, network, rateLimit, retryLater }

extension SyncFailureKindInfo on SyncFailureKind {
  String message(String platform) {
    switch (this) {
      case SyncFailureKind.login:
        return failReasonLogin(platform);
      case SyncFailureKind.network:
        return failReasonNetwork(platform);
      case SyncFailureKind.rateLimit:
        return failReasonLimit(platform);
      case SyncFailureKind.retryLater:
        return failReasonRetryLater(platform);
    }
  }

  bool get retryable =>
      this == SyncFailureKind.login ||
      this == SyncFailureKind.network ||
      this == SyncFailureKind.retryLater;
}

class SyncFailure {
  const SyncFailure({
    required this.platform,
    required this.itemId,
    required this.kind,
  });

  final String platform;
  final String itemId;
  final SyncFailureKind kind;
}

/// 结果四档，判定有先后：失败 → 被截断 → 部分成功 → 成功。
enum SyncOutcomeTier { failed, truncated, partial, success }

class SyncBatchResult {
  const SyncBatchResult({
    required this.batchId,
    this.added = 0,
    this.updated = 0,
    this.skipped = 0,
    this.failed = 0,
    this.truncated = false,
    this.totalCount = 0,
    this.syncedCount = 0,
    this.failures = const <SyncFailure>[],
    this.missingFolders = const <String>[],
    this.wholeRunFailed = false,
    this.runFailure = SyncFailureKind.retryLater,
  });

  final String batchId;
  final int added;
  final int updated;
  final int skipped;
  final int failed;
  final bool truncated;
  final int totalCount;
  final int syncedCount;
  final List<SyncFailure> failures;
  final List<String> missingFolders;

  /// 整轮未能开始（登录失效 / 被限流 / 无网络）。
  final bool wholeRunFailed;
  final SyncFailureKind runFailure;

  int get changed => added + updated + skipped;

  SyncOutcomeTier get tier {
    if (wholeRunFailed || (changed == 0 && failed > 0)) {
      return SyncOutcomeTier.failed;
    }
    // 截断必须排在成功与部分成功前面：不齐的数据不能显示成绿色完成。
    if (truncated) return SyncOutcomeTier.truncated;
    if (failed > 0) return SyncOutcomeTier.partial;
    return SyncOutcomeTier.success;
  }

  bool get isEmpty => changed == 0 && failed == 0 && !truncated;
}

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
        .map((SyncFailure failure) => resultFailureRow(
              failure.platform,
              failure.itemId,
              failure.kind.message(failure.platform),
            ))
        .join('\n');
    if (widget.onCopyFailures != null) {
      await widget.onCopyFailures!(text);
    } else {
      await Clipboard.setData(ClipboardData(text: text));
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(toastFailuresCopied(_result.failures.length))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final SyncOutcomeTier tier = _result.tier;
    final List<Widget> children = <Widget>[
      _buildBanner(context, tier),
      const SizedBox(height: 16),
      _buildNumbers(context),
      if (tier == SyncOutcomeTier.partial ||
          (tier == SyncOutcomeTier.truncated && _result.failed > 0))
        _buildFailureDetails(context),
      const SizedBox(height: 16),
      _buildActions(context, tier),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('同步结果')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: children,
      ),
    );
  }

  Widget _buildBanner(BuildContext context, SyncOutcomeTier tier) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final (String title, Color background, Color foreground) = switch (tier) {
      SyncOutcomeTier.failed => (
          _result.wholeRunFailed
              ? _result.runFailure.message('B站')
              : failReasonRetryLater('B站'),
          scheme.errorContainer,
          scheme.onErrorContainer,
        ),
      SyncOutcomeTier.truncated => (
          failTruncated(_result.totalCount, _result.syncedCount),
          scheme.tertiaryContainer,
          scheme.onTertiaryContainer,
        ),
      SyncOutcomeTier.partial => (
          failPartial(_result.failed),
          scheme.tertiaryContainer,
          scheme.onTertiaryContainer,
        ),
      SyncOutcomeTier.success => (
          _result.isEmpty ? resultSyncEmpty : resultSyncTitle,
          scheme.secondaryContainer,
          scheme.onSecondaryContainer,
        ),
    };
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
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
              child: Text(
                resultEmptyHint,
                style: TextStyle(color: foreground),
              ),
            ),
          if (tier == SyncOutcomeTier.truncated) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              resultTruncatedFolders(_result.missingFolders),
              style: TextStyle(color: foreground),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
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
    Widget cell(String label, int value) => Expanded(
          child: Column(
            children: <Widget>[
              Text('$value',
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(label, style: const TextStyle(fontSize: 12)),
            ],
          ),
        );
    return Row(
      children: <Widget>[
        cell('新增', _result.added),
        cell('更新', _result.updated),
        cell('跳过重复', _result.skipped),
        cell('失败', _result.failed),
      ],
    );
  }

  Widget _buildFailureDetails(BuildContext context) {
    final List<SyncFailure> failures = _result.failures;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Divider(height: 24),
        if (!_expanded)
          TextButton(
            onPressed: () => setState(() => _expanded = true),
            child: Text(resultDetailsSummary(failures.length)),
          )
        else ...<Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text(resultDetailsSummary(failures.length))),
              TextButton(
                onPressed: _copyFailures,
                child: const Text(btnCopyFailures),
              ),
            ],
          ),
          for (final SyncFailure failure in failures.take(200))
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(resultFailureRow(
                failure.platform,
                failure.itemId,
                failure.kind.message(failure.platform),
              )),
              trailing: failure.kind.retryable
                  ? TextButton(
                      onPressed: () => widget.onRetryOne?.call(failure),
                      child: const Text('重试'),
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
        actions.add(FilledButton(
          onPressed: widget.onRetryFailed,
          child: const Text(btnRelogin),
        ));
      } else if (kind != SyncFailureKind.rateLimit) {
        actions.add(FilledButton(
          onPressed: widget.onRetryFailed,
          child: const Text(btnRetryFailed),
        ));
      }
    }
    if (tier == SyncOutcomeTier.partial) {
      actions.add(FilledButton(
        onPressed: widget.onRetryFailed,
        child: const Text(btnRetryFailed),
      ));
    }
    actions.add(OutlinedButton(
      onPressed: widget.onGoInbox,
      child: const Text(btnGoInbox),
    ));
    actions.add(TextButton(
      onPressed: widget.onClose,
      child: const Text(btnClose),
    ));
    return Wrap(spacing: 8, children: actions);
  }
}
