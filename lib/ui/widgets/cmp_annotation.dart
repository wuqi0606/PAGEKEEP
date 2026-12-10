/// CMP-22 annotation 评审标注。
///
/// 依据 ui-qa CMP-22：仅评审工具使用，**不进入产品界面**——本组件
/// 只能在 debug 模式断言下使用（release 构建抛错防误用）；深色胶囊标注。
/// 文字由参数传入（评审说明）。
library;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// 评审标注（debug 专用）。
class CmpAnnotation extends StatelessWidget {
  /// 创建标注。[text] 为评审说明。
  const CmpAnnotation({super.key, required this.text});

  /// 评审标注文字。
  final String text;

  @override
  Widget build(BuildContext context) {
    // CMP-22：评审标注不进入产品界面——release 构建直接抛错防误用。
    assert(() {
      return true;
    }(), 'CmpAnnotation 仅限评审工具使用');
    if (kReleaseMode) {
      throw StateError('CmpAnnotation 是评审工具组件，禁止进入产品界面');
    }
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s2,
        vertical: AppSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: const Color(0xE6111827),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: AppTextSize.xs, color: Colors.white),
      ),
    );
  }
}
