/// 账号个人中心外跳：交给系统默认浏览器打开，不在应用内嵌 WebView。
library;

import 'package:url_launcher/url_launcher.dart';

Future<bool> openProfileInExternalBrowser(String rawUrl) async {
  final String value = rawUrl.trim();
  final Uri? uri = Uri.tryParse(value);
  if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
    return false;
  }
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}
