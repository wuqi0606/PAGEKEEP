/// 非 io 平台占位实现（web 等）：本应用不发布 web，但保留条件导入的
/// 另一支，保证别的平台编译与 analyze 不红；运行到加密时抛
/// [UnsupportedError]。
library;

import 'credential_cipher.dart';

/// 任何平台都没有系统加密实现时，调用方拿到即抛错。
CredentialCipher createPlatformCredentialCipher() {
  throw UnsupportedError('凭证安全存储：当前运行环境没有可用的系统加密实现');
}
