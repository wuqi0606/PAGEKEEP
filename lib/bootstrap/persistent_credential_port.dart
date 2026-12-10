/// 持久化凭证端口（#103）：给同步引擎与写路由提供「启动时从密文文件读回」
/// 的 cookie，同时把 [save] 暴露给后续登录卡（P-04 登录成功存 cookie 单独
/// 开卡，不在本卡接线）。
library;

import '../core/core.dart';
import '../sync/sync.dart';

/// 基于 [SecureCredentialStore] 的 [CredentialPort] 实现。
///
/// 首次读取才解密文件并缓存到进程内（同步路径每次取凭证不会反复解密）；
/// [save] / [remove] 写入后立即刷新缓存，同一进程内后续读就是新值。
class PersistentCredentialPort implements CredentialPort {
  /// 创建端口。
  PersistentCredentialPort(this._store);

  final SecureCredentialStore _store;
  Map<String, String?>? _cache;

  Future<Map<String, String?>> _load() async =>
      _cache ??= await _store.loadAll();

  @override
  Future<String?> credentialFor(String platform) async =>
      (await _load())[platform];

  /// 保存一条凭证（null 或空串表示删除该平台凭证）。
  Future<void> save(String platform, String? cookie) async {
    await _store.save(platform, cookie);
    _cache = await _store.loadAll();
  }
}
