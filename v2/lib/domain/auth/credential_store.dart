/// 凭证来源：应用自己的凭证存储（登录页捕获的 Cookie）。
abstract class CredentialStore {
  /// 读某平台的 Cookie；该平台没登录过返回 null。
  Future<String?> loadCookie(String platform);
}
