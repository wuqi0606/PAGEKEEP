/// 凭证明文加密接口：把 cookie 原文加密成可落盘的字节，再解密回来。
///
/// 生产实现必须用平台安全存储（#103）：Windows 走 DPAPI，密钥由系统按
/// 「当前用户 + 当前机器」托管，应用不持有也不备份密钥；其它平台暂无
/// 实现，调用工厂会抛 [UnsupportedError]，由安卓安全存储卡补齐。
library;

import 'dart:typed_data';

/// 凭证加密器：只负责字节进、字节出，不碰文件与路径。
abstract class CredentialCipher {
  /// 加密明文（cookie 原文）。
  Future<Uint8List> encrypt(Uint8List plain);

  /// 解密密文；密文损坏或被其它用户/机器加密时抛 [CredentialCipherException]。
  Future<Uint8List> decrypt(Uint8List cipher);
}

/// 加解密失败（底层安全存储返回错误）。
class CredentialCipherException implements Exception {
  /// 创建异常。
  const CredentialCipherException(this.message);

  /// 面向调试的中文原因（不进界面、不打印明文）。
  final String message;

  @override
  String toString() => 'CredentialCipherException: $message';
}
