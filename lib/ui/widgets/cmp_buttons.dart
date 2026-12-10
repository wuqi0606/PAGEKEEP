/// CMP-06 buttons 按钮：主 / 次 / 幽灵 / 危险 / 禁用。
///
/// 依据 visual §4.1 与 a11y §4：高 36（安卓主按钮 48），圆角 8，
/// 禁用统一透明度 45% 且不响应点击；键盘焦点环 2px focusRing + offset 2。
library;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// 按钮变体。
enum CmpButtonVariant { primary, secondary, ghost, danger }

/// 通用按钮。文字由参数传入；[onPressed] 为 null 即禁用态（45% 不响应）。
class CmpButton extends StatelessWidget {
  /// 创建按钮。
  const CmpButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = CmpButtonVariant.secondary,
    this.density,
    this.autofocus = false,
  });

  /// 按钮文字。
  final String label;

  /// 点击回调（null = 禁用）。
  final VoidCallback? onPressed;

  /// 样式变体。
  final CmpButtonVariant variant;

  /// 强制密度（缺省按 CmpDensityScope / 平台推断）。
  final CmpDensityKind? density;

  /// 是否自动聚焦（弹窗默认焦点用）。
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    final CmpDensityKind kind = density ?? CmpDensityScope.kindOf(context);
    final bool android = kind == CmpDensityKind.android;
    final double height = android && variant == CmpButtonVariant.primary
        ? AppHitTarget.androidPrimary
        : 36;
    final bool enabled = onPressed != null;
    final TextStyle style = TextStyle(
      fontSize: AppTextSize.body,
      height: AppLineHeight.body / AppTextSize.body,
      fontWeight: FontWeight.w500,
    );

    ButtonStyle base(Color? bg, Color? fg, BorderSide side) => ButtonStyle(
      backgroundColor: WidgetStateProperty.resolveWith<Color?>((
        Set<WidgetState> states,
      ) {
        if (states.contains(WidgetState.disabled)) {
          return bg?.withValues(alpha: 0.45);
        }
        if (states.contains(WidgetState.hovered) &&
            variant == CmpButtonVariant.primary &&
            bg != null) {
          return palette.primaryHover;
        }
        return bg;
      }),
      foregroundColor: WidgetStateProperty.resolveWith<Color?>(
        (Set<WidgetState> states) => states.contains(WidgetState.disabled)
            ? (fg ?? palette.text).withValues(alpha: 0.45)
            : fg,
      ),
      side: WidgetStatePropertyAll<BorderSide?>(side),
      shape: WidgetStatePropertyAll<OutlinedBorder>(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),
      minimumSize: WidgetStatePropertyAll<Size>(Size(AppHitTarget.pc, height)),
      padding: const WidgetStatePropertyAll<EdgeInsets>(
        EdgeInsets.symmetric(horizontal: 14),
      ),
      textStyle: WidgetStatePropertyAll<TextStyle>(style),
      overlayColor: WidgetStateProperty.resolveWith<Color?>(
        (Set<WidgetState> states) =>
            states.contains(WidgetState.hovered) &&
                variant != CmpButtonVariant.primary
            ? palette.surface2
            : null,
      ),
    );

    final Widget button = switch (variant) {
      CmpButtonVariant.primary => FilledButton(
        onPressed: onPressed,
        autofocus: autofocus,
        style: base(palette.primary, Colors.white, BorderSide.none),
        child: Text(label),
      ),
      CmpButtonVariant.secondary => OutlinedButton(
        onPressed: onPressed,
        autofocus: autofocus,
        style: base(
          palette.surface,
          palette.text,
          BorderSide(color: palette.line),
        ),
        child: Text(label),
      ),
      CmpButtonVariant.ghost => TextButton(
        onPressed: onPressed,
        autofocus: autofocus,
        style: base(null, palette.primary, BorderSide.none),
        child: Text(label),
      ),
      CmpButtonVariant.danger => OutlinedButton(
        onPressed: onPressed,
        autofocus: autofocus,
        style: base(null, palette.danger, BorderSide(color: palette.danger)),
        child: Text(label),
      ),
    };

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: button,
    );
  }
}
