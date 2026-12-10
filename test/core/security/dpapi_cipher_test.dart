import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bookmark_hub/core/security/credential_cipher_io.dart';
import 'package:bookmark_hub/core/security/credential_cipher.dart';
import 'package:flutter_test/flutter_test.dart';

/// 判断字节序列里是否含某个 ASCII 片段（用来断言密文里没有明文）。
bool containsAscii(Uint8List bytes, String fragment) {
  final List<int> needle = utf8.encode(fragment);
  if (needle.isEmpty || needle.length > bytes.length) {
    return false;
  }
  for (int i = 0; i <= bytes.length - needle.length; i++) {
    bool hit = true;
    for (int j = 0; j < needle.length; j++) {
      if (bytes[i + j] != needle[j]) {
        hit = false;
        break;
      }
    }
    if (hit) {
      return true;
    }
  }
  return false;
}

/// Windows DPAPI（#103）：真加密、真解密、密文不含明文、每次密文不同。
void main() {
  test('DPAPI 加密→解密原文一致，密文不含明文，两次密文不同', () async {
    final DpapiCredentialCipher cipher = DpapiCredentialCipher();
    const String cookie =
        'sessdata=SECRET_COOKIE_VALUE_9f3a7c1b; bili_jct=csrf_token';
    final Uint8List plain = Uint8List.fromList(utf8.encode(cookie));

    final Uint8List encrypted = await cipher.encrypt(plain);
    expect(encrypted, isNotEmpty);
    // 密文里不能出现明文片段（DPAPI 输出是密文，不是混淆）。
    expect(containsAscii(encrypted, 'SECRET_COOKIE_VALUE'), isFalse);
    expect(containsAscii(encrypted, 'sessdata'), isFalse);

    // DPAPI 每次加密带随机盐：同一明文两次密文不同。
    final Uint8List again = await cipher.encrypt(plain);
    expect(again, isNot(equals(encrypted)));

    final Uint8List decrypted = await cipher.decrypt(encrypted);
    expect(utf8.decode(decrypted), cookie);
  }, skip: Platform.isWindows ? false : '仅 Windows 有 DPAPI 实现');

  test('密文被篡改时解密抛 CredentialCipherException', () async {
    final DpapiCredentialCipher cipher = DpapiCredentialCipher();
    final Uint8List broken = Uint8List.fromList(
      List<int>.generate(64, (int i) => (i * 37 + 11) & 0xFF),
    );
    await expectLater(
      cipher.decrypt(broken),
      throwsA(isA<CredentialCipherException>()),
    );
  }, skip: Platform.isWindows ? false : '仅 Windows 有 DPAPI 实现');
}
