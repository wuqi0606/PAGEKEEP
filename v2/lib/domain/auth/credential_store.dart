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

/// 可选能力：账号公开资料的本地缓存（真实存储实现，测试替身可不实现）。
abstract class AccountProfileStore {
  Future<String?> loadDisplayName(String platform);

  Future<String?> loadAvatarUrl(String platform);

  Future<String?> loadProfileUrl(String platform);

  Future<void> saveDisplayName(String platform, String name);

  Future<void> saveAvatarUrl(String platform, String url);

  Future<void> saveProfileUrl(String platform, String url);
}
