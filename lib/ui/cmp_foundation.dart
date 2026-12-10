/// CMP 组件共享基础：键盘焦点环容器、平台标识、通用枚举。
///
/// 焦点环按 a11y 规范 v0.2 §3.1：2px solid focusRing，offset 2px，
/// 只在键盘导航（focus-visible）时出现；焦点环画在外侧不裁切。
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// 可聚焦容器：包住任意子树，键盘焦点时画 2px focusRing 外环（offset 2px）。
///
/// [onActivated] 非空时容器可获焦并响应 Enter/Space 激活（对应 a11y
/// 「列表整卡 focus-visible」）；[autofocus] 供测试与列表 roving 焦点用。
class CmpFocusable extends StatefulWidget {
  /// 创建焦点容器。
  const CmpFocusable({
    super.key,
    required this.child,
    this.onActivated,
    this.autofocus = false,
    this.focusNode,
    this.borderRadius,
    this.enabled = true,
  });

  /// 内容。
  final Widget child;

  /// Enter/Space 激活回调（null 时仅可聚焦不响应激活）。
  final VoidCallback? onActivated;

  /// 是否自动获焦。
  final bool autofocus;

  /// 外部注入焦点节点（roving tabindex 场景）。
  final FocusNode? focusNode;

  /// 焦点环圆角（跟随控件外形）。
  final BorderRadius? borderRadius;

  /// false 时不可获焦（对应 aria-disabled 由调用方另行处理）。
  final bool enabled;

  @override
  State<CmpFocusable> createState() => _CmpFocusableState();
}

class _CmpFocusableState extends State<CmpFocusable> {
  final FocusNode _internalNode = FocusNode();
  bool _hasFocus = false;

  @override
  void dispose() {
    _internalNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    return Focus(
      focusNode: widget.focusNode ?? _internalNode,
      autofocus: widget.autofocus,
      canRequestFocus: widget.enabled,
      onFocusChange: (bool v) => setState(() => _hasFocus = v),
      onKeyEvent: (FocusNode node, KeyEvent event) {
        if (!widget.enabled ||
            widget.onActivated == null ||
            event is! KeyDownEvent) {
          return KeyEventResult.ignored;
        }
        if (event.logicalKey == LogicalKeyboardKey.enter ||
            event.logicalKey == LogicalKeyboardKey.space) {
          widget.onActivated!();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Builder(
        builder: (BuildContext context) {
          // 只在键盘导航时画焦点环（Focus 的键盘路径会置 primary focus；
          // 鼠标点击也会获得 primary，用 highlightMode 判断近似 focus-visible：
          // 键盘导航时 highlightMode 为 traditional，触摸/点击为 touch）。
          final bool showRing =
              _hasFocus &&
              FocusManager.instance.highlightMode ==
                  FocusHighlightMode.traditional;
          return AnimatedContainer(
            duration: AppMotion.fastMs,
            decoration: BoxDecoration(
              borderRadius: widget.borderRadius,
              border: Border.all(
                color: showRing ? palette.focusRing : Colors.transparent,
                width: 2,
              ),
            ),
            padding: const EdgeInsets.all(2),
            margin: const EdgeInsets.all(2),
            child: widget.child,
          );
        },
      ),
    );
  }
}

/// 平台标识：与 docs/item.schema.json 的 platform 枚举一致；
/// 用于平台卡角标与条目来源展示（文字 + 颜色，不引入 Logo）。
enum CmpPlatform {
  bilibili('B站'),
  zhihu('知乎'),
  tieba('贴吧'),
  xiaohongshu('小红书'),
  xiaoheihe('小黑盒'),
  browser('浏览器');

  const CmpPlatform(this.label);

  /// 展示文字（平台角标用文字加颜色）。
  final String label;
}

/// 横幅语义级别（CMP-02 四种 tone；状态不只靠颜色，必须配文案）。
enum CmpBannerTone { info, success, warn, error }

/// 结果摘要语义级别（CMP-09 三种 tone）。
enum CmpResultTone { success, info, warn }

/// 状态角标语义（CMP-21 五种角标 + 成功类，visual §4.8）。
enum CmpChipTone {
  pending('待确认'),
  changed('平台状态已变化'),
  partial('部分结果'),
  syncing('同步中'),
  gone('已失效'),
  connected('已接入');

  const CmpChipTone(this.fallbackLabel);

  /// 缺省展示文字（组件仍要求调用方传文案，避免硬编码）。
  final String fallbackLabel;
}
