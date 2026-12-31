/// V2 Fluent 重构主题：暖白底 + 品牌红 + 白色圆角卡片。
///
/// 新壳层、收藏流与阅读页统一从 [V2Palette.of] 取色；
/// [buildFluentLightTheme] / [buildFluentDarkTheme] 供 FluentApp 根主题和
/// 独立测试页面挂载用的 [FluentTheme] 复用。
library;

import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/foundation.dart';

/// V2 语义色板（暖白 / 品牌红 / 细边框）。
class V2Palette {
  const V2Palette({
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.hover,
    required this.border,
    required this.divider,
    required this.text,
    required this.textSecondary,
    required this.muted,
    required this.primary,
    required this.primaryHover,
    required this.primarySoft,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
    required this.info,
    required this.infoSoft,
  });

  final Color bg;
  final Color surface;
  final Color surfaceAlt;
  final Color hover;
  final Color border;
  final Color divider;
  final Color text;
  final Color textSecondary;
  final Color muted;
  final Color primary;
  final Color primaryHover;
  final Color primarySoft;
  final Color success;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;
  final Color danger;
  final Color dangerSoft;
  final Color info;
  final Color infoSoft;

  static const V2Palette light = V2Palette(
    bg: Color(0xFFF4F3F0),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFFAF9F7),
    hover: Color(0xFFF5F3EF),
    border: Color(0xFFE7E4DE),
    divider: Color(0xFFEEECE8),
    text: Color(0xFF1E1B18),
    textSecondary: Color(0xFF524D45),
    muted: Color(0xFF868077),
    primary: Color(0xFFB42318),
    primaryHover: Color(0xFF961A12),
    primarySoft: Color(0xFFFCEDEA),
    success: Color(0xFF1F7A4D),
    successSoft: Color(0xFFE9F5EE),
    warning: Color(0xFF9A5B13),
    warningSoft: Color(0xFFFDF3E3),
    danger: Color(0xFFB42318),
    dangerSoft: Color(0xFFFCEDEA),
    info: Color(0xFF1D4ED8),
    infoSoft: Color(0xFFEAF1FF),
  );

  static const V2Palette dark = V2Palette(
    bg: Color(0xFF121110),
    surface: Color(0xFF1C1A18),
    surfaceAlt: Color(0xFF24211E),
    hover: Color(0xFF272320),
    border: Color(0xFF34302B),
    divider: Color(0xFF2B2723),
    text: Color(0xFFF2EEE8),
    textSecondary: Color(0xFFCFC7BC),
    muted: Color(0xFF9A9388),
    primary: Color(0xFFFF9387),
    primaryHover: Color(0xFFFFB0A6),
    primarySoft: Color(0xFF3A1B17),
    success: Color(0xFF6ED49E),
    successSoft: Color(0xFF143123),
    warning: Color(0xFFF0C078),
    warningSoft: Color(0xFF382B17),
    danger: Color(0xFFFCA5A5),
    dangerSoft: Color(0xFF3B1616),
    info: Color(0xFF93C5FD),
    infoSoft: Color(0xFF15263D),
  );

  static V2Palette of(BuildContext context) =>
      FluentTheme.of(context).brightness == Brightness.dark ? dark : light;
}

/// Fluent 强调色：品牌红 #B42318。
AccentColor _brandAccent(Color normal) {
  Color mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;
  const Color white = Color(0xFFFFFFFF);
  const Color black = Color(0xFF000000);
  return AccentColor.swatch(<String, Color>{
    'normal': normal,
    'light1': mix(normal, white, 0.12),
    'light2': mix(normal, white, 0.28),
    'light3': mix(normal, white, 0.46),
    'dark1': mix(normal, black, 0.12),
    'dark2': mix(normal, black, 0.24),
    'dark3': mix(normal, black, 0.38),
  });
}

FluentThemeData _build(bool dark) {
  final V2Palette p = dark ? V2Palette.dark : V2Palette.light;
  return FluentThemeData(
    brightness: dark ? Brightness.dark : Brightness.light,
    accentColor: _brandAccent(p.primary),
    fontFamily: V2Typography.fontFamily,
    scaffoldBackgroundColor: p.bg,
    cardColor: p.surface,
    menuColor: p.surface,
    activeColor: p.text,
    inactiveColor: p.muted,
    shadowColor: const Color(0x14000000),
    visualDensity: VisualDensity.compact,
  );
}

FluentThemeData buildFluentLightTheme() => _build(false);

FluentThemeData buildFluentDarkTheme() => _build(true);

/// 当页面不在 [FluentTheme] 下（例如独立单测直接 pump 页面）时补一层亮色主题。
Widget ensureFluentTheme(BuildContext context, Widget child) {
  if (FluentTheme.maybeOf(context) != null) return child;
  return FluentTheme(data: buildFluentLightTheme(), child: child);
}

/// 全局字体栈：中文优先的平台系统 UI 字体，英文与数字共用同一字族。
class V2Typography {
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
}
