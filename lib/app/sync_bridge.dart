/// 外壳与同步服务之间的桥：读平台收藏夹、按用户勾选构造同步源。
///
/// 页面（P-05/P-06/P-07）不直连网络与数据库，只吃 [OnboardSyncController]；
/// 本文件是唯一把 B站适配器、凭证端口与同步引擎接起来的地方，测试可替换
/// [ShellSyncBridge] 注入假实现，不碰页面代码。
library;

import '../adapters/bilibili/bilibili_adapter.dart';
import '../adapters/bilibili/bilibili_types.dart';
import '../bootstrap/bootstrap.dart';
import '../core/core.dart';
import '../pages/onboard/onboard.dart';
import '../sync/sync.dart';

/// 读取收藏夹的结果：成功给列表，失败时保留已读到的部分（不丢已选项）。
class ShellFolderResult {
  /// 创建结果。
  const ShellFolderResult({required this.folders, required this.failed});

  /// 平台侧收藏夹（失败时可能为空）。
  final List<SyncFolderView> folders;

  /// 读取是否失败（超时/未登录/接口报错）。
  final bool failed;
}

/// 外壳同步桥。
abstract class ShellSyncBridge {
  /// 读某平台可同步的收藏夹。
  Future<ShellFolderResult> folders(Platform platform);

  /// 按 P-05 的勾选构造同步控制器；没有可同步来源时返回 null。
  OnboardSyncController? create(
    OnboardSyncSelection selection,
    List<SyncFolderView> folders,
  );
}

/// B站实现：收藏夹来自 `x/v3/fav/folder/created/list-all`，同步源为
/// [BilibiliFavoriteSource] 与 [BilibiliLikeSource]。
class BilibiliSyncBridge implements ShellSyncBridge {
  /// 创建桥。[adapter] 便于测试注入假传输；不传时走真实 HTTP 传输。
  BilibiliSyncBridge({required this.graph, BilibiliAdapter? adapter})
    : _adapter = adapter ?? BilibiliAdapter();

  /// 装配图（取同步引擎与凭证端口）。
  final AppGraph graph;

  final BilibiliAdapter _adapter;

  /// 一次 folders() 读到的本人 mid（点赞源要用）。
  int? _mid;

  @override
  Future<ShellFolderResult> folders(Platform platform) async {
    if (platform != Platform.bilibili) {
      return const ShellFolderResult(folders: <SyncFolderView>[], failed: true);
    }
    final String? cookie = await graph.credentials.credentialFor(
      Platform.bilibili.wire,
    );
    final AdapterResult<LoginState> login = await _adapter.checkLogin(
      CredentialRef(cookie: cookie),
    );
    final LoginState? state = login.valueOrNull;
    if (state == null || !state.isLoggedIn || state.mid == null) {
      return const ShellFolderResult(folders: <SyncFolderView>[], failed: true);
    }
    _mid = state.mid;
    final AdapterResult<List<FavoriteFolder>> result = await _adapter
        .fetchFavoriteFolders(
          upMid: state.mid!,
          credential: CredentialRef(cookie: cookie),
        );
    final List<FavoriteFolder>? folders = result.valueOrNull;
    if (folders == null) {
      return const ShellFolderResult(folders: <SyncFolderView>[], failed: true);
    }
    return ShellFolderResult(
      folders: <SyncFolderView>[
        for (final FavoriteFolder folder in folders)
          SyncFolderView(
            id: folder.id,
            name: folder.title,
            itemCount: folder.mediaCount,
          ),
      ],
      failed: false,
    );
  }

  @override
  OnboardSyncController? create(
    OnboardSyncSelection selection,
    List<SyncFolderView> folders,
  ) {
    Future<String?> credential() =>
        graph.credentials.credentialFor(Platform.bilibili.wire);

    final List<OnboardSyncSource> sources = <OnboardSyncSource>[];
    int expectedTotal = 0;
    for (final SyncFolderView folder in folders) {
      if (!selection.folderIds.contains(folder.id)) {
        continue;
      }
      expectedTotal += folder.itemCount;
      sources.add(
        OnboardSyncSource(
          cursorKey: 'bib:${Platform.bilibili.wire}:fav:${folder.id}',
          source: BilibiliFavoriteSource(
            adapter: _adapter,
            folderId: folder.id,
            folderName: folder.name,
            credential: credential,
          ),
        ),
      );
    }
    final int? mid = _mid;
    if (selection.likePlatforms.contains(Platform.bilibili) && mid != null) {
      sources.add(
        OnboardSyncSource(
          cursorKey: 'bib:${Platform.bilibili.wire}:like',
          source: BilibiliLikeSource(
            adapter: _adapter,
            mid: mid,
            credential: credential,
          ),
        ),
      );
    }
    if (sources.isEmpty) {
      return null;
    }
    return OnboardSyncController(
      engine: graph.engine,
      accountId: 'bilibili:${_mid ?? 'anon'}',
      platform: Platform.bilibili,
      sources: sources,
      expectedTotal: expectedTotal,
    );
  }
}
