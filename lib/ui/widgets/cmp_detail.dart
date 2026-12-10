/// CMP-13 detail 详情 + CMP-20 shareSheet 分享菜单。
///
/// detail 依据 ui-qa CMP-13：封面占位、字段（CMP-05 注入）、操作行（CMP-19
/// 注入）；安卓抽屉 70% 高可上拉为页面层职责，本组件提供内容骨架。
/// shareSheet 依据 CMP-20：遮罩可关闭；PC 复制链接（toast 由调用方触发）；
/// 安卓底部面板（选项列表参数传入，圆角 12、每项高 44）。
library;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'cmp_item_card.dart';

/// 详情内容骨架。
class CmpDetail extends StatelessWidget {
  /// 创建详情。[fields] 用 CmpFieldGroup；[ops] 用 CmpOpButton 行。
  const CmpDetail({
    super.key,
    required this.title,
    this.metaText,
    this.thumbnail,
    this.coverUrl,
    this.fields,
    this.ops,
  });

  /// 详情标题。
  final String title;

  /// 作者与来源信息。
  final String? metaText;

  /// 封面组件（优先于 [coverUrl]；为空时按 [coverUrl] 加载网络图，空值回退占位）。
  final Widget? thumbnail;

  /// 封面地址（#85 M11）：[thumbnail] 为空时加载网络图，空值/失败回退占位块。
  final String? coverUrl;

  /// 字段组。
  final Widget? fields;

  /// 操作行。
  final Widget? ops;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    return Semantics(
      container: true,
      label: title,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              thumbnail ??
                  CmpCoverThumbnail(url: coverUrl, size: const Size(92, 58)),
              const SizedBox(width: AppSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTextSize.titleSm,
                        height: AppLineHeight.titleSm / AppTextSize.titleSm,
                        fontWeight: FontWeight.w600,
                        color: palette.text,
                      ),
                    ),
                    if (metaText != null)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.s1),
                        child: Text(
                          metaText!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: AppTextSize.sm,
                            color: palette.muted,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (fields != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s3),
              child: fields!,
            ),
          if (ops != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s3),
              child: ops!,
            ),
        ],
      ),
    );
  }
}

/// 分享面板选项。
class CmpShareOption {
  /// 创建选项。
  const CmpShareOption({required this.label, required this.onSelect});

  /// 选项文字（微信/QQ/微博/复制链接由调用方从 copy 传入）。
  final String label;

  /// 选择回调。
  final VoidCallback onSelect;
}

/// 安卓底部分享面板（CMP-20）。[showModalBottomSheet] 由调用方触发。
class CmpShareSheet extends StatelessWidget {
  /// 创建分享面板。
  const CmpShareSheet({super.key, required this.options});

  /// 选项（安卓 4 项：微信、QQ、微博、复制链接）。
  final List<CmpShareOption> options;

  /// 打开面板（底部弹出、遮罩点击关闭、上部圆角 12）。
  Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) => this,
    );
  }

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    return Semantics(
      container: true,
      label: 'share sheet',
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s3),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadius.xxl),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final CmpShareOption option in options)
              SizedBox(
                width: double.infinity,
                height: AppHitTarget.android,
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    option.onSelect();
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: palette.text,
                    side: BorderSide(color: palette.line),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    alignment: Alignment.centerLeft,
                  ),
                  child: Text(
                    option.label,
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
    );
  }
}
