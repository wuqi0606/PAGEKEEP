/// CMP 组件基座主题层：设计令牌 → 亮暗两套取色、密度作用域与应用主题。
///
/// 令牌数据源：`visual/tokens.json`（v0.2，#7/#20 已验收）；`tokens.dart`
/// 从 `visual/tokens.dart` 复制（app 包无法跨目录引用）。组件取色一律经
/// [cmpPaletteOf]（按主题亮度选浅/深语义色，visual 规范 §3.1）；PC/安卓
/// 密度经 [CmpDensityScope]（§5）；组件状态常量见 [CmpStates]（§4.1/§4.5）。
library;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// 组件状态常量（visual 组件状态规范 §4.1/§4.5 的固定取值）。
class CmpStates {
  /// 禁用态不透明度：按钮、chip、条目操作统一 45%。
  static const double disabledOpacity = 0.45;

  /// 失效条目整卡不透明度：70%（§4.5 失效行）。
  static const double goneOpacity = 0.70;
}

/// 单套主题（浅色或深色）的全部语义色。
class CmpPalette {
  /// 创建调色板。
  const CmpPalette({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.text,
    required this.muted,
    required this.line,
    required this.primary,
    required this.primaryHover,
    required this.primarySoft,
    required this.info,
    required this.infoSoft,
    required this.warn,
    required this.warnSoft,
    required this.success,
    required this.successSoft,
    required this.danger,
    required this.dangerSoft,
    required this.focusRing,
    required this.overlay,
  });

  /// 页面背景。
  final Color bg;

  /// 卡片、列表、弹层底。
  final Color surface;

  /// 悬停底、次级区域。
  final Color surface2;

  /// 正文与标题。
  final Color text;

  /// 次要信息。
  final Color muted;

  /// 描边与分隔线。
  final Color line;

  /// 主操作、选中。
  final Color primary;

  /// 主按钮悬停。
  final Color primaryHover;

  /// 选中底、错误横幅底。
  final Color primarySoft;

  /// 普通提示。
  final Color info;

  /// 提示横幅底。
  final Color infoSoft;

  /// 待确认、限流、部分结果。
  final Color warn;

  /// 警告横幅底。
  final Color warnSoft;

  /// 成功、已收藏、已点赞。
  final Color success;

  /// 成功横幅底。
  final Color successSoft;

  /// 危险操作。
  final Color danger;

  /// 危险提示底。
  final Color dangerSoft;

  /// 键盘焦点环。
  final Color focusRing;

  /// 弹层遮罩。
  final Color overlay;
}

/// 浅色调色板（visual tokens.json v0.2 light）。
const CmpPalette cmpLightPalette = CmpPalette(
  bg: AppColors.bg,
  surface: AppColors.surface,
  surface2: AppColors.surface2,
  text: AppColors.text,
  muted: AppColors.muted,
  line: AppColors.line,
  primary: AppColors.primary,
  primaryHover: AppColors.primaryHover,
  primarySoft: AppColors.primarySoft,
  info: AppColors.info,
  infoSoft: AppColors.infoSoft,
  warn: AppColors.warn,
  warnSoft: AppColors.warnSoft,
  success: AppColors.success,
  successSoft: AppColors.successSoft,
  danger: AppColors.danger,
  dangerSoft: AppColors.dangerSoft,
  focusRing: AppColors.focusRing,
  overlay: AppColors.overlay,
);

/// 深色调色板（visual tokens.json v0.2 dark，暗色语义色成对取值非反色）。
const CmpPalette cmpDarkPalette = CmpPalette(
  bg: AppDarkColors.bg,
  surface: AppDarkColors.surface,
  surface2: AppDarkColors.surface2,
  text: AppDarkColors.text,
  muted: AppDarkColors.muted,
  line: AppDarkColors.line,
  primary: AppDarkColors.primary,
  primaryHover: AppDarkColors.primaryHover,
  primarySoft: AppDarkColors.primarySoft,
  info: AppDarkColors.info,
  infoSoft: AppDarkColors.infoSoft,
  warn: AppDarkColors.warn,
  warnSoft: AppDarkColors.warnSoft,
  success: AppDarkColors.success,
  successSoft: AppDarkColors.successSoft,
  danger: AppDarkColors.danger,
  dangerSoft: AppDarkColors.dangerSoft,
  focusRing: AppDarkColors.focusRing,
  overlay: AppDarkColors.overlay,
);

/// 按当前主题亮度取对应语义色（组件内统一入口）。
CmpPalette cmpPaletteOf(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? cmpDarkPalette
        : cmpLightPalette;

/// 双端密度（visual §5：PC 32/64/8，安卓 44/72/10）。
enum CmpDensityKind { pc, android }

/// 密度作用域：组件按 [kindOf] 取密度；未显式包裹时按目标平台推断
/// （安卓 → android，其余 → pc）。测试可用本组件强制指定密度。
class CmpDensityScope extends InheritedWidget {
  /// 创建作用域。
  const CmpDensityScope({super.key, required this.kind, required super.child});

  /// 当前密度。
  final CmpDensityKind kind;

  @override
  bool updateShouldNotify(CmpDensityScope oldWidget) => kind != oldWidget.kind;

  /// 取当前密度。
  static CmpDensityKind kindOf(BuildContext context) {
    final CmpDensityScope? scope =
        context.dependOnInheritedWidgetOfExactType<CmpDensityScope>();
    if (scope != null) {
      return scope.kind;
    }
    return defaultTargetPlatform == TargetPlatform.android
        ? CmpDensityKind.android
        : CmpDensityKind.pc;
  }
}

/// 构建应用亮色主题（令牌全部来自 tokens.dart，不写死取值）。
ThemeData buildCmpLightTheme() => _buildTheme(Brightness.light);

/// 构建应用暗色主题（§2 暗色等价：语义色底与字单独取值）。
ThemeData buildCmpDarkTheme() => _buildTheme(Brightness.dark);

ThemeData _buildTheme(Brightness brightness) {
  final bool dark = brightness == Brightness.dark;
  final CmpPalette p = dark ? cmpDarkPalette : cmpLightPalette;
  final ColorScheme scheme = ColorScheme(
    brightness: brightness,
    primary: p.primary,
    onPrimary: Colors.white,
    secondary: p.info,
    onSecondary: Colors.white,
    error: p.danger,
    onError: Colors.white,
    surface: p.surface,
    onSurface: p.text,
    surfaceContainerHighest: p.surface2,
    outline: p.line,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.bg,
    dividerColor: p.line,
    focusColor: p.focusRing,
    splashFactory: InkSparkle.splashFactory,
    textTheme: TextTheme(
      displayLarge: TextStyle(
        fontSize: AppTextSize.display,
        height: AppLineHeight.display / AppTextSize.display,
        fontWeight: FontWeight.w600,
        color: p.text,
      ),
      titleLarge: TextStyle(
        fontSize: AppTextSize.title,
        height: AppLineHeight.title / AppTextSize.title,
        fontWeight: FontWeight.w600,
        color: p.text,
      ),
      titleMedium: TextStyle(
        fontSize: AppTextSize.titleSm,
        height: AppLineHeight.titleSm / AppTextSize.titleSm,
        fontWeight: FontWeight.w600,
        color: p.text,
      ),
      bodyMedium: TextStyle(
        fontSize: AppTextSize.body,
        height: AppLineHeight.body / AppTextSize.body,
        fontWeight: FontWeight.w400,
        color: p.text,
      ),
      bodySmall: TextStyle(
        fontSize: AppTextSize.bodySm,
        height: AppLineHeight.bodySm / AppTextSize.bodySm,
        fontWeight: FontWeight.w400,
        color: p.text,
      ),
      labelSmall: TextStyle(
        fontSize: AppTextSize.sm,
        height: AppLineHeight.sm / AppTextSize.sm,
        fontWeight: FontWeight.w400,
        color: p.muted,
      ),
    ),
  );
}
