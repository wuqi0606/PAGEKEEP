/// CMP-24 dialog 确认弹窗 + toast 轻提示。
///
/// dialog 依据 ui-qa CMP-24 与 a11y §3.2/§3.4：遮罩 + 焦点锁（Tab 首尾循环）；
/// 关闭后回触发元素；危险操作默认焦点在「取消」（破坏性确认）；Esc 关闭。
/// toast 依据 a11y：不抢焦点、aria-live polite 播报（PC 底部居中深底胶囊）。
library;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'cmp_buttons.dart';

/// 确认弹窗。文字全部参数传入（标题/正文/确认/取消）。
class CmpConfirmDialog extends StatelessWidget {
  /// 创建弹窗。[danger] = true 时确认按钮用危险样式。
  const CmpConfirmDialog({
    super.key,
    required this.title,
    required this.body,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.onConfirm,
    required this.onCancel,
    this.danger = false,
    this.confirmAutofocus = false,
  });

  /// 标题。
  final String title;

  /// 正文。
  final String body;

  /// 确认按钮文字。
  final String confirmLabel;

  /// 取消按钮文字。
  final String cancelLabel;

  /// 确认回调。
  final VoidCallback onConfirm;

  /// 取消回调。
  final VoidCallback onCancel;

  /// 是否危险操作（确认按钮 danger 样式）。
  final bool danger;

  /// 确认按钮是否自动聚焦（缺省焦点在取消——破坏性确认口径）。
  final bool confirmAutofocus;

  /// 打开弹窗（showDialog 自带遮罩与焦点锁：Tab 首尾循环为
  /// TraversalEdgeBehavior.closedLoop；关闭后焦点回触发元素由
  /// Navigator 路由恢复；Esc 经 PopScope 由路由处理）。
  Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierColor: cmpPaletteOf(context).overlay,
      builder: (BuildContext context) => this,
    );
  }

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    return AlertDialog(
      backgroundColor: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        side: BorderSide(color: palette.line),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: AppTextSize.titleSm,
          height: AppLineHeight.titleSm / AppTextSize.titleSm,
          fontWeight: FontWeight.w600,
          color: palette.text,
        ),
      ),
      content: Text(
        body,
        style: TextStyle(
          fontSize: AppTextSize.bodySm,
          height: AppLineHeight.bodySm / AppTextSize.bodySm,
          color: palette.text,
        ),
      ),
      actions: <Widget>[
        // 破坏性确认：默认焦点在「取消」（a11y §3.2 第 7 条）。
        // 按钮按下先关弹窗（CMP-24「关闭后回触发元素」由路由恢复焦点），
        // 再执行回调，回调可安全弹后续层（如 toast）。
        CmpButton(
          label: cancelLabel,
          onPressed: () {
            Navigator.of(context).pop();
            onCancel();
          },
          autofocus: !confirmAutofocus,
        ),
        CmpButton(
          label: confirmLabel,
          onPressed: () {
            Navigator.of(context).pop();
            onConfirm();
          },
          variant: danger ? CmpButtonVariant.danger : CmpButtonVariant.primary,
          autofocus: confirmAutofocus,
        ),
      ],
    );
  }
}

/// toast 轻提示：不抢焦点，aria-live polite 播报。
///
/// 用 [ScaffoldMessenger.showSnackBar] 的自定义形态实现：底部居中、
/// 圆角 pill、深底白字（visual §4.7 PC：底 #111827 字白，来自令牌
/// 中性色阶 900）、2 秒。文字由参数传入。
class CmpToast {
  CmpToast._();

  /// 显示 toast（2 秒；不抢焦点）。
  static void show(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Semantics(
            liveRegion: true,
            label: message,
            child: Text(
              message,
              style: TextStyle(fontSize: AppTextSize.sm, color: Colors.white),
            ),
          ),
          backgroundColor: const Color(0xFF111827),
          behavior: SnackBarBehavior.floating,
          width: 280,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          duration: const Duration(seconds: 2),
          elevation: 0,
        ),
      );
  }
}
