import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:bookmarkhub_android/data/platform/adapters.dart';
import 'package:bookmarkhub_android/domain/auth/credential_store.dart';

/// 账号（cookie 登录）的本地保存：cookie 只在本机保险箱。
class SavedAccount {
  const SavedAccount({required this.cookie, required this.displayName});

  final String cookie;
  final String displayName;
}

/// 读写保存的账号。
///
/// 这是应用**自己的凭证存储**：登录页粘贴的 Cookie 落在本机保险箱里，
/// 同步管线只从这里读。人工验收时临时放在工作区外的凭证目录不是生产路径，
/// 这里的代码不碰它（`lib` 目录里不出现任何这类路径）。
class AccountStorage implements AccountSessionStore {
  AccountStorage({FlutterSecureStorage? storage})
      : _store = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _store;

  /// B 站沿用既有键，不改现有行为。
  static const String _kCookie = 'bh_cookie';
  static const String _kName = 'bh_display_name';

  /// 其它平台：键名加平台后缀（知乎是 `bh_cookie_zhihu`）。
  static const String _kCookiePrefix = 'bh_cookie_';
  static const String _kNamePrefix = 'bh_display_name_';

  static String _cookieKey(String platform) =>
      platform == platformBilibili ? _kCookie : '$_kCookiePrefix$platform';

  static String _nameKey(String platform) =>
      platform == platformBilibili ? _kName : '$_kNamePrefix$platform';

  Future<SavedAccount?> load() async {
    final String? cookie = await _store.read(key: _kCookie);
    if (cookie == null || cookie.isEmpty) return null;
    final String name = (await _store.read(key: _kName)) ?? '已登录';
    return SavedAccount(cookie: cookie, displayName: name);
  }

  Future<void> save(SavedAccount account) async {
    await _store.write(key: _kCookie, value: account.cookie);
    await _store.write(key: _kName, value: account.displayName);
  }

  Future<void> clear() async {
    await _store.delete(key: _kCookie);
    await _store.delete(key: _kName);
  }

  // ── 按平台存取（多平台各一份凭证）─────────────────────────────────

  @override
  Future<String?> loadCookie(String platform) async {
    final String? cookie = await _store.read(key: _cookieKey(platform));
    if (cookie == null || cookie.isEmpty) return null;
    return cookie;
  }

  /// 保存某平台的 Cookie。
  @override
  Future<void> saveCookie(String platform, String cookie) =>
      _store.write(key: _cookieKey(platform), value: cookie);

  /// 清除某平台的凭证。
  @override
  Future<void> clearCookie(String platform) async {
    await _store.delete(key: _cookieKey(platform));
    await _store.delete(key: _nameKey(platform));
  }

  /// 退出登录时清除本机保存的全部平台凭证（收藏数据不动）。
  @override
  Future<void> clearAll() async {
    await clear();
    await clearCookie(platformZhihu);
    await clearCookie(platformXiaoheihe);
  }

  /// 读某平台的显示名。
  Future<String?> loadDisplayName(String platform) async {
    final String? name = await _store.read(key: _nameKey(platform));
    if (name == null || name.isEmpty) return null;
    return name;
  }

  /// 保存某平台的显示名。
  Future<void> saveDisplayName(String platform, String name) =>
      _store.write(key: _nameKey(platform), value: name);
}
