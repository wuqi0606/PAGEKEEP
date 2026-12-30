// 由 visual/build-tokens.ps1 从 visual/tokens.json 生成（v0.2，2026-12-07），
// 本文件从 visual/tokens.dart 复制进 app 包（包内无法跨目录引用）。
// 改值流程：先改 visual/tokens.json → 重新生成 → 同步复制到这里；勿手改取值。
// 常量类名与 visual 规范 §6.2 映射表一致（AppColors / AppSpacing / AppRadius…）。
import 'dart:ui';

/// 浅色模式颜色令牌
class AppColors {
  static const Color bg = Color(0xFFF3F4F6);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surface2 = Color(0xFFF8F9FB);
  static const Color text = Color(0xFF1F2328);
  static const Color muted = Color(0xFF5F6773);
  static const Color line = Color(0xFFE5E7EB);
  static const Color primary = Color(0xFFB42318);
  static const Color primaryHover = Color(0xFF8F1C12);
  static const Color primarySoft = Color(0xFFFDE8E6);
  static const Color info = Color(0xFF1D4ED8);
  static const Color infoSoft = Color(0xFFE5EDFF);
  static const Color warn = Color(0xFF92400E);
  static const Color warnSoft = Color(0xFFFFF1D6);
  static const Color success = Color(0xFF047857);
  static const Color successSoft = Color(0xFFDCFCE7);
  static const Color danger = Color(0xFFB91C1C);
  static const Color dangerSoft = Color(0xFFFEE2E2);
  static const Color focusRing = Color(0xFF2563EB);
  static const Color overlay = Color(0x59111827);
}

/// 深色模式颜色令牌
class AppDarkColors {
  static const Color bg = Color(0xFF0F1115);
  static const Color surface = Color(0xFF161A20);
  static const Color surface2 = Color(0xFF1D222A);
  static const Color text = Color(0xFFE5E7EB);
  static const Color muted = Color(0xFF9CA3AF);
  static const Color line = Color(0xFF2A3038);
  static const Color primary = Color(0xFFFF9B8F);
  static const Color primaryHover = Color(0xFFFFB4A8);
  static const Color primarySoft = Color(0xFF3A1714);
  static const Color info = Color(0xFF93C5FD);
  static const Color infoSoft = Color(0xFF10243E);
  static const Color warn = Color(0xFFFCD34D);
  static const Color warnSoft = Color(0xFF3A2A12);
  static const Color success = Color(0xFF6EE7B7);
  static const Color successSoft = Color(0xFF0F2E22);
  static const Color danger = Color(0xFFFCA5A5);
  static const Color dangerSoft = Color(0xFF3B1616);
  static const Color focusRing = Color(0xFF93C5FD);
  static const Color overlay = Color(0x8C000000);
}

class AppSpacing {
  static const double s0 = 0;
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 20;
  static const double s6 = 24;
  static const double s8 = 32;
  static const double s10 = 40;
}

class AppRadius {
  static const double sm = 4;
  static const double md = 6;
  static const double lg = 8;
  static const double xl = 10;
  static const double xxl = 12;
  static const double pill = 999;
}

class AppTextSize {
  static const double xs = 11;
  static const double sm = 12;
  static const double bodySm = 13;
  static const double body = 14;
  static const double titleSm = 16;
  static const double title = 20;
  static const double display = 22;
}

class AppLineHeight {
  static const double xs = 16;
  static const double sm = 18;
  static const double bodySm = 20;
  static const double body = 22;
  static const double titleSm = 24;
  static const double title = 28;
  static const double display = 30;
}

class AppWeight {
  static const int regular = 400;
  static const int medium = 500;
  static const int semibold = 600;
  static const int bold = 700;
}

class AppMotion {
  static const Duration fastMs = Duration(milliseconds: 120);
  static const Duration normalMs = Duration(milliseconds: 180);
  static const Duration slowMs = Duration(milliseconds: 240);
  static const String easing = 'cubic-bezier(0.2, 0, 0, 1)';
}

class AppHitTarget {
  static const double pc = 32;
  static const double android = 44;
  static const double androidPrimary = 48;
}

class AppDensity {
  static const double pcRow = 64;
  static const double pcRowCompact = 48;
  static const double androidRow = 72;
  static const double pcCardGap = 8;
  static const double androidCardGap = 10;
}

/// focus 环令牌（像素量）：外环宽度与偏移
class AppFocus {
  static const double ringWidth = 2;
  static const double ringOffset = 2;
}
