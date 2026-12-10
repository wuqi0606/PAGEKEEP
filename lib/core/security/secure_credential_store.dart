/// 凭证安全存储（#103）：把「平台 → cookie 原文」的映射加密后落盘，
/// 重启后读回；文件里永远不出现明文。
///
/// 结构与信任边界：
/// - 文件内容是「加密后的 JSON」整块密文，格式不透明、没有分平台明文件；
/// - 加密由 [CredentialCipher] 负责（Windows 是 DPAPI，密钥由系统托管）；
/// - 本类只碰文件与 JSON，不打印、不记录 cookie 原文。
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'credential_cipher.dart';
import 'credential_cipher_factory.dart';

/// 凭证落盘存储。
///
/// 用法：
/// ```dart
/// final store = SecureCredentialStore(file: File(paths.credentialPath));
/// await store.save('bilibili', 'sessdata=...');       // 写入（重加密整块）
/// final Map<String, String?> all = await store.loadAll(); // 重启后的读回
/// ```
class SecureCredentialStore {
  /// 创建存储；[cipher] 缺省走平台实现（Windows DPAPI），测试可注入假实现。
  SecureCredentialStore({required this.file, this.cipher});

  /// 密文文件（由 [`AppPaths.credentialPath`] 决定）。
  final File file;

  /// 加密器；null 时首次用到才取平台实现（免得非 Windows 上构造就抛错）。
  final CredentialCipher? cipher;

  CredentialCipher? _effectiveCipher;

  CredentialCipher get _cipher =>
      _effectiveCipher ??= cipher ?? createSystemCredentialCipher();

  /// 读回全部凭证；文件不存在/为空返回空映射。
  ///
  /// 密文解密失败（换用户/换机器、文件损坏）按「没有可用凭证」处理，并把
  /// 损坏文件改名为 `*.corrupt-<时间戳>` 留证，不静默删除、不覆盖原文件。
  Future<Map<String, String?>> loadAll() async {
    if (!await file.exists()) {
      return <String, String?>{};
    }
    final Uint8List bytes = await file.readAsBytes();
    if (bytes.isEmpty) {
      return <String, String?>{};
    }
    try {
      final Uint8List plain = await _cipher.decrypt(bytes);
      final Object? decoded = jsonDecode(utf8.decode(plain));
      if (decoded is! Map<String, Object?>) {
        throw const FormatException('凭证文件内容不是 JSON 对象');
      }
      return <String, String?>{
        for (final MapEntry<String, Object?> entry in decoded.entries)
          entry.key: entry.value?.toString(),
      };
    } on CredentialCipherException {
      await _quarantineCorruptFile();
      return <String, String?>{};
    } on FormatException {
      await _quarantineCorruptFile();
      return <String, String?>{};
    }
  }

  /// 写入/更新一条凭证；[cookie] 为 null 表示删除该平台凭证。
  Future<void> save(String platform, String? cookie) async {
    final Map<String, String?> all = await loadAll();
    if (cookie == null || cookie.isEmpty) {
      all.remove(platform);
    } else {
      all[platform] = cookie;
    }
    await _write(all);
  }

  /// 单平台凭证（没有返回 null）。
  Future<String?> read(String platform) async => (await loadAll())[platform];

  /// 删除全部凭证（退出登录并清空凭证时用）。
  Future<void> clear() async {
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<void> _write(Map<String, String?> all) async {
    final List<int> plain = utf8.encode(jsonEncode(all));
    final Uint8List cipher = await _cipher.encrypt(Uint8List.fromList(plain));
    await file.parent.create(recursive: true);
    // 先写临时文件再改名：写到一半崩溃不会留下半截密文。
    final File staging = File('${file.path}.tmp');
    await staging.writeAsBytes(cipher, flush: true);
    await staging.rename(file.path);
  }

  Future<void> _quarantineCorruptFile() async {
    try {
      final String suffix = DateTime.now().millisecondsSinceEpoch.toString();
      await file.rename('${file.path}.corrupt-$suffix');
    } on FileSystemException {
      // 改名都失败（文件被占用）时保持原样，下次再试。
    }
  }
}
