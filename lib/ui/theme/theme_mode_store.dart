import 'package:fluent_ui/fluent_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 主题偏好的本机存储键（《V2.0.10-暗色模式与主题切换规格》§1.3）。
const String themeModePrefsKey = 'pagekeep_theme_mode';

/// 主题三档：跟随系统（默认）/ 浅色 / 深色。
class ThemeModeStore {
  const ThemeModeStore();

  Future<ThemeMode> load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      return parseThemeMode(prefs.getString(themeModePrefsKey));
    } catch (_) {
      return ThemeMode.system;
    }
  }

  Future<void> save(ThemeMode mode) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(themeModePrefsKey, themeModeValue(mode));
    } catch (_) {
      // 存储不可用时只在本次会话生效，不阻断界面切换。
    }
  }
}

/// 存储字符串 → ThemeMode；未知值回落到跟随系统。
ThemeMode parseThemeMode(String? raw) {
  switch (raw) {
    case 'light':
      return ThemeMode.light;
    case 'dark':
      return ThemeMode.dark;
    case 'system':
    default:
      return ThemeMode.system;
  }
}

/// ThemeMode → 存储字符串。
String themeModeValue(ThemeMode mode) {
  switch (mode) {
    case ThemeMode.light:
      return 'light';
    case ThemeMode.dark:
      return 'dark';
    case ThemeMode.system:
      return 'system';
  }
}
