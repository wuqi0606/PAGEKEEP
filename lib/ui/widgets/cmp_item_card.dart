/// CMP-17 items 条目卡片。
///
/// 依据 ui-qa CMP-17 与 visual §4.5：缩略图占位、标题（最多两行）、作者与
/// 来源 sm muted 单行省略、徽标（最多两个 +N 合并由调用方控制）、失效整卡
/// 70% 灰显 + 标题中划线、操作行由 [footer] 注入（CMP-19）。
/// PC 悬停底 surface2；安卓按下覆盖 8% 黑。文字与徽标全部参数传入。
library;

import 'package:material_ui/material_ui.dart';

import '../cmp_foundation.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// 条目卡片。
class CmpItemCard extends StatefulWidget {
  /// 创建条目卡片。
  const CmpItemCard({
    super.key,
    required this.title,
    required this.metaText,
    this.thumbnail,
    this.coverUrl,
    this.badges = const <Widget>[],
    this.footer,
    this.onOpen,
    this.gone = false,
    this.selected = false,
    this.selectedMarkLabel = '✓',
  });

  /// 标题（最多两行）。
  final String title;

  /// 作者与来源等次要信息（sm muted 单行省略）。
  final String metaText;

  /// 缩略图组件（优先于 [coverUrl]；都为空渲染占位块）。
  final Widget? thumbnail;

  /// 封面 URL（#85 M11：http/https 地址直接加载网络图，空串/非法地址/
  /// 加载失败回退占位块；[thumbnail] 优先）。
  final String? coverUrl;

  /// 徽标列表（CMP-21 CmpStatusChip / CmpPlatformChip）。
  final List<Widget> badges;

  /// 操作行（CMP-19 CmpOpButton 等）。
  final Widget? footer;

  /// 打开详情回调。
  final VoidCallback? onOpen;

  /// 是否失效（70% 灰显 + 标题中划线）。
  final bool gone;

  /// 是否多选选中（描边 primary 2px + 右上角勾选标记）。
  final bool selected;

  /// 选中标记文字。
  final String selectedMarkLabel;

  @override
  State<CmpItemCard> createState() => _CmpItemCardState();
}

class _CmpItemCardState extends State<CmpItemCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    final CmpDensityKind kind = CmpDensityScope.kindOf(context);
    final bool android = kind == CmpDensityKind.android;
    final double gap = android
        ? AppDensity.androidCardGap
        : AppDensity.pcCardGap;
    final Size thumbSize = android ? const Size(96, 64) : const Size(92, 58);
    final Widget thumb =
        widget.thumbnail ??
        CmpCoverThumbnail(url: widget.coverUrl, size: thumbSize);
    final Widget card = Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(
          color: widget.selected ? palette.primary : palette.line,
          width: widget.selected ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              thumb,
              const SizedBox(width: AppSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      widget.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTextSize.body,
                        height: AppLineHeight.body / AppTextSize.body,
                        fontWeight: FontWeight.w400,
                        color: palette.text,
                        decoration: widget.gone
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s1),
                    Text(
                      widget.metaText,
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
            ],
          ),
          if (widget.badges.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s2),
              child: Wrap(spacing: AppSpacing.s1, children: widget.badges),
            ),
          if (widget.footer != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s2),
              child: widget.footer!,
            ),
        ],
      ),
    );
    return Semantics(
      button: widget.onOpen != null,
      enabled: !widget.gone,
      label: widget.title,
      child: Opacity(
        opacity: widget.gone ? CmpStates.goneOpacity : 1,
        child: Stack(
          children: <Widget>[
            CmpFocusable(
              onActivated: widget.onOpen,
              borderRadius: BorderRadius.circular(AppRadius.xl),
              child: android
                  ? InkWell(
                      onTap: widget.onOpen,
                      // 外层 CmpFocusable 是唯一 tab 停靠点。
                      canRequestFocus: false,
                      borderRadius: BorderRadius.circular(AppRadius.xl),
                      child: card,
                    )
                  : MouseRegion(
                      cursor: widget.onOpen != null
                          ? SystemMouseCursors.click
                          : MouseCursor.defer,
                      onEnter: (_) => setState(() => _hover = true),
                      onExit: (_) => setState(() => _hover = false),
                      child: InkWell(
                        onTap: widget.onOpen,
                        // 外层 CmpFocusable 是唯一 tab 停靠点。
                        canRequestFocus: false,
                        borderRadius: BorderRadius.circular(AppRadius.xl),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppRadius.xl),
                            color: _hover ? palette.surface2 : null,
                          ),
                          child: card,
                        ),
                      ),
                    ),
            ),
            if (widget.selected)
              Positioned(
                top: gap,
                right: gap,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: palette.primary,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    widget.selectedMarkLabel,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: AppTextSize.xs,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 封面缩略图（#85 M11）：有 http(s) 封面时加载网络图；空值、非 http(s)
/// 地址或加载失败都回退占位块（样式与卡片/详情原有占位一致）。
class CmpCoverThumbnail extends StatelessWidget {
  /// 创建缩略图。[url] 允许为空；[size] 同时约束占位块与图片框。
  const CmpCoverThumbnail({super.key, required this.url, required this.size});

  /// 封面地址（null/空串/非 http(s) 渲染占位块）。
  final String? url;

  /// 尺寸（卡片 PC 92×58 / 安卓 96×64，详情 92×58）。
  final Size size;

  @override
  Widget build(BuildContext context) {
    final String? trimmed = url?.trim();
    final Uri? uri = trimmed == null || trimmed.isEmpty
        ? null
        : Uri.tryParse(trimmed);
    final bool loadable =
        uri != null && (uri.scheme == 'http' || uri.scheme == 'https');
    final Widget placeholder = _CoverPlaceholder(size: size);
    if (!loadable) {
      return placeholder;
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Image.network(
        trimmed!,
        width: size.width,
        height: size.height,
        fit: BoxFit.cover,
        // 加载中先占位（frame 为空）；首帧画出来再换成图片。
        frameBuilder: (
          BuildContext context,
          Widget child,
          int? frame,
          bool wasSynchronouslyLoaded,
        ) => wasSynchronouslyLoaded || frame != null ? child : placeholder,
        errorBuilder: (
          BuildContext context,
          Object error,
          StackTrace? stackTrace,
        ) => placeholder,
      ),
    );
  }
}

/// 占位块：surface2 底 + 圆角 + 图片图标（卡片与详情共用）。
class _CoverPlaceholder extends StatelessWidget {
  const _CoverPlaceholder({required this.size});

  final Size size;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    return Container(
      width: size.width,
      height: size.height,
      decoration: BoxDecoration(
        color: palette.surface2,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      alignment: Alignment.center,
      child: Icon(Icons.image_outlined, size: 20, color: palette.muted),
    );
  }
}
