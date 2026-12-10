/// CMP-09 result 结果摘要 + CMP-23 details 失败明细。
///
/// result 依据 ui-qa CMP-09 与 visual §4.10：success/warn/info 三种左边框
///（4px）+ 标题 + 数字行；部分成功列成功与失败两个数字。
/// details 依据 CMP-23：summary 可展开；可重试项才显示重试（文案参数传入）。
library;

import 'package:material_ui/material_ui.dart';

import '../cmp_foundation.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// 结果摘要块。
class CmpResultBlock extends StatelessWidget {
  /// 创建结果摘要。[lines] 为数字行（如「新增 12 · 失败 2」，调用方格式化）。
  const CmpResultBlock({
    super.key,
    required this.tone,
    required this.title,
    required this.lines,
  });

  /// 语义级别。
  final CmpResultTone tone;

  /// 标题。
  final String title;

  /// 数字行文字列表。
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    final Color accent = switch (tone) {
      CmpResultTone.success => palette.success,
      CmpResultTone.warn => palette.warn,
      CmpResultTone.info => palette.info,
    };
    return Semantics(
      container: true,
      label: '$title ${lines.join(' ')}',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.s3),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border(left: BorderSide(color: accent, width: 4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              title,
              style: TextStyle(
                fontSize: AppTextSize.titleSm,
                height: AppLineHeight.titleSm / AppTextSize.titleSm,
                fontWeight: FontWeight.w600,
                color: palette.text,
              ),
            ),
            for (final String line in lines)
              Text(
                line,
                style: TextStyle(
                  fontSize: AppTextSize.bodySm,
                  height: AppLineHeight.bodySm / AppTextSize.bodySm,
                  color: palette.muted,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 失败明细行。
class CmpFailureEntry {
  /// 创建失败条目。
  const CmpFailureEntry({
    required this.title,
    required this.reasonText,
    this.retryLabel,
    this.onRetry,
  });

  /// 失败项标题。
  final String title;

  /// 原因说明（不暴露平台错误码，由调用方文案保证）。
  final String reasonText;

  /// 重试按钮文字；null = 不可重试，不显示重试（CMP-23 机检点）。
  final String? retryLabel;

  /// 重试回调。
  final VoidCallback? onRetry;
}

/// 失败明细（可展开）。[summaryLabel] 如「展开失败明细（N 条）」由调用方传入。
class CmpFailureDetails extends StatefulWidget {
  /// 创建失败明细。
  const CmpFailureDetails({
    super.key,
    required this.summaryLabel,
    required this.entries,
  });

  /// 展开前摘要文字。
  final String summaryLabel;

  /// 失败条目。
  final List<CmpFailureEntry> entries;

  @override
  State<CmpFailureDetails> createState() => _CmpFailureDetailsState();
}

class _CmpFailureDetailsState extends State<CmpFailureDetails> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    return Semantics(
      container: true,
      label: widget.summaryLabel,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.s2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    size: 16,
                    color: palette.muted,
                  ),
                  const SizedBox(width: AppSpacing.s1),
                  Flexible(
                    child: Text(
                      widget.summaryLabel,
                      style: TextStyle(
                        fontSize: AppTextSize.bodySm,
                        color: palette.text,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_expanded)
            for (final CmpFailureEntry e in widget.entries)
              Padding(
                padding: const EdgeInsets.only(
                  left: AppSpacing.s4,
                  bottom: AppSpacing.s2,
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            e.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppTextSize.bodySm,
                              color: palette.text,
                            ),
                          ),
                          Text(
                            e.reasonText,
                            style: TextStyle(
                              fontSize: AppTextSize.sm,
                              color: palette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (e.retryLabel != null && e.onRetry != null)
                      TextButton(
                        onPressed: e.onRetry,
                        style: TextButton.styleFrom(
                          foregroundColor: palette.primary,
                          minimumSize: const Size(
                            AppHitTarget.pc,
                            AppHitTarget.pc,
                          ),
                          textStyle: TextStyle(
                            fontSize: AppTextSize.sm,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        child: Text(e.retryLabel!),
                      ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
