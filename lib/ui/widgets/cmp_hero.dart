/// CMP-01 hero 引导区。
///
/// 依据 ui-qa CMP-01 与 visual §4.12：大标题 display 22/30、说明 body 14/22、
/// 两个按钮（主 + 次）。文字与按钮全部参数传入。
library;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'cmp_buttons.dart';

/// 引导区。
class CmpHero extends StatelessWidget {
  /// 创建引导区。
  const CmpHero({
    super.key,
    required this.title,
    required this.description,
    required this.primaryLabel,
    required this.onPrimary,
    required this.secondaryLabel,
    required this.onSecondary,
  });

  /// 大标题。
  final String title;

  /// 说明文字。
  final String description;

  /// 主按钮文字。
  final String primaryLabel;

  /// 主按钮回调。
  final VoidCallback onPrimary;

  /// 次按钮文字。
  final String secondaryLabel;

  /// 次按钮回调。
  final VoidCallback onSecondary;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    return Semantics(
      header: true,
      label: title,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: TextStyle(
              fontSize: AppTextSize.display,
              height: AppLineHeight.display / AppTextSize.display,
              fontWeight: FontWeight.w600,
              color: palette.text,
            ),
          ),
          const SizedBox(height: AppSpacing.s2),
          Text(
            description,
            style: TextStyle(
              fontSize: AppTextSize.body,
              height: AppLineHeight.body / AppTextSize.body,
              color: palette.text,
            ),
          ),
          const SizedBox(height: AppSpacing.s4),
          Row(
            children: <Widget>[
              CmpButton(
                label: primaryLabel,
                onPressed: onPrimary,
                variant: CmpButtonVariant.primary,
              ),
              const SizedBox(width: AppSpacing.s2),
              CmpButton(
                label: secondaryLabel,
                onPressed: onSecondary,
                variant: CmpButtonVariant.secondary,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
