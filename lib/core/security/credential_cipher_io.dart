/// Windows DPAPI 最小实现（#103）：crypt32 的 CryptProtectData /
/// CryptUnprotectData，经 dart:ffi 直接调用，不引入新依赖、不加原生插件。
///
/// 密钥来源：Windows DPAPI 主密钥，按「当前用户 + 当前机器」绑定，随用户
/// 登录解封；应用自己不生成、不保存、不备份任何密钥，密文拷到别的机器或
/// 别的用户下解密会失败。
///
/// 只做「字节进、字节出」：文件路径、JSON 结构都在
/// [SecureCredentialStore] 里，本文件不碰文件。
library;

import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'credential_cipher.dart';

/// CRYPTPROTECT_UI_FORBIDDEN：不弹系统提示框，失败直接返回错误码。
const int _cryptProtectUiForbidden = 0x1;

/// Windows DATA_BLOB 结构：长度 + 字节指针。
final class _DataBlob extends Struct {
  @Uint32()
  external int cbData;

  external Pointer<Uint8> pbData;
}

typedef _CryptProtectDataNative = Int32 Function(
  Pointer<_DataBlob> pDataIn,
  Pointer<Utf16> szDataDescr,
  Pointer<_DataBlob> pOptionalEntropy,
  Pointer<Void> pvReserved,
  Pointer<Void> pPromptStruct,
  Uint32 dwFlags,
  Pointer<_DataBlob> pDataOut,
);

typedef _CryptProtectData = int Function(
  Pointer<_DataBlob> pDataIn,
  Pointer<Utf16> szDataDescr,
  Pointer<_DataBlob> pOptionalEntropy,
  Pointer<Void> pvReserved,
  Pointer<Void> pPromptStruct,
  int dwFlags,
  Pointer<_DataBlob> pDataOut,
);

typedef _CryptUnprotectDataNative = Int32 Function(
  Pointer<_DataBlob> pDataIn,
  Pointer<Pointer<Utf16>> ppszDataDescr,
  Pointer<_DataBlob> pOptionalEntropy,
  Pointer<Void> pvReserved,
  Pointer<Void> pPromptStruct,
  Uint32 dwFlags,
  Pointer<_DataBlob> pDataOut,
);

typedef _CryptUnprotectData = int Function(
  Pointer<_DataBlob> pDataIn,
  Pointer<Pointer<Utf16>> ppszDataDescr,
  Pointer<_DataBlob> pOptionalEntropy,
  Pointer<Void> pvReserved,
  Pointer<Void> pPromptStruct,
  int dwFlags,
  Pointer<_DataBlob> pDataOut,
);

typedef _GetLastErrorNative = Uint32 Function();
typedef _GetLastError = int Function();

typedef _LocalFreeNative = Pointer<Void> Function(Pointer<Void>);
typedef _LocalFree = Pointer<Void> Function(Pointer<Void>);

/// 平台入口：Windows 之外没有实现，直接抛 [UnsupportedError]。
///
/// 平台判定放在这里而不是编译期：dart 的条件导入只能区分 dart:io / web，
/// 区分不了 Windows / Android；安卓安全存储由后续卡单独接。
CredentialCipher createPlatformCredentialCipher() {
  if (!Platform.isWindows) {
    throw UnsupportedError(
      '凭证安全存储：当前平台（${Platform.operatingSystem}）没有 DPAPI 实现，'
      '安卓安全存储待后续卡接入',
    );
  }
  return DpapiCredentialCipher();
}

/// DPAPI 加解密器（Windows）。
class DpapiCredentialCipher implements CredentialCipher {
  /// 创建加解密器（进程内可复用；静态库句柄懒加载一次）。
  DpapiCredentialCipher();

  static final DynamicLibrary _crypt32 = DynamicLibrary.open('Crypt32.dll');
  static final DynamicLibrary _kernel32 = DynamicLibrary.open('Kernel32.dll');

  static final _CryptProtectData _protect = _crypt32
      .lookupFunction<_CryptProtectDataNative, _CryptProtectData>(
        'CryptProtectData',
      );
  static final _CryptUnprotectData _unprotect = _crypt32
      .lookupFunction<_CryptUnprotectDataNative, _CryptUnprotectData>(
        'CryptUnprotectData',
      );
  static final _LocalFree _localFree = _kernel32
      .lookupFunction<_LocalFreeNative, _LocalFree>('LocalFree');
  static final _GetLastError _lastError = _kernel32
      .lookupFunction<_GetLastErrorNative, _GetLastError>('GetLastError');

  @override
  Future<Uint8List> encrypt(Uint8List plain) async {
    if (plain.isEmpty) {
      return Uint8List(0);
    }
    final Pointer<Uint8> inBytes = calloc<Uint8>(plain.length);
    final Pointer<_DataBlob> inBlob = calloc<_DataBlob>();
    final Pointer<_DataBlob> outBlob = calloc<_DataBlob>();
    try {
      inBytes.asTypedList(plain.length).setAll(0, plain);
      inBlob.ref
        ..cbData = plain.length
        ..pbData = inBytes;
      final int ok = _protect(
        inBlob,
        nullptr,
        nullptr,
        nullptr,
        nullptr,
        _cryptProtectUiForbidden,
        outBlob,
      );
      if (ok == 0) {
        throw CredentialCipherException(
          'DPAPI 加密失败（Windows 错误码 ${_lastError()}）',
        );
      }
      if (outBlob.ref.cbData == 0) {
        return Uint8List(0);
      }
      // DPAPI 输出缓冲区由系统 LocalAlloc 分配，拷贝出来后必须 LocalFree。
      return Uint8List.fromList(
        outBlob.ref.pbData.asTypedList(outBlob.ref.cbData),
      );
    } finally {
      if (outBlob.ref.pbData != nullptr) {
        _localFree(outBlob.ref.pbData.cast<Void>());
      }
      calloc.free(outBlob);
      calloc.free(inBlob);
      calloc.free(inBytes);
    }
  }

  @override
  Future<Uint8List> decrypt(Uint8List cipher) async {
    if (cipher.isEmpty) {
      return Uint8List(0);
    }
    final Pointer<Uint8> inBytes = calloc<Uint8>(cipher.length);
    final Pointer<_DataBlob> inBlob = calloc<_DataBlob>();
    final Pointer<_DataBlob> outBlob = calloc<_DataBlob>();
    final Pointer<Pointer<Utf16>> descPtr = calloc<Pointer<Utf16>>();
    try {
      inBytes.asTypedList(cipher.length).setAll(0, cipher);
      inBlob.ref
        ..cbData = cipher.length
        ..pbData = inBytes;
      final int ok = _unprotect(
        inBlob,
        descPtr,
        nullptr,
        nullptr,
        nullptr,
        _cryptProtectUiForbidden,
        outBlob,
      );
      if (ok == 0) {
        throw CredentialCipherException(
          'DPAPI 解密失败：密文损坏，或不是当前 Windows 用户/机器加密的'
          '（Windows 错误码 ${_lastError()}）',
        );
      }
      if (outBlob.ref.cbData == 0) {
        return Uint8List(0);
      }
      return Uint8List.fromList(
        outBlob.ref.pbData.asTypedList(outBlob.ref.cbData),
      );
    } finally {
      if (descPtr.value != nullptr) {
        // CryptUnprotectData 可能回填一段描述文本，同样用 LocalFree 释放。
        _localFree(descPtr.value.cast<Void>());
      }
      if (outBlob.ref.pbData != nullptr) {
        _localFree(outBlob.ref.pbData.cast<Void>());
      }
      calloc.free(descPtr);
      calloc.free(outBlob);
      calloc.free(inBlob);
      calloc.free(inBytes);
    }
  }
}
