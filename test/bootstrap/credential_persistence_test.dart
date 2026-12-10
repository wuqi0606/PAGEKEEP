import 'dart:convert';
import 'dart:io' as io;
import 'dart:typed_data';

import 'package:bookmark_hub/bootstrap/persistent_credential_port.dart';
import 'package:bookmark_hub/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

/// 判断字节序列里是否含某个 ASCII 片段（断言密文里没有明文）。
bool _containsAscii(Uint8List bytes, String fragment) {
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

/// #103 生产凭证链路：PersistentCredentialPort → SecureCredentialStore →
/// DPAPI 密文文件；重启（新端口实例）后凭证读回，同步/写路由拿到的
/// credentialFor 结果一致，密文里没有明文。
void main() {
  test('凭证落盘后新端口实例读回（重启），密文不含明文', () async {
    final io.Directory dir = await io.Directory.systemTemp.createTemp(
      'bookmark_cred_port_',
    );
    final io.File file = io.File(
      '${dir.path}${io.Platform.pathSeparator}credentials.dpapi',
    );
    try {
      const String bilibili = 'sessdata=SECRET-9f3a; bili_jct=csrf';
      const String zhihu = 'z_c0=SECRET-zhihu-token';

      final PersistentCredentialPort port = PersistentCredentialPort(
        SecureCredentialStore(file: file),
      );
      await port.save('bilibili', bilibili);
      await port.save('zhihu', zhihu);
      expect(await port.credentialFor('bilibili'), bilibili);

      // 新实例 = 模拟应用重启：重新构造存储与端口，从密文文件读回。
      final PersistentCredentialPort restarted = PersistentCredentialPort(
        SecureCredentialStore(file: file),
      );
      expect(await restarted.credentialFor('bilibili'), bilibili);
      expect(await restarted.credentialFor('zhihu'), zhihu);
      expect(await restarted.credentialFor('tieba'), isNull);

      // 落盘文件是密文：不能出现明文片段。
      final Uint8List bytes = await file.readAsBytes();
      expect(_containsAscii(bytes, 'SECRET'), isFalse);
      expect(_containsAscii(bytes, 'sessdata'), isFalse);

      // save(null) 删除后，重启实例也读不到。
      await restarted.save('zhihu', null);
      final PersistentCredentialPort afterDelete = PersistentCredentialPort(
        SecureCredentialStore(file: file),
      );
      expect(await afterDelete.credentialFor('zhihu'), isNull);

      io.stdout.writeln('CREDENTIAL_KEEP=PASS');
    } finally {
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    }
  }, skip: io.Platform.isWindows ? false : '凭证安全存储当前只有 Windows DPAPI 实现');
}
