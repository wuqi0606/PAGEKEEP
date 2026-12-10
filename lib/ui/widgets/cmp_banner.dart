/// CMP-02 banner 横幅：info / success / warn / error 四种 tone，文案与颜色成对。
///
/// 依据 visual 组件状态规范 §4.10-4.11 与 ui-qa CMP-02：
/// 状态不只靠颜色表达（文字必须成对出现）；横幅内按钮可聚焦（a11y §5）。
/// 多条横幅堆叠由页面层处理（P-24 最多同显 3 条），本组件只渲染单条。
library;

import 'package:material_ui/material_ui.dart';

import '../cmp_foundation.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// 语义横幅。文字全部由参数传入（调用方从 copy/ 取文案）。
class CmpBanner extends StatelessWidget {
  /// 创建横幅。[tone] 决定底色与字色对；[message] 与 [tone] 必须成对出现。
  const CmpBanner({
    super.key,
    required this.tone,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  /// 语义级别。
  final CmpBannerTone tone;

  /// 横幅文案（不只靠颜色，必填）。
  final String message;

  /// 可选操作按钮文字（可聚焦）。
  final String? actionLabel;

  /// 操作回调。
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    final (Color bg, Color fg) = switch (tone) {
      CmpBannerTone.info => (palette.infoSoft, palette.info),
      CmpBannerTone.success => (palette.successSoft, palette.success),
      CmpBannerTone.warn => (palette.warnSoft, palette.warn),
      CmpBannerTone.error => (palette.primarySoft, palette.primary),
    };
    return Semantics(
      container: true,
      liveRegion: tone == CmpBannerTone.error || tone == CmpBannerTone.warn,
      label: message,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s3,
          vertical: AppSpacing.s2,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  fontSize: AppTextSize.bodySm,
                  height: AppLineHeight.bodySm / AppTextSize.bodySm,
                  color: fg,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (actionLabel != null && onAction != null)
              Padding(
                padding: const EdgeInsets.only(left: AppSpacing.s2),
                child: TextButton(
                  onPressed: onAction,
                  style: TextButton.styleFrom(
                    foregroundColor: fg,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s2,
                    ),
                    minimumSize: const Size(AppHitTarget.pc, AppHitTarget.pc),
                    textStyle: TextStyle(
                      fontSize: AppTextSize.bodySm,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  child: Text(actionLabel!),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
