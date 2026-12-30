/// V2 页面层组件基座。
///
/// 视觉语言参考：Linear 的细线面板与克制留白、Todoist 的暖白底 + 单一红色动作、
/// Notion 的分组设置卡；所有取值只走 `ui/theme/tokens.dart`。
library;

import 'package:material_ui/material_ui.dart';

import 'package:bookmarkhub_android/ui/theme/app_theme.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';

/// 内容区最大宽（宽屏布局规格 §1.2）。
const double kCmpContentMaxWidth = 1120;

/// 宽屏断点：≥1024 可两栏（列表 + 详情右栏）。
const double kCmpWideBreakpoint = 1024;

/// 中屏断点：≥600 用左侧栏。
const double kCmpRailBreakpoint = 600;

/// 语义色调。
enum CmpTone { neutral, primary, info, success, warn, danger }

/// 取某色调的前景/背景（亮暗两套令牌自动切换）。
({Color fg, Color bg}) cmpToneColors(CmpPalette p, CmpTone tone) {
  switch (tone) {
    case CmpTone.primary:
      return (fg: p.primary, bg: p.primarySoft);
    case CmpTone.info:
      return (fg: p.info, bg: p.infoSoft);
    case CmpTone.success:
      return (fg: p.success, bg: p.successSoft);
    case CmpTone.warn:
      return (fg: p.warn, bg: p.warnSoft);
    case CmpTone.danger:
      return (fg: p.danger, bg: p.dangerSoft);
    case CmpTone.neutral:
      return (fg: p.muted, bg: p.surface2);
  }
}

/// 居中内容容器：内容最大宽 [maxWidth]，两侧留白；<600dp 用 16，其余 24。
class CmpPageBody extends StatelessWidget {
  const CmpPageBody({
    super.key,
    required this.child,
    this.maxWidth = kCmpContentMaxWidth,
    this.padding,
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool narrow = constraints.maxWidth < kCmpRailBreakpoint;
        final double horizontal = narrow ? AppSpacing.s4 : AppSpacing.s6;
        final double vertical = narrow ? AppSpacing.s3 : AppSpacing.s5;
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Padding(
              padding: padding ??
                  EdgeInsets.symmetric(horizontal: horizontal, vertical: vertical),
              child: SizedBox(width: double.infinity, child: child),
            ),
          ),
        );
      },
    );
  }
}

/// 页内大标题行：大标题（22/700）+ 可选副标题 + 右侧动作。
class CmpPageHeader extends StatelessWidget {
  const CmpPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const <Widget>[],
    this.padding = const EdgeInsets.only(bottom: AppSpacing.s4),
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 24,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: p.text,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: AppTextSize.bodySm, color: p.muted),
                  ),
                ],
              ],
            ),
          ),
          if (actions.isNotEmpty) ...<Widget>[
            const SizedBox(width: AppSpacing.s3),
            Wrap(
              spacing: AppSpacing.s2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: actions,
            ),
          ],
        ],
      ),
    );
  }
}

/// 分组小标题（设置分组、详情区块）。
class CmpSectionLabel extends StatelessWidget {
  const CmpSectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.s1, AppSpacing.s3, AppSpacing.s1, AppSpacing.s1),
      child: Text(
        text,
        style: TextStyle(
          fontSize: AppTextSize.sm,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.4,
          color: p.muted,
        ),
      ),
    );
  }
}

/// 细线卡片容器：surface 底 + 1px line 描边 + 12 圆角，无阴影。
class CmpSurface extends StatelessWidget {
  const CmpSurface({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.color,
    this.borderColor,
    this.radius = AppRadius.xxl,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    final BorderRadius br = BorderRadius.circular(radius);
    final Widget content = Padding(padding: padding, child: child);
    return Material(
      color: color ?? p.surface,
      borderRadius: br,
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: br,
          border: Border.all(color: borderColor ?? p.line),
        ),
        child: onTap == null
            ? content
            : InkWell(onTap: onTap, child: content),
      ),
    );
  }
}

/// 分组设置卡：可带一个分组小标题，内部竖排子项。
class CmpSectionCard extends StatelessWidget {
  const CmpSectionCard({
    super.key,
    required this.children,
    this.title,
    this.padding = EdgeInsets.zero,
  });

  final String? title;
  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    final List<Widget> rows = <Widget>[];
    for (int i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(Padding(
          padding: const EdgeInsets.only(left: 64),
          child: Container(height: 1, color: p.line),
        ));
      }
      rows.add(children[i]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (title != null) CmpSectionLabel(title!),
        CmpSurface(padding: padding, child: Column(children: rows)),
      ],
    );
  }
}

/// 设置行：图标块 + 标题 + 可选副标题/当前值 + 右箭头。
class CmpSettingRow extends StatelessWidget {
  const CmpSettingRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.value,
    this.onTap,
    this.tone = CmpTone.neutral,
    this.showChevron = true,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? value;
  final VoidCallback? onTap;
  final CmpTone tone;
  final bool showChevron;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    final ({Color fg, Color bg}) c = danger
        ? (fg: p.danger, bg: p.dangerSoft)
        : cmpToneColors(p, tone == CmpTone.neutral ? CmpTone.primary : tone);
    final Color fg = danger ? p.danger : (tone == CmpTone.neutral ? p.muted : c.fg);
    final Color bg = danger ? p.dangerSoft : (tone == CmpTone.neutral ? p.surface2 : c.bg);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4, vertical: 12),
        child: Row(
          children: <Widget>[
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(AppRadius.lg),
              ),
              child: Icon(icon, size: 18, color: fg),
            ),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppTextSize.body,
                      fontWeight: FontWeight.w500,
                      color: danger ? p.danger : p.text,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: AppTextSize.sm, color: p.muted),
                    ),
                  ],
                ],
              ),
            ),
            if (value != null && value!.isNotEmpty) ...<Widget>[
              const SizedBox(width: AppSpacing.s2),
              Text(
                value!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: AppTextSize.bodySm, color: p.muted),
              ),
            ],
            if (showChevron && onTap != null) ...<Widget>[
              const SizedBox(width: 2),
              Icon(Icons.chevron_right, size: 20, color: danger ? p.danger : p.muted),
            ],
          ],
        ),
      ),
    );
  }
}

/// 状态角标：pill 形，软底 + 同色文字。
class CmpStatusChip extends StatelessWidget {
  const CmpStatusChip({
    super.key,
    required this.label,
    this.tone = CmpTone.neutral,
    this.leading,
  });

  final String label;
  final CmpTone tone;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    final ({Color fg, Color bg}) c = cmpToneColors(p, tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (leading != null) ...<Widget>[leading!, const SizedBox(width: 4)],
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppTextSize.xs,
              height: 1.35,
              fontWeight: FontWeight.w600,
              color: c.fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// 平台徽标：平台色圆点 + 平台名。
class CmpPlatformBadge extends StatelessWidget {
  const CmpPlatformBadge({super.key, required this.platform});

  final String platform;

  /// 平台识别色（不使用平台 Logo，仅文字 + 色彩）。
  static Color colorOf(String platform, bool dark) {
    switch (platform) {
      case 'B站':
      case '哔哩哔哩':
        return dark ? const Color(0xFFFF8FB1) : const Color(0xFFD9366F);
      case '知乎':
        return dark ? const Color(0xFF7FB2FF) : const Color(0xFF1D6FE0);
      case '小红书':
        return dark ? const Color(0xFFFF8A9A) : const Color(0xFFE0243C);
      case '贴吧':
        return dark ? const Color(0xFF8FBEFF) : const Color(0xFF2F6FD8);
      case '小黑盒':
        return dark ? const Color(0xFFFFB27A) : const Color(0xFFC8611A);
      case '微博':
        return dark ? const Color(0xFFFF9A8A) : const Color(0xFFC92A2A);
      default:
        return dark ? const Color(0xFFA8B0BB) : const Color(0xFF5F6773);
    }
  }

  @override
  Widget build(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color c = colorOf(platform, dark);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: dark ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: c, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(
            platform,
            maxLines: 1,
            style: TextStyle(
              fontSize: AppTextSize.xs,
              height: 1.35,
              fontWeight: FontWeight.w600,
              color: dark ? c : Color.lerp(c, p.text, 0.15),
            ),
          ),
        ],
      ),
    );
  }
}

/// 页顶/页内横幅：软底 + 图标 + 文本 + 可选动作与关闭。
class CmpBanner extends StatelessWidget {
  const CmpBanner({
    super.key,
    required this.message,
    this.tone = CmpTone.info,
    this.actionLabel,
    this.onAction,
    this.onClose,
    this.closeTooltip,
    this.icon,
  });

  final String message;
  final CmpTone tone;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onClose;
  final String? closeTooltip;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    final ({Color fg, Color bg}) c = cmpToneColors(p, tone);
    final IconData effectiveIcon = icon ??
        switch (tone) {
          CmpTone.danger => Icons.error_outline,
          CmpTone.warn => Icons.warning_amber_rounded,
          CmpTone.success => Icons.check_circle_outline,
          CmpTone.info => Icons.info_outline,
          CmpTone.primary => Icons.auto_awesome_outlined,
          CmpTone.neutral => Icons.notes_outlined,
        };
    return Container(
      padding: EdgeInsets.fromLTRB(AppSpacing.s3, AppSpacing.s2, onClose == null ? AppSpacing.s3 : 4, AppSpacing.s2),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(AppRadius.xxl),
        border: Border.all(color: c.fg.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: <Widget>[
          Icon(effectiveIcon, size: 18, color: c.fg),
          const SizedBox(width: AppSpacing.s2),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: AppTextSize.bodySm,
                height: AppLineHeight.bodySm / AppTextSize.bodySm,
                color: c.fg,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(foregroundColor: c.fg),
              child: Text(actionLabel!),
            ),
          if (onClose != null)
            IconButton(
              onPressed: onClose,
              tooltip: closeTooltip,
              iconSize: 16,
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close),
              color: c.fg,
            ),
        ],
      ),
    );
  }
}

/// 空态：圆形图标底 + 标题 + 说明 + 可选主/次按钮（按钮由调用方传入以保留 FilledButton 类型）。
class CmpEmptyState extends StatelessWidget {
  const CmpEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.description,
    this.primary,
    this.secondary,
  });

  final IconData icon;
  final String title;
  final String? description;
  final Widget? primary;
  final Widget? secondary;

  @override
  Widget build(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.s6),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: p.primarySoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 28, color: p.primary),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppTextSize.titleSm,
                  fontWeight: FontWeight.w600,
                  color: p.text,
                ),
              ),
              if (description != null && description!.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.s2),
                Text(
                  description!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: AppTextSize.bodySm,
                    height: 1.6,
                    color: p.muted,
                  ),
                ),
              ],
              if (primary != null || secondary != null) ...<Widget>[
                const SizedBox(height: AppSpacing.s4),
                Wrap(
                  spacing: AppSpacing.s2,
                  runSpacing: AppSpacing.s2,
                  alignment: WrapAlignment.center,
                  children: <Widget>[
                    if (primary != null) primary!,
                    if (secondary != null) secondary!,
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 骨架块：静态灰块（surface2），不引入定时器，测试与减少动效场景都安全。
class CmpSkeleton extends StatelessWidget {
  const CmpSkeleton({
    super.key,
    this.width,
    this.height = 14,
    this.radius = AppRadius.lg,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    return Container(
      width: width ?? double.infinity,
      height: height,
      decoration: BoxDecoration(
        color: p.surface2,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// 列表骨架：n 行卡片占位。
class CmpSkeletonList extends StatelessWidget {
  const CmpSkeletonList({super.key, this.rows = 6, this.padding = EdgeInsets.zero});

  final int rows;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    return ListView.separated(
      padding: padding,
      itemCount: rows,
      separatorBuilder: (BuildContext context, int index) =>
          const SizedBox(height: AppSpacing.s2),
      itemBuilder: (BuildContext context, int index) => Container(
        padding: const EdgeInsets.all(AppSpacing.s3),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(AppRadius.xxl),
          border: Border.all(color: p.line),
        ),
        child: Row(
          children: <Widget>[
            const CmpSkeleton(width: 96, height: 64, radius: AppRadius.xl),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const CmpSkeleton(height: 14),
                  const SizedBox(height: AppSpacing.s2),
                  CmpSkeleton(width: index.isEven ? 180 : 140, height: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 品牌标：红色圆角方块 + 白色书签图标（侧栏与登录页共用）。
class CmpLogoMark extends StatelessWidget {
  const CmpLogoMark({super.key, this.size = 32});

  final double size;

  @override
  Widget build(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[p.primary, p.primaryHover],
        ),
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Icon(Icons.bookmark_rounded, size: size * 0.56, color: Colors.white),
    );
  }
}

/// 详情页字段行：左侧标签（muted）+ 右侧值（text，可换行）。
class CmpFieldRow extends StatelessWidget {
  const CmpFieldRow({super.key, required this.label, required this.value, this.icon});

  final String label;
  final String value;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(icon, size: 15, color: p.muted),
            ),
            const SizedBox(width: 6),
          ],
          SizedBox(
            width: 76,
            child: Text(
              label,
              style: TextStyle(fontSize: AppTextSize.bodySm, color: p.muted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: AppTextSize.bodySm,
                height: AppLineHeight.bodySm / AppTextSize.bodySm,
                color: p.text,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 统计数值块：大数字 + 标签。
class CmpStatBlock extends StatelessWidget {
  const CmpStatBlock({super.key, required this.label, required this.value, this.tone});

  final String label;
  final String value;
  final CmpTone? tone;

  @override
  Widget build(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    final Color fg = tone == null ? p.text : cmpToneColors(p, tone!).fg;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          value,
          style: TextStyle(
            fontSize: AppTextSize.title,
            height: AppLineHeight.title / AppTextSize.title,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
            color: fg,
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(fontSize: AppTextSize.sm, color: p.muted)),
      ],
    );
  }
}