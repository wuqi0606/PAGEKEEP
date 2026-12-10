/// P-07 同步结果：同步完成/部分成功/无新增/失败/已取消的结果摘要与失败处置。
///
/// 状态（#35 P-07）：成功 / 部分失败（banner + 失败明细段 + 重试/重新登录）/
/// 空（本次没有新增）/ 截断（note 提示）。
/// 四数字全部来自引擎 [SyncRunResult] 汇总；「跳过重复」引擎 v0.1 无此计数，
/// 固定显示 0 并在 README 写明（不编数字，待数据层补计数后回填）。
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../sync/sync.dart';
import '../../ui/cmp_foundation.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/cmp_banner.dart';
import '../../ui/widgets/cmp_buttons.dart';
import '../../ui/widgets/cmp_dialog.dart';
import '../../ui/widgets/cmp_note.dart';
import '../../ui/widgets/cmp_result_block.dart';
import 'copy.dart';
import 'models.dart';
import 'platform_map.dart';

/// P-07 同步结果页。
class P07SyncResultPage extends StatelessWidget {
  /// 创建结果页。
  ///
  /// [onRetryFailure] 重试单条失败项；[onRetryFailedAll] 重试全部失败项；
  /// [onRelogin] 登录态失效时重新登录；[onViewDetails] 查看失败明细（P-08 筛选）。
  const P07SyncResultPage({
    super.key,
    required this.copy,
    required this.outcome,
    this.connectivity = true,
    this.onGoInbox,
    this.onClose,
    this.onRelogin,
    this.onRetryFailure,
    this.onRetryFailedAll,
    this.onViewDetails,
  });

  /// 文案源。
  final OnboardCopy copy;

  /// 汇总结果。
  final OnboardSyncOutcome outcome;

  /// 连通性（false = 离线：重试按钮置灰）。
  final bool connectivity;

  /// 去收藏箱。
  final VoidCallback? onGoInbox;

  /// 关闭结果页。
  final VoidCallback? onClose;

  /// 重新登录（有登录态失效失败时）。
  final VoidCallback? onRelogin;

  /// 单条重试。
  final void Function(OnboardFailureRow failure)? onRetryFailure;

  /// 重试全部失败项。
  final VoidCallback? onRetryFailedAll;

  /// 查看失败明细（P-08）。
  final VoidCallback? onViewDetails;

  @override
  Widget build(BuildContext context) {
    final bool offline = !connectivity;
    final bool hasFailure = outcome.failed > 0;
    final bool partial = outcome.partial;
    final bool cancelled = outcome.status == SyncJobStatus.cancelled;
    final bool noNew =
        outcome.status == SyncJobStatus.succeeded &&
        outcome.added == 0 &&
        outcome.updated == 0;

    final CmpResultTone tone;
    final String title;
    if (cancelled) {
      tone = CmpResultTone.info;
      title = outcome.added + outcome.updated > 0
          ? copy.text('status.partial')
          : copy.text('status.result_sync_empty');
    } else if (noNew) {
      tone = CmpResultTone.info;
      title = copy.text('status.result_sync_empty');
    } else if (partial) {
      tone = CmpResultTone.warn;
      title = copy.format('fail.partial.result', <String, String>{
        'n': '${outcome.failed}',
      });
    } else if (hasFailure) {
      tone = CmpResultTone.warn;
      title = copy.format('status.result_sync_failed', <String, String>{
        'n': '${outcome.failed}',
      });
    } else {
      tone = CmpResultTone.success;
      title = copy.text('status.result_sync_done');
    }

    final List<CmpFailureEntry> entries = <CmpFailureEntry>[
      for (final OnboardFailureRow failure in outcome.failures)
        CmpFailureEntry(
          title: copy.format('fail.detail_row', <String, String>{
            'platform': cmpPlatformOf(failure.platform).label,
            'itemId': failure.code,
            'reason': _reasonText(copy, failure),
          }),
          reasonText: _reasonText(copy, failure),
          retryLabel: failure.retryable && !offline
              ? copy.text('btn.retry_failed')
              : null,
          onRetry: failure.retryable && !offline
              ? () {
                  // S7（#58 走查 7.2）：点击即有「正在重试」反馈。
                  // {item} 用「平台 · 错误码」，与列表同一行的前两段一致
                  // （失败模型没有独立的条目标题字段，详见 #75 Thread）。
                  if (copy.has('toast.retrying')) {
                    CmpToast.show(
                      context,
                      copy.format('toast.retrying', <String, String>{
                        'item': _itemLabel(failure),
                      }),
                    );
                  }
                  onRetryFailure?.call(failure);
                }
              : null,
        ),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (hasFailure) ...<Widget>[
            CmpBanner(
              tone: CmpBannerTone.warn,
              message: copy.format('fail.partial', <String, String>{
                'n': '${outcome.failed}',
              }),
            ),
            const SizedBox(height: AppSpacing.s3),
          ],
          CmpResultBlock(
            tone: tone,
            title: title,
            lines: <String>[
              copy.format('status.result_sync_added', <String, String>{
                'n': '${outcome.added}',
              }),
              copy.format('status.result_sync_updated', <String, String>{
                'n': '${outcome.updated}',
              }),
              copy.format('status.result_sync_skipped', <String, String>{
                'n': '${outcome.skipped}',
              }),
              copy.format('status.result_sync_failed', <String, String>{
                'n': '${outcome.failed}',
              }),
            ],
          ),
          if (outcome.truncated) ...<Widget>[
            const SizedBox(height: AppSpacing.s3),
            CmpNote(
              text: copy.format('fail.truncated', <String, String>{
                'count': '${outcome.expectedTotal}',
                'n': '${outcome.added + outcome.updated}',
              }),
            ),
          ],
          if (hasFailure) ...<Widget>[
            const SizedBox(height: AppSpacing.s3),
            CmpFailureDetails(
              summaryLabel: copy.format(
                'fail.details_summary',
                <String, String>{'n': '${outcome.failed}'},
              ),
              entries: entries,
            ),
          ],
          const SizedBox(height: AppSpacing.s4),
          Wrap(
            spacing: AppSpacing.s2,
            runSpacing: AppSpacing.s2,
            children: <Widget>[
              CmpButton(
                label: copy.text('btn.go_inbox'),
                variant: CmpButtonVariant.primary,
                onPressed: onGoInbox,
              ),
              if (hasFailure && outcome.hasRetryable)
                CmpButton(
                  label: copy.text('btn.retry_failed'),
                  onPressed: offline ? null : onRetryFailedAll,
                ),
              if (outcome.anyAuthExpired)
                CmpButton(
                  label: copy.text('btn.relogin'),
                  onPressed: onRelogin,
                ),
              if (hasFailure)
                CmpButton(
                  label: copy.text('btn.view_details'),
                  variant: CmpButtonVariant.ghost,
                  onPressed: onViewDetails,
                ),
              CmpButton(
                label: copy.text('btn.copy_failures'),
                variant: CmpButtonVariant.ghost,
                onPressed: hasFailure
                    ? () => _copyFailures(context, copy, entries)
                    : null,
              ),
              CmpButton(
                label: copy.text('btn.close'),
                variant: CmpButtonVariant.ghost,
                onPressed: onClose,
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 单条重试 toast 里的 {item}：用「平台 · 错误码」标识该失败行。
  String _itemLabel(OnboardFailureRow failure) =>
      '${cmpPlatformOf(failure.platform).label} · ${failure.code}';

  String _reasonText(OnboardCopy copy, OnboardFailureRow failure) {
    switch (failure.category) {
      case SyncErrorCategory.network:
        return copy.text('fail.reason_timeout');
      case SyncErrorCategory.authExpired:
        return copy.text('fail.reason_auth');
      case SyncErrorCategory.permission:
        return copy.text('fail.reason_gone');
      case SyncErrorCategory.rateLimited:
      case SyncErrorCategory.parse:
      case SyncErrorCategory.unknown:
        // 引擎已给出可读说明（不含凭证），直接展示，不另造文案。
        return failure.message;
    }
  }

  void _copyFailures(
    BuildContext context,
    OnboardCopy copy,
    List<CmpFailureEntry> entries,
  ) {
    final String text = entries.map((CmpFailureEntry e) => e.title).join('\n');
    Clipboard.setData(ClipboardData(text: text));
    CmpToast.show(
      context,
      copy.format('toast.failures_copied', <String, String>{
        'n': '${entries.length}',
      }),
    );
  }
}
