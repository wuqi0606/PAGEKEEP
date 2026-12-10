/// 收藏箱域页面共用的小组件：来源/状态角标、可用筛选项、条目操作行、部分结果
/// 横幅、加载骨架、关键词高亮。
///
/// 这些只在本域复用（CMP 组件库不动）：颜色、字号、行高、圆角全部取自
/// `ui/theme/tokens.dart`，主题取自 [cmpPaletteOf]；文案仍由调用方按 key 传入。
library;

import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/ui/cmp_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'collect_copy.dart';

/// 中性信息角标（来源类型、平台）：surface2 底 + muted 字，高 20 圆角 pill。
class CollectMetaChip extends StatelessWidget {
  /// 创建角标。
  const CollectMetaChip({super.key, required this.text});

  /// 角标文字。
  final String text;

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
        text,
        style: TextStyle(
          fontSize: AppTextSize.xs,
          height: AppLineHeight.xs / AppTextSize.xs,
          color: palette.muted,
        ),
      ),
    );
  }
}

/// 可选中的筛选项（全部 / 收藏 / 点赞 / 书签 / 平台）。
///
/// 选中用 primarySoft 底 + primary 描边 + 文字加粗，语义上同时给
/// `selected`（不只靠颜色）。
class CollectFilterChip extends StatelessWidget {
  /// 创建筛选项。
  const CollectFilterChip({
    super.key,
    required this.label,
    required this.selected,
    this.onTap,
    this.icon,
  });

  /// 文字。
  final String label;

  /// 是否选中。
  final bool selected;

  /// 点击回调（[onTap] 为空时只展示不响应）。
  final VoidCallback? onTap;

  /// 前置图标（排序方向等；为空时只显示文字）。
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    final Widget body = Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s3),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? palette.primarySoft : palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: selected ? palette.primary : palette.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(
              icon,
              size: 16,
              color: selected ? palette.primary : palette.text,
            ),
            const SizedBox(width: AppSpacing.s1),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: AppTextSize.sm,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              color: selected ? palette.primary : palette.text,
            ),
          ),
        ],
      ),
    );
    return Semantics(
      button: onTap != null,
      selected: selected,
      label: label,
      child: CmpFocusable(
        onActivated: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: InkWell(
          onTap: onTap,
          canRequestFocus: false,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: body,
        ),
      ),
    );
  }
}

/// 条目操作行（CMP-19）：收藏 / 点赞按状态与写能力出现，分享始终在。
///
/// 待确认的维度不显示可点的操作，而是「回滚后的按钮 + 待确认角标 + 重新检查」
/// （一次路由结果未知就只人工重查，不自动重试）。
class CollectEntryOps extends StatelessWidget {
  /// 创建操作行。
  const CollectEntryOps({
    super.key,
    required this.copy,
    required this.items,
    required this.offline,
    required this.writeCapable,
    this.pendingActions = const <WriteAction>{},
    this.onWrite,
    this.onShare,
    this.onRecheck,
  });

  /// 文案表。
  final CollectCopy copy;

  /// 同一条内容的所有来源行（收藏 / 点赞各算一个维度）。
  final List<Item> items;

  /// 是否离线（写入口禁用，点击给轻提示）。
  final bool offline;

  /// 该平台是否有写能力。
  final bool writeCapable;

  /// 结果未知（待确认）的动作集合。
  final Set<WriteAction> pendingActions;

  /// 写操作回调：参数为（条目行、动作）。
  final void Function(Item item, WriteAction action)? onWrite;

  /// 分享回调（PC 复制链接 / 安卓系统分享）。
  final VoidCallback? onShare;

  /// 「重新检查」回调（参数为待确认的那一行）。
  final void Function(Item item, WriteAction action)? onRecheck;

  void _showOfflineToast(BuildContext context) {
    CmpToast.show(context, copy.text('toast.offline_write'));
  }

  @override
  Widget build(BuildContext context) {
    final Item? favoriteRow = _firstWhere(items, SourceType.favorite);
    final Item? likeRow = _firstWhere(items, SourceType.like);
    final List<Widget> children = <Widget>[];

    if (writeCapable && favoriteRow != null) {
      final WriteAction onAction = favoriteRow.favoriteState == StateValue.on
          ? WriteAction.favoriteOff
          : WriteAction.favoriteOn;
      final WriteAction offAction = favoriteRow.favoriteState == StateValue.on
          ? WriteAction.favoriteOn
          : WriteAction.favoriteOff;
      children.add(
        pendingActions.contains(onAction) || pendingActions.contains(offAction)
            ? CmpPendingOps(
                opLabel: copy.text('status.fav'),
                pendingText: copy.text('status.pending'),
                recheckLabel: copy.text('fail.recheck'),
                onRecheck: onRecheck == null
                    ? null
                    : () => onRecheck!(favoriteRow, offAction),
              )
            : CmpOpButton(
                label: copy.text('status.fav'),
                state: offline
                    ? CmpOpState.disabled
                    : (favoriteRow.favoriteState == StateValue.on
                          ? CmpOpState.active
                          : CmpOpState.idle),
                ariaPressed: favoriteRow.favoriteState == StateValue.on,
                onTap: onWrite == null
                    ? null
                    : () => onWrite!(favoriteRow, onAction),
                onDisabledTap: offline
                    ? () => _showOfflineToast(context)
                    : null,
              ),
      );
    }

    if (writeCapable && likeRow != null) {
      final WriteAction onAction = likeRow.likeState == StateValue.on
          ? WriteAction.likeOff
          : WriteAction.likeOn;
      final WriteAction offAction = likeRow.likeState == StateValue.on
          ? WriteAction.likeOn
          : WriteAction.likeOff;
      children.add(
        pendingActions.contains(onAction) || pendingActions.contains(offAction)
            ? CmpPendingOps(
                opLabel: copy.text('status.like'),
                pendingText: copy.text('status.pending'),
                recheckLabel: copy.text('fail.recheck'),
                onRecheck: onRecheck == null
                    ? null
                    : () => onRecheck!(likeRow, offAction),
              )
            : CmpOpButton(
                label: copy.text('status.like'),
                state: offline
                    ? CmpOpState.disabled
                    : (likeRow.likeState == StateValue.on
                          ? CmpOpState.active
                          : CmpOpState.idle),
                ariaPressed: likeRow.likeState == StateValue.on,
                onTap: onWrite == null
                    ? null
                    : () => onWrite!(likeRow, onAction),
                onDisabledTap: offline
                    ? () => _showOfflineToast(context)
                    : null,
              ),
      );
    }

    children.add(
      CmpOpButton(
        label: copy.text('status.share'),
        state: CmpOpState.idle,
        onTap: onShare,
      ),
    );

    return Wrap(
      spacing: AppSpacing.s2,
      runSpacing: AppSpacing.s1,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: children,
    );
  }

  static Item? _firstWhere(List<Item> items, SourceType sourceType) {
    for (final Item item in items) {
      if (item.sourceType == sourceType) {
        return item;
      }
    }
    return null;
  }
}

/// 「部分结果」横幅：状态角标 + 说明文字（截断时显示，说明只同步了一部分）。
class CollectPartialBanner extends StatelessWidget {
  /// 创建横幅。
  const CollectPartialBanner({
    super.key,
    required this.copy,
    required this.info,
  });

  /// 文案表。
  final CollectCopy copy;

  /// 截断说明。
  final CollectTruncation info;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    final String detail = copy.text('fail.truncated', <String, Object?>{
      'count': info.total,
      'n': info.synced,
    });
    return Semantics(
      container: true,
      label: '${copy.text('status.partial')} $detail',
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s3),
        decoration: BoxDecoration(
          color: palette.warnSoft,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(color: palette.warn),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            CmpStatusChip(
              tone: CmpChipTone.partial,
              text: copy.text('status.partial'),
            ),
            const SizedBox(width: AppSpacing.s2),
            Expanded(
              child: Text(
                detail,
                style: TextStyle(
                  fontSize: AppTextSize.bodySm,
                  height: AppLineHeight.bodySm / AppTextSize.bodySm,
                  color: palette.text,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 加载骨架：三张占位卡片（灰块），不闪空白、不弹进度框。
class CollectSkeletonList extends StatelessWidget {
  /// 创建骨架。
  const CollectSkeletonList({super.key});

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    Widget bar(double widthFactor) => FractionallySizedBox(
      widthFactor: widthFactor,
      child: Container(
        height: 12,
        decoration: BoxDecoration(
          color: palette.surface2,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
      ),
    );
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),
      itemCount: 3,
      itemBuilder: (BuildContext context, int index) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.s2),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(AppRadius.xl),
            border: Border.all(color: palette.line),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 92,
                height: 58,
                decoration: BoxDecoration(
                  color: palette.surface2,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
              ),
              const SizedBox(width: AppSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    bar(0.9),
                    const SizedBox(height: AppSpacing.s2),
                    bar(0.55),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 关键词高亮文本：命中的子串用 primary 色加粗，其余原样式。
class CollectHighlightedText extends StatelessWidget {
  /// 创建高亮文本。
  const CollectHighlightedText({
    super.key,
    required this.text,
    required this.highlight,
    required this.style,
    this.highlightStyle,
    this.maxLines,
  });

  /// 原文。
  final String text;

  /// 关键词（大小写不敏感；空串时不高亮）。
  final String highlight;

  /// 常规样式。
  final TextStyle style;

  /// 高亮样式（为空时在 [style] 上加 primary 色与粗体）。
  final TextStyle? highlightStyle;

  /// 最多行数（超出省略）。
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    final String needle = highlight.trim().toLowerCase();
    if (needle.isEmpty) {
      return Text(
        text,
        style: style,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
      );
    }
    final String haystack = text.toLowerCase();
    final List<TextSpan> spans = <TextSpan>[];
    int cursor = 0;
    while (true) {
      final int hit = haystack.indexOf(needle, cursor);
      if (hit < 0) {
        spans.add(TextSpan(text: text.substring(cursor)));
        break;
      }
      if (hit > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, hit)));
      }
      spans.add(
        TextSpan(
          text: text.substring(hit, hit + needle.length),
          style:
              highlightStyle ??
              style.copyWith(
                color: palette.primary,
                fontWeight: FontWeight.w600,
              ),
        ),
      );
      cursor = hit + needle.length;
    }
    return Text.rich(
      TextSpan(style: style, children: spans),
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
    );
  }
}
