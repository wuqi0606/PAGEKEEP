/// P-06 同步进度：展示抓取进度并允许中止。
///
/// 状态（#35 P-06）：进行中 / 限流（失败态，参数必须可见）/ 离线（中断）。
/// 进度条一律用不定进度（平台侧总数常不可预估，pages.csv 允许 value=null），
/// 进度标签里的条数来自真实页拉取计数，不假造百分比；完成后由外壳跳到 P-07。
library;

import 'package:material_ui/material_ui.dart';

import '../../ui/cmp_foundation.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/cmp_banner.dart';
import '../../ui/widgets/cmp_buttons.dart';
import '../../ui/widgets/cmp_item_ops.dart';
import '../../ui/widgets/cmp_note.dart';
import 'copy.dart';
import 'models.dart';
import 'platform_map.dart';
import 'sync_controller.dart';

/// P-06 同步进度页。
class P06SyncProgressPage extends StatefulWidget {
  /// 创建进度页。
  ///
  /// [controller] 是已创建但尚未启动的控制器（由外壳 `start()`）；
  /// [connectivity] 为 false 时显示「网络中断，同步已暂停」。
  const P06SyncProgressPage({
    super.key,
    required this.copy,
    required this.controller,
    this.connectivity = true,
    this.onFinished,
    this.onCancel,
    this.onRetryLater,
    this.onResume,
    this.onViewFailures,
  });

  /// 文案源。
  final OnboardCopy copy;

  /// 同步控制器（P-06 页面态同源）。
  final OnboardSyncController controller;

  /// 连通性（false = 离线）。
  final bool connectivity;

  /// 跑完（含部分成功/取消/限流停止）时回调，外壳据此进入 P-07。
  final void Function(OnboardSyncOutcome outcome)? onFinished;

  /// 取消后的外壳动作（返回上一页等）。
  final VoidCallback? onCancel;

  /// 限流态「稍后重试」。
  final VoidCallback? onRetryLater;

  /// 离线态「继续」。
  final VoidCallback? onResume;

  /// 查看失败明细（P-07 失败明细段）。
  final VoidCallback? onViewFailures;

  @override
  State<P06SyncProgressPage> createState() => _P06SyncProgressPageState();
}

class _P06SyncProgressPageState extends State<P06SyncProgressPage> {
  bool _finishNotified = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(P06SyncProgressPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _finishNotified = false;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    final OnboardSyncSnapshot snapshot = widget.controller.snapshot;
    final OnboardSyncOutcome? outcome = snapshot.outcome;
    if (!snapshot.running && outcome != null && !_finishNotified) {
      _finishNotified = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.onFinished?.call(outcome);
        }
      });
    }
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final OnboardCopy copy = widget.copy;
    final OnboardSyncSnapshot snapshot = widget.controller.snapshot;
    final OnboardSyncOutcome? outcome = snapshot.outcome;
    final bool running = snapshot.running;
    final bool offline = !widget.connectivity && running;
    final bool rateLimited = snapshot.limitHit && !snapshot.running;
    final String platformLabel = cmpPlatformOf(widget.controller.platform)
        .label;
    final int remaining = widget.controller.expectedTotal - snapshot.itemsRead;
    final int remainingCount = remaining < 0 ? 0 : remaining;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (offline) ...<Widget>[
            CmpBanner(
              tone: CmpBannerTone.warn,
              message: copy.text('offline.sync_interrupted'),
            ),
            const SizedBox(height: AppSpacing.s3),
          ],
          if (rateLimited) ...<Widget>[
            CmpBanner(
              tone: CmpBannerTone.error,
              message: copy.format('fail.limit', <String, String>{
                'n': '${snapshot.itemsRead}',
                'count': '$remainingCount',
              }),
            ),
            const SizedBox(height: AppSpacing.s3),
          ],
          CmpProgress(
            label: _progressLabel(
              copy: copy,
              snapshot: snapshot,
              offline: offline,
              rateLimited: rateLimited,
              platformLabel: platformLabel,
            ),
            value: running && !offline ? null : 1,
          ),
          if (rateLimited) ...<Widget>[
            const SizedBox(height: AppSpacing.s3),
            CmpNote(text: copy.text('fail.limit_note')),
          ] else if (running && !offline) ...<Widget>[
            const SizedBox(height: AppSpacing.s3),
            CmpNote(text: copy.text('guide.sync_progress_note')),
          ],
          const SizedBox(height: AppSpacing.s4),
          Wrap(
            spacing: AppSpacing.s2,
            runSpacing: AppSpacing.s2,
            children: <Widget>[
              if (running)
                CmpButton(
                  label: copy.text('btn.cancel_sync'),
                  variant: CmpButtonVariant.danger,
                  onPressed: () {
                    widget.controller.cancel();
                    widget.onCancel?.call();
                  },
                ),
              if (rateLimited) ...<Widget>[
                CmpButton(
                  label: copy.text('btn.retry_later'),
                  variant: CmpButtonVariant.primary,
                  onPressed: widget.onRetryLater,
                ),
                CmpButton(
                  label: copy.text('btn.view_failures'),
                  variant: CmpButtonVariant.ghost,
                  onPressed: widget.onViewFailures,
                ),
              ],
              if (offline)
                CmpButton(
                  label: copy.text('btn.resume_sync'),
                  variant: CmpButtonVariant.primary,
                  onPressed: widget.onResume,
                ),
              if (!running &&
                  outcome != null &&
                  outcome.failed > 0 &&
                  !rateLimited)
                CmpButton(
                  label: copy.text('btn.view_failures'),
                  variant: CmpButtonVariant.ghost,
                  onPressed: widget.onViewFailures,
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _progressLabel({
    required OnboardCopy copy,
    required OnboardSyncSnapshot snapshot,
    required bool offline,
    required bool rateLimited,
    required String platformLabel,
  }) {
    if (rateLimited) {
      return copy.text('guide.sync_paused_hint');
    }
    if (offline) {
      return copy.format('guide.sync_paused_count', <String, String>{
        'n': '${snapshot.itemsRead}',
      });
    }
    if (!snapshot.running) {
      if (snapshot.outcome != null) {
        return copy.text('status.result_sync_done');
      }
      return copy.text('status.syncing');
    }
    return copy.format('guide.sync_progress_label', <String, String>{
      'platform': platformLabel,
      'i': '${snapshot.currentIndex + 1}',
      'n': '${snapshot.total}',
      'count': '${snapshot.itemsRead}',
    });
  }
}
