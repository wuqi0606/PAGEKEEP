import 'package:shared_preferences/shared_preferences.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';

/// 主题色偏好的本机存储键。
const String themeAccentPrefsKey = 'bh_theme_accent';

/// 主题色偏好存储：未知值与读取失败都回落到默认朱砂红。
class ThemeColorStore {
  const ThemeColorStore();

  Future<V2AccentColor> load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      return V2AccentColor.parse(prefs.getString(themeAccentPrefsKey));
    } catch (_) {
      return V2AccentColor.crimson;
    }
  }

  Future<void> save(V2AccentColor accent) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(themeAccentPrefsKey, accent.id);
    } catch (_) {
      // 存储不可用时只在本次会话生效，不阻断界面切换。
    }
  }
}
