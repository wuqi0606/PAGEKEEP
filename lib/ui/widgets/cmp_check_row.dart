/// CMP-04 checks 勾选项。
///
/// 依据 visual §4.12 checks 与 P-05 机检点：勾选与禁用可辨；禁用必须
/// 同时显示原因文案；置灰项不可勾选。文字（标签与禁用原因）全部参数传入。
library;

import 'package:material_ui/material_ui.dart';

import '../cmp_foundation.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// 勾选行。[enabled] = false 时不可勾选且必须给 [disabledReason]。
class CmpCheckRow extends StatelessWidget {
  /// 创建勾选行。[enabled] = false 时不可勾选且必须给 [disabledReason]。
  const CmpCheckRow({
    super.key,
    required this.label,
    required this.checked,
    this.onChanged,
    this.enabled = true,
    this.disabledReason,
  });

  /// 标签文字。
  final String label;

  /// 是否勾选。
  final bool checked;

  /// 勾选切换回调（enabled=false 时忽略）。
  final ValueChanged<bool>? onChanged;

  /// 是否可勾选。
  final bool enabled;

  /// 禁用原因（enabled=false 时必须给，机检点）。
  final String? disabledReason;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    assert(enabled || disabledReason != null, 'CMP-04：禁用的勾选项必须给原因文案（P-05 机检点）');
    final VoidCallback? toggle = enabled
        ? () => onChanged?.call(!checked)
        : null;
    return Semantics(
      checked: checked,
      enabled: enabled,
      label: disabledReason == null ? label : '$label $disabledReason',
      child: CmpFocusable(
        onActivated: toggle,
        child: InkWell(
          onTap: toggle,
          // 外层 CmpFocusable 是唯一 tab 停靠点（避免一次 Tab 两跳）。
          canRequestFocus: false,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.s2),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: AppHitTarget.pc,
                  height: AppHitTarget.pc,
                  child: Opacity(
                    opacity: enabled ? 1 : CmpStates.disabledOpacity,
                    // 勾选由外层 CmpFocusable 的 Enter/Space 统一处理，
                    // Checkbox 不再单独占一个 tab 停靠点。
                    child: ExcludeFocus(
                      child: Checkbox(
                        value: checked,
                        onChanged: enabled
                            ? (bool? v) => onChanged?.call(v ?? false)
                            : null,
                        activeColor: palette.primary,
                        side: BorderSide(color: palette.line),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.s2),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: AppTextSize.body,
                      height: AppLineHeight.body / AppTextSize.body,
                      color: enabled
                          ? palette.text
                          : palette.muted.withValues(
                              alpha: CmpStates.disabledOpacity,
                            ),
                    ),
                  ),
                ),
                if (!enabled && disabledReason != null)
                  Text(
                    disabledReason!,
                    style: TextStyle(
                      fontSize: AppTextSize.sm,
                      color: palette.muted,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
