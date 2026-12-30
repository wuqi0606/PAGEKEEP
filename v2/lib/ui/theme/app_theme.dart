/// CMP 组件基座主题层：设计令牌 → 亮暗两套取色、密度作用域与应用主题。
///
/// 令牌数据源：`visual/tokens.json`（v0.2，#7/#20 已验收）；`tokens.dart`
/// 从 `visual/tokens.dart` 复制（app 包无法跨目录引用）。组件取色一律经
/// [cmpPaletteOf]（按主题亮度选浅/深语义色，visual 规范 §3.1）；PC/安卓
/// 密度经 [CmpDensityScope]（§5）；组件状态常量见 [CmpStates]（§4.1/§4.5）。
library;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:bookmarkhub_android/ui/theme/tokens.dart';

/// 组件状态常量（visual 组件状态规范 §4.1/§4.5 的固定取值）。
class CmpStates {
  /// 禁用态不透明度：按钮、chip、条目操作统一 45%。
  static const double disabledOpacity = 0.45;

  /// 失效条目整卡不透明度：70%（§4.5 失效行）。
  static const double goneOpacity = 0.70;
}

/// 标签预设色（8 个令牌系低饱和色，亮暗主题共用）。
const List<Color> tagPresetColors = <Color>[
  Color(0xFFB42318),
  Color(0xFFC2410C),
  Color(0xFFB45309),
  Color(0xFF15803D),
  Color(0xFF0F766E),
  Color(0xFF1D4ED8),
  Color(0xFF4F46E5),
  Color(0xFF475569),
];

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

/// 全局字体栈：中文优先的平台系统 UI 字体，英文与数字共用同一字族。
///
/// Windows 用微软雅黑 UI，避免 Segoe UI 与中文回退字重不一致；
/// Android 用 Noto Sans CJK SC，缺失时依次回退 Noto Sans SC / Roboto。
class AppTypography {
  static const String windowsFontFamily = 'Microsoft YaHei UI';
  static const String androidFontFamily = 'Noto Sans CJK SC';
  static const String appleFontFamily = 'PingFang SC';
  static const String linuxFontFamily = 'Noto Sans CJK SC';

  static String get fontFamily {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return androidFontFamily;
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return appleFontFamily;
      case TargetPlatform.linux:
        return linuxFontFamily;
      case TargetPlatform.windows:
      case TargetPlatform.fuchsia:
        return windowsFontFamily;
    }
  }

  static List<String> get fontFamilyFallback {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return const <String>[
          'Noto Sans CJK SC',
          'Noto Sans SC',
          'Roboto',
          'sans-serif',
        ];
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return const <String>[
          'PingFang SC',
          'Hiragino Sans GB',
          'Heiti SC',
          'Helvetica Neue',
          'sans-serif',
        ];
      case TargetPlatform.linux:
        return const <String>[
          'Noto Sans CJK SC',
          'Noto Sans SC',
          'WenQuanYi Micro Hei',
          'DejaVu Sans',
          'sans-serif',
        ];
      case TargetPlatform.windows:
      case TargetPlatform.fuchsia:
        return const <String>[
          'Microsoft YaHei UI',
          'Microsoft YaHei',
          'Segoe UI',
          'Arial',
          'sans-serif',
        ];
    }
  }

  static TextStyle style({
    required double size,
    required double lineHeight,
    FontWeight weight = FontWeight.w400,
    Color? color,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
      fontSize: size,
      height: lineHeight / size,
      fontWeight: weight,
      color: color,
      letterSpacing: letterSpacing,
    );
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
    onSurfaceVariant: p.muted,
    surfaceContainerHighest: p.surface2,
    surfaceContainerHigh: p.surface2,
    surfaceContainer: p.surface,
    surfaceContainerLow: p.surface,
    outline: p.line,
    outlineVariant: p.line,
    primaryContainer: p.primarySoft,
    onPrimaryContainer: p.primary,
    secondaryContainer: p.infoSoft,
    onSecondaryContainer: p.info,
    tertiaryContainer: p.warnSoft,
    onTertiaryContainer: p.warn,
    errorContainer: p.dangerSoft,
    onErrorContainer: p.danger,
  );
  final BorderRadius radiusMd = BorderRadius.circular(AppRadius.xxl);
  final BorderRadius radiusSm = BorderRadius.circular(AppRadius.xl);
  TextStyle t({
    required double size,
    required double lineHeight,
    FontWeight weight = FontWeight.w400,
    Color? color,
    double? letterSpacing,
  }) =>
      AppTypography.style(
        size: size,
        lineHeight: lineHeight,
        weight: weight,
        color: color,
        letterSpacing: letterSpacing,
      );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: AppTypography.fontFamily,
    fontFamilyFallback: AppTypography.fontFamilyFallback,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.bg,
    canvasColor: p.bg,
    dividerColor: p.line,
    focusColor: p.focusRing,
    splashFactory: InkRipple.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: p.bg,
      foregroundColor: p.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      toolbarHeight: 60,
      titleSpacing: 20,
      titleTextStyle: t(
        size: AppTextSize.title,
        lineHeight: AppLineHeight.title,
        weight: FontWeight.w600,
        color: p.text,
      ),
      iconTheme: IconThemeData(color: p.text, size: 22),
    ),
    cardTheme: CardThemeData(
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: radiusMd,
        side: BorderSide(color: p.line),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titleTextStyle: t(
        size: AppTextSize.titleSm,
        lineHeight: AppLineHeight.titleSm,
        weight: FontWeight.w600,
        color: p.text,
      ),
      contentTextStyle: t(
        size: AppTextSize.body,
        lineHeight: AppLineHeight.body,
        color: p.muted,
      ),
    ),
    dividerTheme: DividerThemeData(color: p.line, thickness: 1, space: 1),
    chipTheme: ChipThemeData(
      backgroundColor: p.surface2,
      selectedColor: p.primarySoft,
      disabledColor: p.surface2,
      side: BorderSide(color: p.line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.pill)),
      labelStyle: t(
        size: AppTextSize.sm,
        lineHeight: AppLineHeight.sm,
        color: p.text,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      showCheckmark: false,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: p.line,
        disabledForegroundColor: p.muted,
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        textStyle: t(
          size: AppTextSize.body,
          lineHeight: AppLineHeight.body,
          weight: FontWeight.w600,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.text,
        side: BorderSide(color: p.line),
        backgroundColor: p.surface,
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        textStyle: t(
          size: AppTextSize.body,
          lineHeight: AppLineHeight.body,
          weight: FontWeight.w500,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.primary,
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        textStyle: t(
          size: AppTextSize.body,
          lineHeight: AppLineHeight.body,
          weight: FontWeight.w500,
        ),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: p.muted,
        highlightColor: p.surface2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      hintStyle: t(
        size: AppTextSize.body,
        lineHeight: AppLineHeight.body,
        color: p.muted,
      ),
      labelStyle: t(
        size: AppTextSize.body,
        lineHeight: AppLineHeight.body,
        color: p.muted,
      ),
      prefixIconColor: p.muted,
      suffixIconColor: p.muted,
      border: OutlineInputBorder(
        borderRadius: radiusSm,
        borderSide: BorderSide(color: p.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: radiusSm,
        borderSide: BorderSide(color: p.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radiusSm,
        borderSide: BorderSide(color: p.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: radiusSm,
        borderSide: BorderSide(color: p.danger),
      ),
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      iconColor: p.muted,
      textColor: p.text,
      titleTextStyle: t(
        size: AppTextSize.body,
        lineHeight: AppLineHeight.body,
        weight: FontWeight.w500,
        color: p.text,
      ),
      subtitleTextStyle: t(
        size: AppTextSize.bodySm,
        lineHeight: AppLineHeight.bodySm,
        color: p.muted,
      ),
      shape: const RoundedRectangleBorder(),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: p.surface,
      indicatorColor: p.primarySoft,
      selectedIconTheme: IconThemeData(color: p.primary, size: 22),
      unselectedIconTheme: IconThemeData(color: p.muted, size: 22),
      selectedLabelTextStyle: t(
        color: p.primary,
        size: AppTextSize.body,
        lineHeight: AppLineHeight.body,
        weight: FontWeight.w600,
      ),
      unselectedLabelTextStyle: t(
        color: p.muted,
        size: AppTextSize.body,
        lineHeight: AppLineHeight.body,
        weight: FontWeight.w500,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      indicatorColor: p.primarySoft,
      elevation: 0,
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith((Set<WidgetState> states) {
        final bool selected = states.contains(WidgetState.selected);
        return t(
          size: AppTextSize.sm,
          lineHeight: AppLineHeight.sm,
          weight: selected ? FontWeight.w600 : FontWeight.w500,
          color: selected ? p.primary : p.muted,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((Set<WidgetState> states) {
        final bool selected = states.contains(WidgetState.selected);
        return IconThemeData(size: 22, color: selected ? p.primary : p.muted);
      }),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xxl),
        side: BorderSide(color: p.line),
      ),
      textStyle: t(
        size: AppTextSize.body,
        lineHeight: AppLineHeight.body,
        color: p.text,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? p.surface2 : const Color(0xFF1F2328),
      contentTextStyle: t(
        size: AppTextSize.body,
        lineHeight: AppLineHeight.body,
        color: Colors.white,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xxl)),
      insetPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      elevation: 4,
      width: null,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((Set<WidgetState> states) =>
          states.contains(WidgetState.selected) ? Colors.white : p.muted),
      trackColor: WidgetStateProperty.resolveWith((Set<WidgetState> states) =>
          states.contains(WidgetState.selected) ? p.primary : p.line),
      trackOutlineColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p.primary,
      linearTrackColor: p.line,
      circularTrackColor: p.line,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: dark ? p.surface2 : const Color(0xFF1F2328),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      textStyle: t(
        size: AppTextSize.sm,
        lineHeight: AppLineHeight.sm,
        color: Colors.white,
      ),
    ),
    textTheme: TextTheme(
      displayLarge: t(
        size: AppTextSize.display,
        lineHeight: AppLineHeight.display,
        weight: FontWeight.w600,
        color: p.text,
      ),
      displayMedium: t(
        size: AppTextSize.title,
        lineHeight: AppLineHeight.title,
        weight: FontWeight.w600,
        color: p.text,
      ),
      displaySmall: t(
        size: AppTextSize.title,
        lineHeight: AppLineHeight.title,
        weight: FontWeight.w600,
        color: p.text,
      ),
      headlineLarge: t(
        size: AppTextSize.display,
        lineHeight: AppLineHeight.display,
        weight: FontWeight.w700,
        color: p.text,
      ),
      headlineMedium: t(
        size: AppTextSize.title,
        lineHeight: AppLineHeight.title,
        weight: FontWeight.w700,
        color: p.text,
      ),
      headlineSmall: t(
        size: AppTextSize.titleSm,
        lineHeight: AppLineHeight.titleSm,
        weight: FontWeight.w600,
        color: p.text,
      ),
      titleLarge: t(
        size: AppTextSize.title,
        lineHeight: AppLineHeight.title,
        weight: FontWeight.w600,
        color: p.text,
      ),
      titleMedium: t(
        size: AppTextSize.titleSm,
        lineHeight: AppLineHeight.titleSm,
        weight: FontWeight.w600,
        color: p.text,
      ),
      titleSmall: t(
        size: AppTextSize.body,
        lineHeight: AppLineHeight.body,
        weight: FontWeight.w600,
        color: p.text,
      ),
      bodyLarge: t(
        size: AppTextSize.body,
        lineHeight: AppLineHeight.body,
        color: p.text,
      ),
      bodyMedium: t(
        size: AppTextSize.body,
        lineHeight: AppLineHeight.body,
        color: p.text,
      ),
      bodySmall: t(
        size: AppTextSize.bodySm,
        lineHeight: AppLineHeight.bodySm,
        color: p.muted,
      ),
      labelLarge: t(
        size: AppTextSize.body,
        lineHeight: AppLineHeight.body,
        weight: FontWeight.w500,
        color: p.text,
      ),
      labelMedium: t(
        size: AppTextSize.sm,
        lineHeight: AppLineHeight.sm,
        weight: FontWeight.w500,
        color: p.text,
      ),
      labelSmall: t(
        size: AppTextSize.sm,
        lineHeight: AppLineHeight.sm,
        color: p.muted,
      ),
    ),
  );
}
