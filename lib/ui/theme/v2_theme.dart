/// V2 Fluent 重构主题：暖白底 + 品牌红 + 白色圆角卡片。
///
/// 新壳层、收藏流与阅读页统一从 [V2Palette.of] 取色；
/// [buildFluentLightTheme] / [buildFluentDarkTheme] 供 FluentApp 根主题和
/// 独立测试页面挂载用的 [FluentTheme] 复用。
library;

import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/foundation.dart';

/// 可选主题色：只影响强调色与选中软底，危险/成功/警告等语义色保持固定。
enum V2AccentColor {
  crimson('crimson', Color(0xFFB42318)),
  indigo('indigo', Color(0xFF2563EB)),
  teal('teal', Color(0xFF0F766E)),
  violet('violet', Color(0xFF7C3AED)),
  amber('amber', Color(0xFFB45309));

  const V2AccentColor(this.id, this.seed);

  final String id;
  final Color seed;

  static V2AccentColor parse(String? raw) {
    for (final V2AccentColor value in values) {
      if (value.id == raw) return value;
    }
    return crimson;
  }
}

Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

/// V2 语义色板（暖白 / 主题强调色 / 细边框）。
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

  V2Palette copyWith({
    Color? primary,
    Color? primaryHover,
    Color? primarySoft,
  }) {
    return V2Palette(
      bg: bg,
      surface: surface,
      surfaceAlt: surfaceAlt,
      hover: hover,
      border: border,
      divider: divider,
      text: text,
      textSecondary: textSecondary,
      muted: muted,
      primary: primary ?? this.primary,
      primaryHover: primaryHover ?? this.primaryHover,
      primarySoft: primarySoft ?? this.primarySoft,
      success: success,
      successSoft: successSoft,
      warning: warning,
      warningSoft: warningSoft,
      danger: danger,
      dangerSoft: dangerSoft,
      info: info,
      infoSoft: infoSoft,
    );
  }

  /// 按主题色种子生成亮/暗色板；默认朱砂红与既有设计逐值一致。
  static V2Palette paletteFor(Brightness brightness, V2AccentColor accent) {
    final V2Palette base = brightness == Brightness.dark ? dark : light;
    if (accent == V2AccentColor.crimson) return base;
    final Color seed = accent.seed;
    if (brightness == Brightness.dark) {
      return base.copyWith(
        primary: _mix(seed, const Color(0xFFFFFFFF), 0.42),
        primaryHover: _mix(seed, const Color(0xFFFFFFFF), 0.55),
        primarySoft: _mix(seed, base.surface, 0.82),
      );
    }
    return base.copyWith(
      primary: seed,
      primaryHover: _mix(seed, const Color(0xFF000000), 0.12),
      primarySoft: _mix(seed, const Color(0xFFFFFFFF), 0.90),
    );
  }

  /// 从 FluentTheme 已写入的强调色反推色板（供 [V2Palette.of] 使用）。
  static V2Palette fromTheme(Brightness brightness, Color primary) {
    final V2Palette base = brightness == Brightness.dark ? dark : light;
    if (primary == base.primary) return base;
    if (brightness == Brightness.dark) {
      return base.copyWith(
        primary: primary,
        primaryHover: _mix(primary, const Color(0xFFFFFFFF), 0.16),
        primarySoft: _mix(primary, base.surface, 0.80),
      );
    }
    return base.copyWith(
      primary: primary,
      primaryHover: _mix(primary, const Color(0xFF000000), 0.12),
      primarySoft: _mix(primary, const Color(0xFFFFFFFF), 0.90),
    );
  }

  static V2Palette of(BuildContext context) {
    final FluentThemeData theme = FluentTheme.of(context);
    return fromTheme(theme.brightness, theme.accentColor.normal);
  }
}

/// Fluent 强调色色阶：基于当前主题色主色生成。
AccentColor _brandAccent(Color normal) {
  const Color white = Color(0xFFFFFFFF);
  const Color black = Color(0xFF000000);
  return AccentColor.swatch(<String, Color>{
    'normal': normal,
    'light1': _mix(normal, white, 0.12),
    'light2': _mix(normal, white, 0.28),
    'light3': _mix(normal, white, 0.46),
    'dark1': _mix(normal, black, 0.12),
    'dark2': _mix(normal, black, 0.24),
    'dark3': _mix(normal, black, 0.38),
  });
}

FluentThemeData _build(bool dark, V2AccentColor accent) {
  final V2Palette p = V2Palette.paletteFor(
    dark ? Brightness.dark : Brightness.light,
    accent,
  );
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

FluentThemeData buildFluentLightTheme({
  V2AccentColor accent = V2AccentColor.crimson,
}) => _build(false, accent);

FluentThemeData buildFluentDarkTheme({
  V2AccentColor accent = V2AccentColor.crimson,
}) => _build(true, accent);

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
