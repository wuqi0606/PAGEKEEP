/// CMP-21 statusChip 状态角标。
///
/// 依据 visual §4.8：高 20、左右 8、圆角 pill、字 xs 11、不加描边；
/// 五种语义角标（待确认/平台状态已变化/部分结果/同步中/已失效）加成功类
///（已接入/已收藏/已点赞）；同一卡片最多两个角标超出合并 +N 由调用方控制。
/// 底色 soft、字色实色成对；文字由参数传入（不只靠颜色）。
library;

import 'package:material_ui/material_ui.dart';

import '../cmp_foundation.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// 状态角标。
class CmpStatusChip extends StatelessWidget {
  /// 创建角标。[text] 必传（语义不只靠颜色）。
  const CmpStatusChip({super.key, required this.tone, required this.text});

  /// 语义级别（决定 soft 底色对）。
  final CmpChipTone tone;

  /// 角标文字。
  final String text;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    final (Color bg, Color fg) = switch (tone) {
      CmpChipTone.pending => (palette.warnSoft, palette.warn),
      CmpChipTone.changed => (palette.infoSoft, palette.info),
      CmpChipTone.partial => (palette.warnSoft, palette.warn),
      CmpChipTone.syncing => (palette.infoSoft, palette.info),
      CmpChipTone.gone => (palette.surface2, palette.muted),
      CmpChipTone.connected => (palette.successSoft, palette.success),
    };
    return Semantics(
      label: text,
      child: Container(
        height: 20,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s2),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: AppTextSize.xs,
            height: AppLineHeight.xs / AppTextSize.xs,
            color: fg,
          ),
        ),
      ),
    );
  }
}

/// 平台角标（CMP-03/CMP-17 来源标注）：文字 + 主题色底，不引入 Logo。
class CmpPlatformChip extends StatelessWidget {
  /// 创建平台角标。
  const CmpPlatformChip({super.key, required this.platform});

  /// 平台。
  final CmpPlatform platform;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    return Container(
      height: 20,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s2),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.surface2,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        platform.label,
        style: TextStyle(
          fontSize: AppTextSize.xs,
          height: AppLineHeight.xs / AppTextSize.xs,
          color: palette.muted,
        ),
      ),
    );
  }
}
