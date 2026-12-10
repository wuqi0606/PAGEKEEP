/// P-05 同步范围选择：勾选收藏夹与点赞范围，然后开始同步。
///
/// 状态（#35 P-05）：默认全选 / 空（收藏夹为空）/ 失败（读取收藏夹超时，
/// 已加载的勾选保留）/ 离线（全部禁用）。点赞置灰规则按 #11 实测口径：
/// B站与小红书可勾选（小红书接口名未确认），知乎、贴吧、小黑盒置灰并注明原因。
library;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../ui/cmp_foundation.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/cmp_banner.dart';
import '../../ui/widgets/cmp_buttons.dart';
import '../../ui/widgets/cmp_check_row.dart';
import '../../ui/widgets/cmp_empty_state.dart';
import '../../ui/widgets/cmp_note.dart';
import 'copy.dart';
import 'models.dart';
import 'platform_map.dart';

/// P-05 同步范围选择页。
class P05SyncScopePage extends StatefulWidget {
  /// 创建范围选择页。
  ///
  /// [folders] 来自同步服务（平台侧收藏夹）；[likes] 为点赞能力表；
  /// [foldersFailed] 为读取收藏夹失败（超时/网络），[onRetryFolders] 重试。
  const P05SyncScopePage({
    super.key,
    required this.copy,
    required this.folders,
    required this.likes,
    this.connectivity = true,
    this.foldersFailed = false,
    this.onRetryFolders,
    this.onBackToPlatforms,
    this.onStart,
  });

  /// 文案源。
  final OnboardCopy copy;

  /// 平台侧收藏夹。
  final List<SyncFolderView> folders;

  /// 点赞能力选项。
  final List<OnboardLikeScope> likes;

  /// 连通性（false = 离线：全部禁用）。
  final bool connectivity;

  /// 读取收藏夹是否失败。
  final bool foldersFailed;

  /// 重试读取收藏夹（不清空已选项）。
  final VoidCallback? onRetryFolders;

  /// 返回平台选择（空态动作）。
  final VoidCallback? onBackToPlatforms;

  /// 开始同步（拿到勾选结果）。
  final void Function(OnboardSyncSelection selection)? onStart;

  @override
  State<P05SyncScopePage> createState() => _P05SyncScopePageState();
}

class _P05SyncScopePageState extends State<P05SyncScopePage> {
  /// null = 默认全选；非 null 时按用户改动记录。
  Set<String>? _folderSelection;
  Set<Platform>? _likeSelection;

  @override
  void didUpdateWidget(P05SyncScopePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 收藏夹列表变化（首轮加载完成 / 重试成功）：按上一次勾选合并，不清空全选。
    // 仍存在的保留勾选，新增的默认选中，消失的不留；用户从没动过时保持默认全选。
    final Set<String> oldFolderIds = <String>{
      for (final SyncFolderView folder in oldWidget.folders) folder.id,
    };
    final Set<String> newFolderIds = <String>{
      for (final SyncFolderView folder in widget.folders) folder.id,
    };
    if (!_sameSet<String>(oldFolderIds, newFolderIds)) {
      final Set<String>? previous = _folderSelection;
      _folderSelection = previous == null
          ? null
          : <String>{
              for (final String id in newFolderIds)
                if (previous.contains(id) || !oldFolderIds.contains(id)) id,
            };
    }
    final Set<Platform> oldLikePlatforms = <Platform>{
      for (final OnboardLikeScope like in oldWidget.likes) like.platform,
    };
    final Set<Platform> newLikePlatforms = <Platform>{
      for (final OnboardLikeScope like in widget.likes) like.platform,
    };
    if (!_sameSet<Platform>(oldLikePlatforms, newLikePlatforms)) {
      final Set<Platform>? previous = _likeSelection;
      _likeSelection = previous == null
          ? null
          : <Platform>{
              for (final Platform platform in newLikePlatforms)
                if (previous.contains(platform) ||
                    !oldLikePlatforms.contains(platform))
                  platform,
            };
    }
  }

  static bool _sameSet<T>(Set<T> a, Set<T> b) =>
      a.length == b.length && a.containsAll(b);

  bool _folderSelected(SyncFolderView folder) =>
      _folderSelection?.contains(folder.id) ?? true;

  bool _likeSelected(OnboardLikeScope like) =>
      (_likeSelection?.contains(like.platform) ?? true) && like.enabled;

  void _toggleFolder(SyncFolderView folder, bool checked) {
    final Set<String> next = <String>{
      for (final SyncFolderView f in widget.folders)
        if (_folderSelected(f)) f.id,
    };
    if (checked) {
      next.add(folder.id);
    } else {
      next.remove(folder.id);
    }
    setState(() => _folderSelection = next);
  }

  void _toggleLike(OnboardLikeScope like, bool checked) {
    final Set<Platform> next = <Platform>{
      for (final OnboardLikeScope l in widget.likes)
        if (_likeSelected(l)) l.platform,
    };
    if (checked) {
      next.add(like.platform);
    } else {
      next.remove(like.platform);
    }
    setState(() => _likeSelection = next);
  }

  @override
  Widget build(BuildContext context) {
    final OnboardCopy copy = widget.copy;
    final bool offline = !widget.connectivity;
    final bool foldersEmpty = widget.folders.isEmpty && !widget.foldersFailed;
    final Set<String> selectedFolders = <String>{
      for (final SyncFolderView f in widget.folders)
        if (_folderSelected(f)) f.id,
    };
    final Set<Platform> selectedLikes = <Platform>{
      for (final OnboardLikeScope like in widget.likes)
        if (_likeSelected(like)) like.platform,
    };
    final bool canStart =
        !offline &&
        !widget.foldersFailed &&
        (selectedFolders.isNotEmpty || selectedLikes.isNotEmpty);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (offline) ...<Widget>[
            CmpBanner(
              tone: CmpBannerTone.warn,
              message: copy.text('offline.sync'),
            ),
            const SizedBox(height: AppSpacing.s3),
          ],
          if (widget.foldersFailed) ...<Widget>[
            CmpBanner(
              tone: CmpBannerTone.error,
              message: copy.text('fail.folders_timeout'),
              actionLabel: copy.text('btn.retry'),
              onAction: widget.onRetryFolders,
            ),
            const SizedBox(height: AppSpacing.s3),
          ],
          if (foldersEmpty)
            CmpEmptyState(
              title: copy.text('empty.folder.title'),
              description: copy.text('empty.folder.desc'),
              actionLabel: copy.text('btn.go_connect'),
              onAction: widget.onBackToPlatforms,
            )
          else
            for (final SyncFolderView folder in widget.folders)
              CmpCheckRow(
                label: _folderRowLabel(folder),
                checked: _folderSelected(folder),
                enabled: !offline,
                // 离线禁用原因由离线横幅统一给出（P-05 离线态：勾选全部禁用）。
                disabledReason: offline ? '' : null,
                onChanged: (bool value) => _toggleFolder(folder, value),
              ),
          for (final OnboardLikeScope like in widget.likes)
            CmpCheckRow(
              label: _likeLabel(like),
              checked: _likeSelected(like),
              enabled: like.enabled && !offline,
              // 置灰原因已写在勾选行文案里（如「点赞 · 知乎（未验证：…）」），
              // 组件要求非空 disabledReason，这里传空串避免重复。
              disabledReason: like.enabled ? (offline ? '' : null) : '',
              onChanged: (bool value) => _toggleLike(like, value),
            ),
          const SizedBox(height: AppSpacing.s4),
          CmpNote(text: copy.text('guide.batch_note')),
          const SizedBox(height: AppSpacing.s2),
          CmpNote(text: copy.text('guide.sync_scope_note')),
          const SizedBox(height: AppSpacing.s4),
          Align(
            alignment: Alignment.centerLeft,
            child: CmpButton(
              label: copy.text('btn.start_sync'),
              variant: CmpButtonVariant.primary,
              onPressed: canStart
                  ? () => widget.onStart?.call(
                      OnboardSyncSelection(
                        folderIds: selectedFolders,
                        likePlatforms: selectedLikes,
                      ),
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  /// 收藏夹行文案：优先 P-05 专属 key scope.folder_row「收藏 · {label}（{n} 条）」
  /// （#58 走查 7.1）；外壳快照尚未补这条 key 时回退旧的 filter.folder_row，
  /// 避免真机缺 key 抛错（快照补缺见 #75 Thread / 项目记忆 plan-keys-wiring）。
  String _folderRowLabel(SyncFolderView folder) {
    final OnboardCopy copy = widget.copy;
    final String key = copy.has('scope.folder_row')
        ? 'scope.folder_row'
        : 'filter.folder_row';
    return copy.format(key, <String, String>{
      'label': folder.name,
      'n': '${folder.itemCount}',
    });
  }

  String _likeLabel(OnboardLikeScope like) {
    final OnboardCopy copy = widget.copy;
    final String platformLabel = cmpPlatformOf(like.platform).label;
    switch (like.support) {
      case OnboardLikeSupport.verified:
        return copy.format(like.labelKey, <String, String>{
          'label': platformLabel,
          'n': like.itemCount == null ? '—' : '${like.itemCount}',
        });
      case OnboardLikeSupport.unconfirmed:
      case OnboardLikeSupport.unverified:
        return copy.text(like.labelKey);
    }
  }
}
