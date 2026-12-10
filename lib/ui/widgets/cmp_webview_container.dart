/// CMP-11 webview 内嵌网页容器（三态骨架）。
///
/// 依据 ui-qa CMP-11：加载 / 失败 / 离线三态；URL 栏不遮挡内容。
/// 本卡实现状态容器与 CMP-07 进度条接线；真实 WebView（flutter_inappwebview）
/// 属 P-04 页面实现卡——本组件通过 [builder] 注入真实网页子树，本卡不引依赖。
/// 文字全部参数传入。
library;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'cmp_item_ops.dart';

/// 容器状态。
enum CmpWebviewState { loading, ready, failed, offline }

/// 内嵌网页容器。
class CmpWebviewContainer extends StatelessWidget {
  /// 创建容器。[child] 仅在 ready 态渲染（真实 WebView 由页面卡注入）。
  const CmpWebviewContainer({
    super.key,
    required this.state,
    required this.loadingLabel,
    this.progressValue,
    this.failedLabel,
    this.retryLabel,
    this.onRetry,
    this.offlineLabel,
    this.child,
  });

  /// 当前状态。
  final CmpWebviewState state;

  /// 加载中文案。
  final String loadingLabel;

  /// 加载进度 0-1（null = 不定）。
  final double? progressValue;

  /// 失败文案。
  final String? failedLabel;

  /// 重试按钮文字。
  final String? retryLabel;

  /// 重试回调。
  final VoidCallback? onRetry;

  /// 离线文案。
  final String? offlineLabel;

  /// 网页内容（ready 态）。
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    return Semantics(
      container: true,
      label: switch (state) {
        CmpWebviewState.loading => loadingLabel,
        CmpWebviewState.failed => failedLabel ?? loadingLabel,
        CmpWebviewState.offline => offlineLabel ?? loadingLabel,
        CmpWebviewState.ready => 'webview',
      },
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: palette.line),
        ),
        child: switch (state) {
          CmpWebviewState.loading => Padding(
            padding: const EdgeInsets.all(AppSpacing.s4),
            child: CmpProgress(label: loadingLabel, value: progressValue),
          ),
          CmpWebviewState.failed => Padding(
            padding: const EdgeInsets.all(AppSpacing.s4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  failedLabel ?? '',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: AppTextSize.bodySm,
                    color: palette.text,
                  ),
                ),
                if (retryLabel != null && onRetry != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.s2),
                    child: OutlinedButton(
                      onPressed: onRetry,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: palette.primary,
                        side: BorderSide(color: palette.primary),
                        minimumSize: const Size(AppHitTarget.pc, 36),
                      ),
                      child: Text(
                        retryLabel!,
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
          CmpWebviewState.offline => Padding(
            padding: const EdgeInsets.all(AppSpacing.s4),
            child: Text(
              offlineLabel ?? '',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: AppTextSize.bodySm,
                color: palette.muted,
              ),
            ),
          ),
          CmpWebviewState.ready => SizedBox(
            width: double.infinity,
            child: child ?? const SizedBox.shrink(),
          ),
        },
      ),
    );
  }
}
