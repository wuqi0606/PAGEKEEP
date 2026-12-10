/// CMP-05 fields 字段两列 + CMP-15 rows 列表行。
///
/// fields 依据 ui-qa CMP-05：标签与值两列对齐、不换行错位（标签 muted
/// 宽 84、上下内边距 6、虚线下分隔）。rows 依据 CMP-15 与 visual §5：
/// PC 行高 64（紧凑 48）/ 安卓 72，标题单行省略。
library;

import 'package:material_ui/material_ui.dart';

import '../cmp_foundation.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// 单个字段行（标签 + 值）。
class CmpFieldRow extends StatelessWidget {
  /// 创建字段行。
  const CmpFieldRow({
    super.key,
    required this.label,
    required this.value,
    this.valueTone = CmpResultTone.info,
  });

  /// 标签。
  final String label;

  /// 值。
  final String value;

  /// 值的语义色（错误说明用 warn/error 场景传 warn）。
  final CmpResultTone valueTone;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    final Color valueColor = switch (valueTone) {
      CmpResultTone.success => palette.success,
      CmpResultTone.warn => palette.warn,
      CmpResultTone.info => palette.text,
    };
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.line)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 84,
            child: Text(
              label,
              style: TextStyle(
                fontSize: AppTextSize.bodySm,
                height: AppLineHeight.bodySm / AppTextSize.bodySm,
                color: palette.muted,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.s2),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: AppTextSize.bodySm,
                height: AppLineHeight.bodySm / AppTextSize.bodySm,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 字段组（两列语义：标签列固定 84 + 值列撑满）。
class CmpFieldGroup extends StatelessWidget {
  /// 创建字段组。
  const CmpFieldGroup({super.key, required this.rows});

  /// 字段行列表。
  final List<CmpFieldRow> rows;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      child: Column(mainAxisSize: MainAxisSize.min, children: rows),
    );
  }
}

/// 列表行（CMP-15）。标题单行省略；行高按密度 64/72（紧凑 48）。
class CmpRow extends StatelessWidget {
  /// 创建列表行。
  const CmpRow({
    super.key,
    required this.title,
    this.titleWidget,
    this.subtitle,
    this.subtitleWidget,
    this.leading,
    this.trailing,
    this.onTap,
    this.compact = false,
  });

  /// 标题（单行省略；同时作为读屏标签）。
  final String title;

  /// 标题组件的替代实现（如带关键词高亮的文本）；为空时渲染 [title]。
  final Widget? titleWidget;

  /// 副标题（单行省略，muted）。
  final String? subtitle;

  /// 副标题组件的替代实现（如来源/平台 chips）；为空时渲染 [subtitle]。
  final Widget? subtitleWidget;

  /// 行首组件（缩略图等）。
  final Widget? leading;

  /// 行尾组件。
  final Widget? trailing;

  /// 点击回调。
  final VoidCallback? onTap;

  /// 紧凑模式（PC 48）。
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    final CmpDensityKind kind = CmpDensityScope.kindOf(context);
    final double height = switch (kind) {
      CmpDensityKind.android => AppDensity.androidRow,
      CmpDensityKind.pc when compact => AppDensity.pcRowCompact,
      CmpDensityKind.pc => AppDensity.pcRow,
    };
    return Semantics(
      button: onTap != null,
      label: title,
      child: CmpFocusable(
        onActivated: onTap,
        child: InkWell(
          onTap: onTap,
          // 外层 CmpFocusable 是唯一 tab 停靠点（避免一次 Tab 两跳）。
          canRequestFocus: false,
          child: SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s3),
              child: Row(
                children: <Widget>[
                  if (leading != null) ...<Widget>[
                    leading!,
                    const SizedBox(width: AppSpacing.s3),
                  ],
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        titleWidget ??
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: AppTextSize.body,
                                fontWeight: FontWeight.w500,
                                color: palette.text,
                              ),
                            ),
                        if (subtitleWidget != null)
                          subtitleWidget!
                        else if (subtitle != null)
                          Text(
                            subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppTextSize.sm,
                              color: palette.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (trailing != null) ...<Widget>[
                    const SizedBox(width: AppSpacing.s2),
                    trailing!,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
