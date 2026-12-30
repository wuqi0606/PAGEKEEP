import 'dart:async';
import 'package:bookmarkhub_android/data/platform/adapters.dart';
import 'package:bookmarkhub_android/core/http_transport.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_unit_models.dart';
import 'package:bookmarkhub_android/domain/auth/credential_store.dart';

/// 生产默认的适配器提供方：真实 HTTP 取数。
PlatformAdapter? defaultAdapterProvider(
  SyncPlatform platform,
  String cookie,
  HttpTransport transport,
) {
  switch (platform) {
    case SyncPlatform.bilibili:
      return BilibiliAdapter(transport: transport, cookie: cookie);
    case SyncPlatform.zhihu:
      return ZhihuAdapter(transport: transport, cookie: cookie);
    case SyncPlatform.xiaoheihe:
      return XiaoheiheAdapter(transport: transport, cookie: cookie);
    case SyncPlatform.xiaohongshu:
    case SyncPlatform.tieba:
      // 这两档本轮不可用，不给适配器（也就不会有任何请求）。
      return null;
  }
}

/// 按 #192 的适配器列出收藏夹。
///
/// **四种情形严格分开**（#195 §6.1；墨渊 2026-12-11 采纳的对照表）：
/// - 不可用档 → **零请求**，直接给「不可用」，**不说「没有收藏夹」**；
/// - 凭证缺失或过期 → `loginExpired`（登录提示），**与空列表分开**；
/// - 限流 / 网络失败 → `rateLimited` / `network`；
/// - 登录有效但没有收藏夹 → `noFolders`（中性提示）。
Future<FolderLoadResult> loadFoldersWithAdapters(
  SyncPlatform platform, {
  required CredentialStore? credentials,
  required PlatformAdapterProvider? provider,
}) async {
  if (!platform.selectable) {
    return const FolderLoadResult.failed(FolderLoadFailure.unavailable);
  }
  if (credentials == null || provider == null) {
    return const FolderLoadResult.failed(FolderLoadFailure.network);
  }
  final String? cookie = await credentials.loadCookie(platform.name);
  if (cookie == null || cookie.isEmpty) {
    // 没凭证：给登录提示，**不是**「还没有收藏夹」。
    return const FolderLoadResult.failed(FolderLoadFailure.loginExpired);
  }
  final PlatformAdapter? adapter = provider(platform, cookie);
  if (adapter == null) {
    return const FolderLoadResult.failed(FolderLoadFailure.network);
  }
  final LoginStatus login = await adapter.checkLogin();
  switch (login) {
    case LoginStatus.notLoggedIn:
      return const FolderLoadResult.failed(FolderLoadFailure.loginExpired);
    case LoginStatus.riskControl:
      return const FolderLoadResult.failed(FolderLoadFailure.rateLimited);
    case LoginStatus.networkError:
      return const FolderLoadResult.failed(FolderLoadFailure.network);
    case LoginStatus.valid:
      break;
  }
  final List<RemoteFolder> folders = await adapter.listFolders();
  if (folders.isEmpty) {
    return const FolderLoadResult.failed(FolderLoadFailure.noFolders);
  }
  return FolderLoadResult.folders(folders
      .map((RemoteFolder folder) => PlatformFolder(
            id: folder.id,
            name: folder.name,
            // 不显示平台给的条目数（墨渊 2026-12-11 裁定）：#213 实测平台自称 236、
            // 它自己的列表只有 235，那个数字自己都跟列表对不上。
            count: 0,
          ))
      .toList());
}
