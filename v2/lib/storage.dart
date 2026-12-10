import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 账号（cookie 登录）的本地保存：cookie 只在本机保险箱。
class SavedAccount {
  const SavedAccount({required this.cookie, required this.displayName});

  final String cookie;
  final String displayName;
}

/// 读写保存的账号。
class AccountStorage {
  AccountStorage({FlutterSecureStorage? storage})
      : _store = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _store;

  static const String _kCookie = 'bh_cookie';
  static const String _kName = 'bh_display_name';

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
}
