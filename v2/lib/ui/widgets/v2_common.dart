/// V2 Fluent 视觉通用件：品牌标、圆角卡片、平台徽标与空态。
library;

import 'dart:async';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';

import 'package:bookmarkhub_android/domain/platform/platform.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_icons.dart';

/// 品牌红底书签标。
class V2Logo extends StatelessWidget {
  const V2Logo({super.key, this.size = 30});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/brand/app_icon.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
    );
  }
}

/// 支持登录的平台统一使用官方图标；其他来源退回通用收藏图标，不再用文字代替。
String? v2PlatformAsset(String platformKey, String platform) {
  if (platformKey == platformZhihu || platform == '知乎') {
    return 'assets/platforms/zhihu.png';
  }
  if (platformKey == platformXiaoheihe || platform == '小黑盒') {
    return 'assets/platforms/xiaoheihe.png';
  }
  if (platformKey == platformBilibili || platform == 'B站') {
    return 'assets/platforms/bilibili.png';
  }
  if (platformKey == platformXiaohongshu || platform == '小红书') {
    return 'assets/platforms/xiaohongshu.png';
  }
  return null;
}

/// 白色圆角卡片：细边框 + 轻阴影，首页列表与各页统一。
class V2Card extends StatelessWidget {
  const V2Card({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.radius = 16,
    this.color,
    this.borderColor,
    this.clipBehavior = Clip.antiAlias,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final Color? borderColor;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    final BorderRadius radiusShape = BorderRadius.circular(radius);
    final Widget body = Container(
      decoration: BoxDecoration(
        color: color ?? p.surface,
        borderRadius: radiusShape,
        border: Border.all(color: borderColor ?? p.border),
      ),
      clipBehavior: clipBehavior,
      child: Padding(padding: padding, child: child),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radiusShape,
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 18,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: body,
    );
  }
}

/// 平台配色（徽标底色）。
Color v2PlatformColor(String platformKey, String platform) {
  switch (platformKey) {
    case 'zhihu':
      return const Color(0xFF1677FF);
    case 'xiaoheihe':
      return const Color(0xFFD9552F);
    case 'bilibili':
      return const Color(0xFFFB7299);
    case 'xiaohongshu':
      return const Color(0xFFFF2442);
    case 'tieba':
      return const Color(0xFF3385FF);
    case 'browser':
      return const Color(0xFF475569);
    default:
      if (platform == '知乎') return const Color(0xFF1677FF);
      if (platform == '小黑盒') return const Color(0xFFD9552F);
      return const Color(0xFF475569);
  }
}

/// 平台小徽标：圆角方块 + 单字。
class V2PlatformBadge extends StatelessWidget {
  const V2PlatformBadge({
    super.key,
    required this.platformKey,
    required this.platform,
    this.size = 18,
  });

  final String platformKey;
  final String platform;
  final double size;

  @override
  Widget build(BuildContext context) {
    final String? asset = v2PlatformAsset(platformKey, platform);
    if (asset != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.28),
        child: Image.asset(
          asset,
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
          errorBuilder: (_, _, _) => _fallbackBadge(),
        ),
      );
    }
    return _fallbackBadge();
  }

  Widget _fallbackBadge() {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: v2PlatformColor(platformKey, platform),
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Icon(
        V2Icons.globe,
        size: size * 0.58,
        color: const Color(0xFFFFFFFF),
      ),
    );
  }
}

/// 二级页面页头：大标题 + 说明 + 右侧操作区。
class V2PageHeader extends StatelessWidget {
  const V2PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const <Widget>[],
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    final bool canPop = Navigator.of(context).canPop();
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          if (canPop) ...<Widget>[
            IconButton(
              key: const ValueKey<String>('app-bar-back'),
              onPressed: () => Navigator.of(context).maybePop(),
              icon: Icon(V2Icons.back, size: 18, color: p.text),
            ),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: p.text,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    style: TextStyle(fontSize: 13, color: p.muted),
                  ),
                ],
              ],
            ),
          ),
          if (actions.isNotEmpty) ...<Widget>[
            const SizedBox(width: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: actions,
            ),
          ],
        ],
      ),
    );
  }
}

/// 通用分组卡片：可选标题 + 内容，统一圆角与内边距。
class V2SectionCard extends StatelessWidget {
  const V2SectionCard({
    super.key,
    this.title,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final String? title;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    return V2Card(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (title != null) ...<Widget>[
            Text(
              title!,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: p.text,
              ),
            ),
            const SizedBox(height: 12),
          ],
          child,
        ],
      ),
    );
  }
}

/// 设置/更多类页面的一行入口：图标、标题、说明与右侧操作。
class V2SettingRow extends StatefulWidget {
  const V2SettingRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.danger = false,
    this.color,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool danger;
  final Color? color;

  @override
  State<V2SettingRow> createState() => _V2SettingRowState();
}

class _V2SettingRowState extends State<V2SettingRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    final Color accent = widget.danger ? p.danger : (widget.color ?? p.primary);
    final Widget content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 11),
      child: Row(
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Icon(widget.icon, size: 18, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  widget.title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: widget.danger ? p.danger : p.text,
                  ),
                ),
                if (widget.subtitle != null &&
                    widget.subtitle!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    widget.subtitle!,
                    style: TextStyle(fontSize: 12, color: p.muted),
                  ),
                ],
              ],
            ),
          ),
          if (widget.trailing != null)
            widget.trailing!
          else if (widget.onTap != null)
            Icon(V2Icons.chevronRight, size: 14, color: p.muted),
        ],
      ),
    );
    if (widget.onTap == null) return content;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          decoration: BoxDecoration(
            color: _hover ? p.hover : const Color(0x00000000),
            borderRadius: BorderRadius.circular(10),
          ),
          child: content,
        ),
      ),
    );
  }
}

/// 细边框小胶囊标签。
class V2Pill extends StatelessWidget {
  const V2Pill({
    super.key,
    required this.label,
    this.color,
    this.background,
    this.icon,
  });

  final String label;
  final Color? color;
  final Color? background;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    final Color fg = color ?? p.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background ?? fg.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// 新的空态 / 错误态组件（图标 + 标题 + 描述 + 可选按钮）。
class V2EmptyState extends StatelessWidget {
  const V2EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.description,
    this.action,
    this.primary,
    this.secondary,
  });

  final IconData icon;
  final String title;
  final String? description;
  final Widget? action;
  final Widget? primary;
  final Widget? secondary;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.s8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: p.surface,
                shape: BoxShape.circle,
                border: Border.all(color: p.border),
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 26, color: p.muted),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: p.text,
              ),
            ),
            if (description != null && description!.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.s2),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Text(
                  description!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.6,
                    color: p.textSecondary,
                  ),
                ),
              ),
            ],
            if (action != null) ...<Widget>[
              const SizedBox(height: AppSpacing.s5),
              action!,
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
    );
  }
}

/// 语义色调（V2 暖白体系）。
enum V2Tone { neutral, primary, info, success, warn, danger }

/// 取某色调的前景/背景。
({Color fg, Color bg}) v2ToneColors(V2Palette p, V2Tone tone) {
  switch (tone) {
    case V2Tone.primary:
      return (fg: p.primary, bg: p.primarySoft);
    case V2Tone.info:
      return (fg: p.info, bg: p.infoSoft);
    case V2Tone.success:
      return (fg: p.success, bg: p.successSoft);
    case V2Tone.warn:
      return (fg: p.warning, bg: p.warningSoft);
    case V2Tone.danger:
      return (fg: p.danger, bg: p.dangerSoft);
    case V2Tone.neutral:
      return (fg: p.muted, bg: p.surfaceAlt);
  }
}

/// 标签预设色（低饱和八色，亮暗共用）。
const List<Color> v2TagPresetColors = <Color>[
  Color(0xFFB42318),
  Color(0xFFC2410C),
  Color(0xFFB45309),
  Color(0xFF15803D),
  Color(0xFF0F766E),
  Color(0xFF1D4ED8),
  Color(0xFF4F46E5),
  Color(0xFF475569),
];

/// 居中内容容器：最大宽 + 自适应留白。
class V2PageBody extends StatelessWidget {
  const V2PageBody({
    super.key,
    required this.child,
    this.maxWidth = 1120,
    this.padding,
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool narrow = constraints.maxWidth < 600;
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Padding(
              padding:
                  padding ??
                  EdgeInsets.symmetric(
                    horizontal: narrow ? AppSpacing.s4 : AppSpacing.s6,
                    vertical: narrow ? AppSpacing.s3 : AppSpacing.s5,
                  ),
              child: SizedBox(width: double.infinity, child: child),
            ),
          ),
        );
      },
    );
  }
}

/// 分组小标题。
class V2SectionLabel extends StatelessWidget {
  const V2SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s1,
        AppSpacing.s3,
        AppSpacing.s1,
        AppSpacing.s1,
      ),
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

/// 状态角标：软底 + 同色文字。
class V2StatusChip extends StatelessWidget {
  const V2StatusChip({
    super.key,
    required this.label,
    this.tone = V2Tone.neutral,
    this.leading,
  });

  final String label;
  final V2Tone tone;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    final ({Color fg, Color bg}) c = v2ToneColors(p, tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(999),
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

/// 页内横幅：软底 + 图标 + 文本 + 可选动作与关闭。
class V2Banner extends StatelessWidget {
  const V2Banner({
    super.key,
    required this.message,
    this.tone = V2Tone.info,
    this.actionLabel,
    this.onAction,
    this.onClose,
    this.closeTooltip,
    this.icon,
  });

  final String message;
  final V2Tone tone;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onClose;
  final String? closeTooltip;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    final ({Color fg, Color bg}) c = v2ToneColors(p, tone);
    final IconData effectiveIcon =
        icon ??
        switch (tone) {
          V2Tone.danger => V2Icons.errorBadge,
          V2Tone.warn => V2Icons.warning,
          V2Tone.success => V2Icons.checkMark,
          V2Tone.info => V2Icons.info,
          V2Tone.primary => V2Icons.lightbulb,
          V2Tone.neutral => V2Icons.comment,
        };
    return Container(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.s3,
        AppSpacing.s2,
        onClose == null ? AppSpacing.s3 : 4,
        AppSpacing.s2,
      ),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(16),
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
            Button(
              onPressed: onAction,
              style: ButtonStyle(
                foregroundColor: WidgetStatePropertyAll<Color>(c.fg),
                backgroundColor: const WidgetStatePropertyAll<Color>(
                  Color(0x00000000),
                ),
              ),
              child: Text(actionLabel!),
            ),
          if (onClose != null)
            IconButton(
              onPressed: onClose,
              icon: Icon(V2Icons.cancel, size: 14, color: c.fg),
            ),
        ],
      ),
    );
  }
}

/// 统计数值块：大数字 + 标签。
class V2StatBlock extends StatelessWidget {
  const V2StatBlock({
    super.key,
    required this.label,
    required this.value,
    this.tone,
  });

  final String label;
  final String value;
  final V2Tone? tone;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    final Color fg = tone == null ? p.text : v2ToneColors(p, tone!).fg;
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
        Text(
          label,
          style: TextStyle(fontSize: AppTextSize.sm, color: p.muted),
        ),
      ],
    );
  }
}

/// 全局轻提示：自绘浮层 + 可取消定时器，不依赖 Material Scaffold/SnackBar。
void showV2Toast(
  BuildContext context,
  String message, {
  V2Tone tone = V2Tone.neutral,
}) {
  final OverlayState overlay = Overlay.of(context, rootOverlay: true);
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (BuildContext context) =>
        _V2ToastEntry(entry: entry, message: message, tone: tone),
  );
  overlay.insert(entry);
}

class _V2ToastEntry extends StatefulWidget {
  const _V2ToastEntry({
    required this.entry,
    required this.message,
    required this.tone,
  });

  final OverlayEntry entry;
  final String message;
  final V2Tone tone;

  @override
  State<_V2ToastEntry> createState() => _V2ToastEntryState();
}

class _V2ToastEntryState extends State<_V2ToastEntry> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 2), _close);
  }

  void _close() {
    if (widget.entry.mounted) widget.entry.remove();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    final ({Color fg, Color bg}) c = v2ToneColors(p, widget.tone);
    return Positioned(
      left: 16,
      right: 16,
      bottom: 24,
      child: IgnorePointer(
        child: SafeArea(
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 520),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.border),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x1A000000),
                    blurRadius: 16,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    switch (widget.tone) {
                      V2Tone.danger => V2Icons.errorBadge,
                      V2Tone.warn => V2Icons.warning,
                      V2Tone.success => V2Icons.checkMark,
                      V2Tone.info || V2Tone.primary => V2Icons.info,
                      V2Tone.neutral => V2Icons.comment,
                    },
                    size: 16,
                    color: c.fg,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        for (final String line in widget.message.split('\n'))
                          Text(
                            line,
                            style: TextStyle(
                              fontSize: AppTextSize.bodySm,
                              color: p.text,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fluent 按钮样式快捷构造：主色/危险/透明文字按钮。
ButtonStyle v2ButtonStyle({
  Color? background,
  Color? foreground,
  EdgeInsetsGeometry? padding,
  BorderRadius? radius,
}) {
  return ButtonStyle(
    backgroundColor: background == null
        ? null
        : WidgetStatePropertyAll<Color>(background),
    foregroundColor: foreground == null
        ? null
        : WidgetStatePropertyAll<Color>(foreground),
    padding: padding == null
        ? null
        : WidgetStatePropertyAll<EdgeInsetsGeometry>(padding),
    shape: radius == null
        ? null
        : WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(borderRadius: radius),
          ),
  );
}

/// Fluent 原生页面骨架：顶栏 + 内容区，替代 Material Scaffold。
class V2Scaffold extends StatelessWidget {
  const V2Scaffold({
    super.key,
    this.appBar,
    this.body,
    this.backgroundColor,
    this.floatingActionButton,
    this.bottomNavigationBar,
    this.resizeToAvoidBottomInset = true,
  });

  final PreferredSizeWidget? appBar;
  final Widget? body;
  final Color? backgroundColor;
  final Widget? floatingActionButton;
  final Widget? bottomNavigationBar;
  final bool resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    return _V2EscBack(
      child: ColoredBox(
        color: backgroundColor ?? p.bg,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (appBar != null) appBar!,
              Expanded(
                child: Stack(
                  children: <Widget>[
                    if (body != null) Positioned.fill(child: body!),
                    if (floatingActionButton != null)
                      Positioned(
                        right: 24,
                        bottom: 24,
                        child: floatingActionButton!,
                      ),
                  ],
                ),
              ),
              if (bottomNavigationBar != null) bottomNavigationBar!,
            ],
          ),
        ),
      ),
    );
  }
}

/// 全局 Esc 返回：当前页面处于路由栈顶且可返回时响应系统 Esc。
class _V2EscBack extends StatefulWidget {
  const _V2EscBack({required this.child});

  final Widget child;

  @override
  State<_V2EscBack> createState() => _V2EscBackState();
}

class _V2EscBackState extends State<_V2EscBack> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        !mounted) {
      return false;
    }
    final ModalRoute<dynamic>? route = ModalRoute.of(context);
    if (route == null || !route.isCurrent) return false;
    final NavigatorState navigator = Navigator.of(context);
    if (!navigator.canPop()) return false;
    navigator.maybePop();
    return true;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Fluent 原生顶栏，配合 [V2Scaffold] 使用。
class V2AppBar extends StatelessWidget implements PreferredSizeWidget {
  const V2AppBar({
    super.key,
    this.title,
    this.actions,
    this.leading,
    this.bottom,
    this.backgroundColor,
    this.surfaceTintColor,
    this.elevation,
    this.centerTitle = false,
  });

  final Widget? title;
  final List<Widget>? actions;
  final Widget? leading;
  final PreferredSizeWidget? bottom;
  final Color? backgroundColor;
  final Color? surfaceTintColor;
  final double? elevation;
  final bool centerTitle;

  double get _height => 56 + (bottom?.preferredSize.height ?? 0);

  @override
  Size get preferredSize => Size.fromHeight(_height);

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    final Widget? effectiveLeading =
        leading ??
        (Navigator.of(context).canPop()
            ? IconButton(
                key: const ValueKey<String>('app-bar-back'),
                onPressed: () => Navigator.of(context).maybePop(),
                icon: Icon(V2Icons.back, size: 18, color: p.text),
              )
            : null);
    return Container(
      color: backgroundColor ?? p.bg,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            height: 56,
            child: Row(
              children: <Widget>[
                if (effectiveLeading != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: effectiveLeading,
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Align(
                    alignment: centerTitle
                        ? Alignment.center
                        : Alignment.centerLeft,
                    child: DefaultTextStyle(
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: p.text,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      child: title ?? const SizedBox.shrink(),
                    ),
                  ),
                ),
                if (actions != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: actions!,
                    ),
                  ),
              ],
            ),
          ),
          if (bottom != null) bottom!,
        ],
      ),
    );
  }
}

/// Fluent 原生可点击区域：悬停底色 + 手型光标，替代 Material InkWell。
class V2Pressable extends StatefulWidget {
  const V2Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.hoverColor,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color? hoverColor;

  @override
  State<V2Pressable> createState() => _V2PressableState();
}

class _V2PressableState extends State<V2Pressable> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    return MouseRegion(
      cursor: widget.onTap == null
          ? SystemMouseCursors.basic
          : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: ColoredBox(
          color: _hover
              ? (widget.hoverColor ?? p.hover)
              : const Color(0x00000000),
          child: widget.child,
        ),
      ),
    );
  }
}

/// 细线分隔：替代 Material Divider（Fluent Divider 不支持 height/thickness 直传）。
class V2Divider extends StatelessWidget {
  const V2Divider({super.key, this.height = 1, this.thickness = 1, this.color});

  final double height;
  final double thickness;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    return SizedBox(
      height: height,
      child: Center(
        child: Container(height: thickness, color: color ?? p.divider),
      ),
    );
  }
}

/// Fluent 下拉菜单按钮：任意触发器 + MenuFlyout 选项列表。
class V2MenuButton<T> extends StatelessWidget {
  const V2MenuButton({
    super.key,
    required this.child,
    required this.items,
    required this.onSelected,
  });

  final Widget child;
  final List<({T value, Widget child})> items;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return DropDownButton(
      items: <MenuFlyoutItemBase>[
        for (final ({T value, Widget child}) item in items)
          MenuFlyoutItem(
            text: item.child,
            onPressed: () => onSelected(item.value),
          ),
      ],
      buttonBuilder: (BuildContext context, VoidCallback? onOpen) =>
          V2Pressable(onTap: onOpen, child: child),
    );
  }
}

/// V2 统一 ContentDialog 样式：白底、圆角、细边框与宽松内边距。
ContentDialogThemeData v2DialogStyle(V2Palette p, {double radius = 16}) {
  return ContentDialogThemeData(
    padding: const EdgeInsets.all(20),
    titlePadding: const EdgeInsets.only(bottom: 14),
    bodyPadding: EdgeInsets.zero,
    actionsPadding: const EdgeInsets.only(top: 16),
    actionsSpacing: 8,
    decoration: BoxDecoration(
      color: p.surface,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: p.border),
    ),
  );
}

/// 下拉刷新监听：Fluent 无内置 RefreshIndicator，用顶部过滚动通知触发刷新。
class V2RefreshListener extends StatefulWidget {
  const V2RefreshListener({
    super.key,
    required this.onRefresh,
    required this.child,
  });

  final Future<void> Function() onRefresh;
  final Widget child;

  @override
  State<V2RefreshListener> createState() => _V2RefreshListenerState();
}

class _V2RefreshListenerState extends State<V2RefreshListener> {
  bool _triggered = false;

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: (ScrollNotification notification) {
        if (notification is ScrollStartNotification) {
          _triggered = false;
        } else if (notification is OverscrollNotification &&
            !_triggered &&
            notification.metrics.pixels <= 0 &&
            notification.overscroll.abs() > 4) {
          _triggered = true;
          widget.onRefresh();
        }
        return false;
      },
      child: widget.child,
    );
  }
}
