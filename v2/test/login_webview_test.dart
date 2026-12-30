import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'package:bookmarkhub_android/adapters.dart';
import 'package:bookmarkhub_android/login_webview.dart';

void main() {
  group('WebView 凭证提取', () {
    test('Cookie 头拼接：跳过空值、同名保留最后一个', () {
      final String header = buildCookieHeader(<Cookie>[
        Cookie(name: 'SESSDATA', value: 'old'),
        Cookie(name: 'bili_jct', value: 'csrf'),
        Cookie(name: 'SESSDATA', value: 'new'),
        Cookie(name: 'EMPTY', value: ''),
      ]);
      expect(header, 'SESSDATA=new; bili_jct=csrf');
    });

    test('B站登录判定：Cookie 名大小写不敏感', () {
      expect(
        hasLoginAuthCookie(platformBilibili, <Cookie>[
          Cookie(name: 'sessdata', value: 'v'),
        ]),
        isTrue,
      );
      expect(
        hasLoginAuthCookie(platformBilibili, <Cookie>[
          Cookie(name: 'bili_jct', value: 'csrf'),
        ]),
        isFalse,
      );
    });

    test('知乎登录判定：需要 z_c0', () {
      expect(
        hasLoginAuthCookie(platformZhihu, <Cookie>[
          Cookie(name: 'z_c0', value: 'v'),
        ]),
        isTrue,
      );
      expect(
        hasLoginAuthCookie(platformZhihu, <Cookie>[
          Cookie(name: 'SESSDATA', value: 'v'),
        ]),
        isFalse,
      );
    });

    test('平台登录地址覆盖 B站与知乎', () {
      expect(loginWebUrls[platformBilibili], isNotNull);
      expect(loginWebUrls[platformZhihu], isNotNull);
      expect(loginWebCookieHosts[platformBilibili], isNotEmpty);
      expect(loginWebCookieHosts[platformZhihu], isNotEmpty);
    });
  });
}