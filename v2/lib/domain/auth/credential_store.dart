/// 凭证来源：应用自己的凭证存储（登录页捕获的 Cookie）。
abstract class CredentialStore {
  /// 读某平台的 Cookie；该平台没登录过返回 null。
  Future<String?> loadCookie(String platform);
}

/// 可写凭证存储：登录会话保存/清除凭证时使用。
abstract class AccountSessionStore implements CredentialStore {
  Future<void> saveCookie(String platform, String cookie);

  Future<void> clearCookie(String platform);

  Future<void> clearAll();
}
