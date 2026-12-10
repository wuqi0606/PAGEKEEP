/// CMP-07 progress 进度条 + CMP-19 ops 条目操作按钮。
///
/// progress 依据 visual §4.12：进度条与阶段文案；value 为 null 时渲染
/// 不定进度条。ops 依据 §4.6：高 30、最小宽 64、圆角 pill；激活 primarySoft
/// + primary 描边；禁用 45%；待确认回滚原状态旁加 warn 角标与「重新检查」。
/// 文案一律参数传入（含 aria-pressed 语义播报）。
library;

import 'package:material_ui/material_ui.dart';

import '../cmp_foundation.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'cmp_chip.dart';

/// 进度条。[label] 阶段文案；[value] 0-1，null 渲染不定进度。
class CmpProgress extends StatelessWidget {
  /// 创建进度条。
  const CmpProgress({
    super.key,
    required this.label,
    this.value,
    this.progressText,
  });

  /// 阶段文案。
  final String label;

  /// 进度值 0-1；null = 不定进度。
  final double? value;

  /// 进度数字文字（如「42%」）。
  final String? progressText;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    return Semantics(
      label: progressText == null ? label : '$label $progressText',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: AppTextSize.bodySm,
                    color: palette.text,
                  ),
                ),
              ),
              if (progressText != null)
                Text(
                  progressText!,
                  style: TextStyle(
                    fontSize: AppTextSize.bodySm,
                    color: palette.muted,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.s2),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: value,
              minHeight: 6,
              backgroundColor: palette.surface2,
              valueColor: AlwaysStoppedAnimation<Color>(palette.primary),
            ),
          ),
        ],
      ),
    );
  }
}

/// 条目操作三态。
enum CmpOpState {
  /// 可点（未激活）。
  idle,

  /// 激活（已收藏/已点赞：primarySoft 底 + primary 描边）。
  active,

  /// 禁用（离线/无此能力：45%，点击给轻提示由调用方处理）。
  disabled,

  /// 待确认（结果未知：按钮回到操作前状态旁加 warn「待确认」与重新检查）。
  pendingConfirm,
}

/// 条目操作按钮（收藏/点赞/分享）。文字由参数传入。
class CmpOpButton extends StatelessWidget {
  /// 创建操作按钮。
  const CmpOpButton({
    super.key,
    required this.label,
    required this.state,
    this.onTap,
    this.ariaPressed,
    this.offlineHint,
    this.onDisabledTap,
  });

  /// 按钮文字（如「收藏」/「已收藏」，由调用方按 copy key 传入）。
  final String label;

  /// 状态。
  final CmpOpState state;

  /// 点击回调。
  final VoidCallback? onTap;

  /// aria-pressed 语义（激活态必须与文案同步，FOC-06）。
  final bool? ariaPressed;

  /// 禁用时点击的轻提示文字（如「联网后再操作」）。
  final String? offlineHint;

  /// 禁用态点击回调（配合 offlineHint 给轻提示）。
  final VoidCallback? onDisabledTap;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    final bool disabled = state == CmpOpState.disabled;
    final (Color bg, Color border, Color fg) = switch (state) {
      CmpOpState.idle => (palette.surface, palette.line, palette.text),
      CmpOpState.active => (
        palette.primarySoft,
        palette.primary,
        palette.primary,
      ),
      CmpOpState.disabled => (palette.surface, palette.line, palette.muted),
      CmpOpState.pendingConfirm => (
        palette.surface,
        palette.line,
        palette.text,
      ),
    };
    final Widget button = Opacity(
      opacity: disabled ? CmpStates.disabledOpacity : 1,
      child: OutlinedButton(
        onPressed: disabled ? (onDisabledTap ?? () {}) : onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: fg,
          backgroundColor: bg,
          side: BorderSide(color: border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          minimumSize: const Size(64, 30),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s2),
          textStyle: TextStyle(
            fontSize: AppTextSize.sm,
            fontWeight: FontWeight.w500,
          ),
        ),
        child: Text(label),
      ),
    );
    return Semantics(
      button: true,
      enabled: !disabled,
      toggled: ariaPressed,
      label: disabled && offlineHint != null ? '$label $offlineHint' : label,
      child: button,
    );
  }
}

/// 待确认组：操作按钮回滚原状态 + warn「待确认」角标 + 「重新检查」文字按钮
///（CMP-19 待确认态；重新检查只人工触发，对应写路由 rerouteUnknown）。
class CmpPendingOps extends StatelessWidget {
  /// 创建待确认组。
  const CmpPendingOps({
    super.key,
    required this.opLabel,
    required this.pendingText,
    required this.recheckLabel,
    this.onRecheck,
  });

  /// 回滚后的操作按钮文字。
  final String opLabel;

  /// 待确认角标文字（如「待确认」）。
  final String pendingText;

  /// 重新检查按钮文字。
  final String recheckLabel;

  /// 重新检查回调。
  final VoidCallback? onRecheck;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CmpOpButton(label: opLabel, state: CmpOpState.idle),
        const SizedBox(width: AppSpacing.s1),
        CmpStatusChip(tone: CmpChipTone.pending, text: pendingText),
        const SizedBox(width: AppSpacing.s1),
        TextButton(
          onPressed: onRecheck,
          style: TextButton.styleFrom(
            foregroundColor: palette.warn,
            minimumSize: const Size(AppHitTarget.pc, AppHitTarget.pc),
            textStyle: TextStyle(
              fontSize: AppTextSize.sm,
              fontWeight: FontWeight.w500,
            ),
          ),
          child: Text(recheckLabel),
        ),
      ],
    );
  }
}
