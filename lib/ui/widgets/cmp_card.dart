/// CMP-03 cards 平台/来源卡 + CMP-08 stats 统计块。
///
/// 依据 visual §4.4（卡片：圆角 10、描边 line、内边距 12；PC 悬停
/// shadow-md；离线不置灰、状态改文案）与 §4.12 stats（数字与标签对齐、
/// 0 值也显示）。角标语义见 [CmpSourceCardStatus]。
library;

import 'package:material_ui/material_ui.dart';

import '../cmp_foundation.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// 来源卡接入状态（CMP-03：已接入/未接入/待预研/仅安卓端/过期/需要联网）。
enum CmpSourceCardStatus {
  connected('已接入'),
  disconnected('未接入'),
  research('待预研'),
  androidOnly('仅安卓端'),
  expired('已过期'),
  needsNetwork('需要联网');

  const CmpSourceCardStatus(this.fallbackLabel);

  /// 缺省文案（调用方仍应传文案参数，来源为 copy/）。
  final String fallbackLabel;
}

/// 平台/来源卡。标题与状态文案由参数传入。
class CmpSourceCard extends StatefulWidget {
  /// 创建来源卡。
  const CmpSourceCard({
    super.key,
    required this.platform,
    required this.title,
    required this.statusText,
    required this.status,
    this.subtitle,
    this.onOpen,
  });

  /// 平台（决定角标色与文字）。
  final CmpPlatform platform;

  /// 卡片标题（如「B站」）。
  final String title;

  /// 状态文案（成对出现，不只靠颜色）。
  final String statusText;

  /// 状态语义（决定角标底色）。
  final CmpSourceCardStatus status;

  /// 次要说明（待预研原因等）。
  final String? subtitle;

  /// 打开/接入回调（null 时卡片不可点）。
  final VoidCallback? onOpen;

  @override
  State<CmpSourceCard> createState() => _CmpSourceCardState();
}

class _CmpSourceCardState extends State<CmpSourceCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    final (Color chipBg, Color chipFg) = switch (widget.status) {
      CmpSourceCardStatus.connected ||
      CmpSourceCardStatus.androidOnly => (palette.successSoft, palette.success),
      CmpSourceCardStatus.research ||
      CmpSourceCardStatus.expired ||
      CmpSourceCardStatus.needsNetwork => (palette.warnSoft, palette.warn),
      CmpSourceCardStatus.disconnected => (palette.surface2, palette.muted),
    };
    final bool enabled = widget.onOpen != null;
    return Semantics(
      button: enabled,
      enabled: enabled,
      label: '${widget.title} ${widget.statusText}',
      child: CmpFocusable(
        onActivated: widget.onOpen,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        enabled: enabled,
        child: MouseRegion(
          cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.s3),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(AppRadius.xl),
              border: Border.all(color: palette.line),
              boxShadow: _hover
                  ? <BoxShadow>[
                      BoxShadow(
                        color: const Color(0x1A111827),
                        offset: const Offset(0, 4),
                        blurRadius: 12,
                      ),
                    ]
                  : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        widget.title,
                        style: TextStyle(
                          fontSize: AppTextSize.body,
                          fontWeight: FontWeight.w600,
                          color: palette.text,
                        ),
                      ),
                    ),
                    _StatusChip(
                      bg: chipBg,
                      fg: chipFg,
                      text: widget.statusText,
                    ),
                  ],
                ),
                if (widget.subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.s1),
                    child: Text(
                      widget.subtitle!,
                      style: TextStyle(
                        fontSize: AppTextSize.sm,
                        color: palette.muted,
                      ),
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

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.bg, required this.fg, required this.text});

  final Color bg;
  final Color fg;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s2),
      height: 20,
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
    );
  }
}

/// CMP-08 stats 统计块：数字（title 20）与标签（sm muted）上下对齐。
class CmpStatBlock extends StatelessWidget {
  /// 创建统计块。[valueText] 为 0 时也显示「0」（不隐藏）。
  const CmpStatBlock({
    super.key,
    required this.valueText,
    required this.labelText,
    this.tone = CmpResultTone.info,
  });

  /// 数字文字（由调用方格式化）。
  final String valueText;

  /// 标签文字。
  final String labelText;

  /// 语义色（无效项标黄等场景用 warn）。
  final CmpResultTone tone;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    final Color fg = switch (tone) {
      CmpResultTone.success => palette.success,
      CmpResultTone.warn => palette.warn,
      CmpResultTone.info => palette.text,
    };
    return Semantics(
      label: '$labelText $valueText',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            valueText,
            style: TextStyle(
              fontSize: AppTextSize.title,
              height: AppLineHeight.title / AppTextSize.title,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
          Text(
            labelText,
            style: TextStyle(
              fontSize: AppTextSize.sm,
              height: AppLineHeight.sm / AppTextSize.sm,
              color: palette.muted,
            ),
          ),
        ],
      ),
    );
  }
}
