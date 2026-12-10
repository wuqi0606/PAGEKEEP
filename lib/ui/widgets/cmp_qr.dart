/// CMP-10 qr 二维码视图（骨架）。
///
/// 依据 ui-qa CMP-10 与 visual §4.12 qr：二维码图形 + 状态行（180 秒倒计时
/// 与过期态）。本卡实现状态容器：[qrData] 非空渲染占位方块（真实二维码
/// 图形生成属 P-03 页面实现卡，需二维码库或平台通道）；[expired] = true
/// 时置灰并显示重新生成入口。文字全部参数传入。
library;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// 二维码视图。
class CmpQrView extends StatelessWidget {
  /// 创建二维码视图。
  const CmpQrView({
    super.key,
    required this.statusLabel,
    this.qrData,
    this.expired = false,
    this.expiredHint,
    this.regenerateLabel,
    this.onRegenerate,
    this.countdownText,
  });

  /// 状态行文字（如「等待扫码 · 剩余 120 秒」）。
  final String statusLabel;

  /// 二维码数据（null 或 expired 时渲染灰色占位）。
  final String? qrData;

  /// 是否已过期（置灰 + 重新生成入口）。
  final bool expired;

  /// 过期提示文字。
  final String? expiredHint;

  /// 重新生成按钮文字。
  final String? regenerateLabel;

  /// 重新生成回调。
  final VoidCallback? onRegenerate;

  /// 倒计时文字（状态行旁）。
  final String? countdownText;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    final Color blockColor = expired || qrData == null
        ? palette.surface2
        : palette.text;
    return Semantics(
      container: true,
      label: statusLabel,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 180,
            height: 180,
            decoration: BoxDecoration(
              color: blockColor.withValues(alpha: expired ? 0.4 : 1),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: palette.line),
            ),
            alignment: Alignment.center,
            child: expired || qrData == null
                ? Icon(Icons.qr_code_2, size: 48, color: palette.muted)
                : const SizedBox.shrink(),
          ),
          const SizedBox(height: AppSpacing.s2),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Flexible(
                child: Text(
                  expired ? (expiredHint ?? statusLabel) : statusLabel,
                  style: TextStyle(
                    fontSize: AppTextSize.bodySm,
                    color: expired ? palette.warn : palette.text,
                  ),
                ),
              ),
              if (countdownText != null && !expired)
                Padding(
                  padding: const EdgeInsets.only(left: AppSpacing.s1),
                  child: Text(
                    countdownText!,
                    style: TextStyle(
                      fontSize: AppTextSize.bodySm,
                      color: palette.muted,
                    ),
                  ),
                ),
            ],
          ),
          if (expired && regenerateLabel != null && onRegenerate != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s2),
              child: OutlinedButton(
                onPressed: onRegenerate,
                style: OutlinedButton.styleFrom(
                  foregroundColor: palette.primary,
                  side: BorderSide(color: palette.primary),
                  minimumSize: const Size(AppHitTarget.pc, 36),
                ),
                child: Text(
                  regenerateLabel!,
                  style: TextStyle(
                    fontSize: AppTextSize.body,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
