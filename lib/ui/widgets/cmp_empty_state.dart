/// CMP-12 empty 空态容器。
///
/// 依据 visual §4.9 与 ui-qa CMP-12：虚线描边（1px dashed line）、圆角 10、
/// 内边距 32、白底；标题 titleSm 16、说明 bodySm 13 muted、主按钮一个；
/// 文案必须说明「为什么空」与「下一步做什么」（由调用方文案保证）。
library;

import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// 空态。
class CmpEmptyState extends StatelessWidget {
  /// 创建空态。[title]/[description] 说明为什么空与下一步；主按钮可选。
  const CmpEmptyState({
    super.key,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onAction,
  });

  /// 空态标题。
  final String title;

  /// 空态说明。
  final String description;

  /// 主按钮文字。
  final String? actionLabel;

  /// 主按钮回调。
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    return Semantics(
      container: true,
      label: '$title $description',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.s8),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(color: palette.line),
        ),
        child: CustomPaint(
          foregroundPainter: _DashedBorderPainter(color: palette.line),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppTextSize.titleSm,
                  height: AppLineHeight.titleSm / AppTextSize.titleSm,
                  fontWeight: FontWeight.w600,
                  color: palette.text,
                ),
              ),
              const SizedBox(height: AppSpacing.s2),
              Text(
                description,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppTextSize.bodySm,
                  height: AppLineHeight.bodySm / AppTextSize.bodySm,
                  color: palette.muted,
                ),
              ),
              if (actionLabel != null && onAction != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.s4),
                  child: OutlinedButton(
                    onPressed: onAction,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.primary,
                      side: BorderSide(color: palette.primary),
                      minimumSize: const Size(AppHitTarget.pc, 36),
                    ),
                    child: Text(
                      actionLabel!,
                      style: TextStyle(
                        fontSize: AppTextSize.body,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const double dashWidth = 4;
    const double dashSpace = 4;
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    final Path path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(AppRadius.xl),
        ),
      );
    final Path dashed = Path();
    for (final PathMetric metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final double end = (distance + dashWidth).clamp(0, metric.length);
        dashed.addPath(metric.extractPath(distance, end), Offset.zero);
        distance += dashWidth + dashSpace;
      }
    }
    canvas.drawPath(dashed, paint);
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color;
}
