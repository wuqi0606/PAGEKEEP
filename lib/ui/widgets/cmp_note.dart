/// CMP-18 note 提示条：浅底虚线说明，不抢视觉层级。
///
/// 依据 ui-qa CMP-18 与 visual §4.12 note：虚线浅底说明条；
/// 离线说明可用。文字由参数传入。
library;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// 提示条。
class CmpNote extends StatelessWidget {
  /// 创建提示条。
  const CmpNote({super.key, required this.text});

  /// 提示文字。
  final String text;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    return Semantics(
      label: text,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s3,
          vertical: AppSpacing.s2,
        ),
        decoration: BoxDecoration(
          color: palette.surface2,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: AppTextSize.bodySm,
            height: AppLineHeight.bodySm / AppTextSize.bodySm,
            color: palette.muted,
          ),
        ),
      ),
    );
  }
}
