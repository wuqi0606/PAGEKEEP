import 'dart:io';
import 'dart:typed_data';

import 'package:bookmark_hub/core/security/credential_cipher.dart';
import 'package:bookmark_hub/core/security/secure_credential_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// 假加密器（测试用）：XOR 混淆 + 固定头；不是安全实现，只为让测试不依赖
/// 平台 DPAPI，并保留「密文里没有明文」的可断言性。
final class FakeMaskCipher implements CredentialCipher {
  const FakeMaskCipher();

  static const int _magic = 0x30;

  @override
  Future<Uint8List> encrypt(Uint8List plain) async {
    return Uint8List.fromList(<int>[_magic, ...plain.map((int b) => b ^ 0x5A)]);
  }

  @override
  Future<Uint8List> decrypt(Uint8List cipher) async {
    if (cipher.isEmpty || cipher.first != _magic) {
      throw const CredentialCipherException('假加密器：密文头不对');
    }
    return Uint8List.fromList(<int>[
      for (final int b in cipher.skip(1)) b ^ 0x5A,
    ]);
  }
}

/// 凭证存储：写→读回、null 删除、密文无明文、损坏文件隔离（#103）。
void main() {
  test('保存后新实例读回（模拟重启），文件里没有明文', () async {
    final Directory dir = await Directory.systemTemp.createTemp(
      'bookmark_cred_store_',
    );
    final File file = File(
      '${dir.path}${Platform.pathSeparator}credentials.dpapi',
    );
    try {
      final SecureCredentialStore store = SecureCredentialStore(
        file: file,
        cipher: const FakeMaskCipher(),
      );
      const String bilibili = 'sessdata=SECRET-9f3a; bili_jct=csrf';
      await store.save('bilibili', bilibili);
      await store.save('zhihu', 'z_c0=SECRET-zhihu');

      // 新实例 = 应用重启后重新读同一个文件。
      final SecureCredentialStore restarted = SecureCredentialStore(
        file: file,
        cipher: const FakeMaskCipher(),
      );
      expect(await restarted.read('bilibili'), bilibili);
      expect(await restarted.loadAll(), <String, String?>{
        'bilibili': bilibili,
        'zhihu': 'z_c0=SECRET-zhihu',
      });

      // 密文里不能出现明文 cookie 片段。
      final String text = String.fromCharCodes(await file.readAsBytes());
      expect(text.contains('SECRET'), isFalse);
      expect(text.contains('sessdata'), isFalse);
    } finally {
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    }
  });

  test('save(platform, null) 删除单平台凭证', () async {
    final Directory dir = await Directory.systemTemp.createTemp(
      'bookmark_cred_remove_',
    );
    final File file = File(
      '${dir.path}${Platform.pathSeparator}credentials.dpapi',
    );
    try {
      final SecureCredentialStore store = SecureCredentialStore(
        file: file,
        cipher: const FakeMaskCipher(),
      );
      await store.save('bilibili', 'sessdata=1');
      await store.save('zhihu', 'z_c0=2');
      await store.save('zhihu', null);
      expect(await store.loadAll(), <String, String?>{
        'bilibili': 'sessdata=1',
      });
      expect(await store.read('zhihu'), isNull);
    } finally {
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    }
  });

  test('损坏密文按无凭证处理，并把文件改名留证', () async {
    final Directory dir = await Directory.systemTemp.createTemp(
      'bookmark_cred_corrupt_',
    );
    final File file = File(
      '${dir.path}${Platform.pathSeparator}credentials.dpapi',
    );
    try {
      await file.writeAsBytes(<int>[9, 9, 9, 9]);
      final SecureCredentialStore store = SecureCredentialStore(
        file: file,
        cipher: const FakeMaskCipher(),
      );
      expect(await store.loadAll(), isEmpty);
      // 原文件已改名隔离，新路径可重新写。
      expect(await file.exists(), isFalse);
      final List<String> names = await dir
          .list()
          .map((FileSystemEntity entity) => entity.path)
          .toList();
      expect(names.any((String path) => path.contains('.corrupt-')), isTrue);
      await store.save('bilibili', 'sessdata=after');
      expect(await store.read('bilibili'), 'sessdata=after');
    } finally {
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    }
  });
}
