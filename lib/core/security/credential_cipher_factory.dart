/// 条件导入门面：io 平台（Windows/Android/Linux/macOS）走系统实现，
/// 无 io 的环境走占位实现。
library;

import 'credential_cipher.dart';
import 'credential_cipher_stub.dart'
    if (dart.library.io) 'credential_cipher_io.dart';

/// 取当前平台的凭证加密器；Windows 返回 DPAPI 实现，其它平台抛
/// [UnsupportedError]（安卓安全存储待后续卡）。
CredentialCipher createSystemCredentialCipher() =>
    createPlatformCredentialCipher();
