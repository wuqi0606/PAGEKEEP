/// P-02 平台选择与接入总览：六张来源卡（五个平台 + 浏览器书签）的状态与入口。
///
/// 状态（#35 P-02）：默认 / 空（六类来源全未接入）/ 失败（凭证过期）/
/// 离线；卡片状态机：未接入 → 登录中 → 已接入 → 已过期；待预研与仅安卓端
/// 为禁用态并给原因。账号状态由外壳经 [OnboardAccountDirectory] 从
/// AppGraph 凭证端口解析后传入（只读，不展示凭证原文）。
library;

import 'package:material_ui/material_ui.dart';

import '../../ui/cmp_foundation.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/cmp_banner.dart';
import '../../ui/widgets/cmp_buttons.dart';
import '../../ui/widgets/cmp_card.dart';
import '../../ui/widgets/cmp_note.dart';
import 'copy.dart';
import 'format.dart';
import 'models.dart';
import 'platform_map.dart';

/// P-02 平台选择与接入总览页。
class P02PlatformOverviewPage extends StatelessWidget {
  /// 创建总览页。
  ///
  /// [accounts] 是已解析的账号列表（五个平台各一条）；[bookmark] 为书签卡
  /// 状态；[syncing] 为同步任务是否在跑（与 P-06 同源，跑时按钮换成「同步中」
  /// 且不可重复触发）；[onOpenPlatform] 打开平台接入（P-03/P-04）。
  const P02PlatformOverviewPage({
    super.key,
    required this.copy,
    required this.accounts,
    this.bookmark = const OnboardBookmarkCard(),
    this.connectivity = true,
    this.syncing = false,
    this.onOpenPlatform,
    this.onRelogin,
    this.onSyncNow,
    this.onOpenBookmark,
  });

  /// 文案源。
  final OnboardCopy copy;

  /// 已解析的账号列表。
  final List<OnboardAccount> accounts;

  /// 书签来源卡片状态。
  final OnboardBookmarkCard bookmark;

  /// 连通性（false = 离线：平台卡禁用、横幅提示）。
  final bool connectivity;

  /// 同步中标记。
  final bool syncing;

  /// 打开某个平台（登录/重新登录）。
  final void Function(OnboardAccount account)? onOpenPlatform;

  /// 重新登录（凭证过期横幅动作）。
  final void Function(OnboardAccount account)? onRelogin;

  /// 立即同步。
  final VoidCallback? onSyncNow;

  /// 打开书签导入。
  final VoidCallback? onOpenBookmark;

  @override
  Widget build(BuildContext context) {
    final bool offline = !connectivity;
    final bool anyConnected =
        accounts.any(
          (OnboardAccount a) => a.status == OnboardAccountStatus.connected,
        ) ||
        bookmark.state == OnboardBookmarkState.imported;
    OnboardAccount? expired;
    for (final OnboardAccount a in accounts) {
      if (a.status == OnboardAccountStatus.expired) {
        expired = a;
        break;
      }
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (offline) ...<Widget>[
            CmpBanner(
              tone: CmpBannerTone.warn,
              message: copy.text('offline.overview'),
            ),
            const SizedBox(height: AppSpacing.s3),
          ],
          if (expired != null) ...<Widget>[
            CmpBanner(
              tone: CmpBannerTone.error,
              message: copy.text('fail.auth_expired'),
              actionLabel: copy.text('btn.relogin'),
              onAction: onRelogin == null ? null : () => onRelogin!(expired!),
            ),
            const SizedBox(height: AppSpacing.s3),
          ],
          if (!anyConnected)
            CmpBanner(
              tone: CmpBannerTone.info,
              message: copy.text('empty.overview_banner'),
            )
          else
            CmpBanner(
              tone: CmpBannerTone.info,
              message: copy.text('guide.xhs_note'),
            ),
          const SizedBox(height: AppSpacing.s4),
          Wrap(
            spacing: AppSpacing.s3,
            runSpacing: AppSpacing.s3,
            children: <Widget>[
              for (final OnboardAccount account in accounts)
                SizedBox(
                  width: 300,
                  child: _platformCard(account, offline: offline),
                ),
              SizedBox(
                width: 300,
                child: _tappable(
                  onOpenBookmark,
                  CmpSourceCard(
                    platform: CmpPlatform.browser,
                    title: CmpPlatform.browser.label,
                    status: bookmark.state == OnboardBookmarkState.imported
                        ? CmpSourceCardStatus.connected
                        : CmpSourceCardStatus.disconnected,
                    statusText: bookmark.state == OnboardBookmarkState.imported
                        ? copy.text('status.connected')
                        : copy.text('status.disconnected'),
                    subtitle: bookmark.state == OnboardBookmarkState.imported
                        ? copy.format('status.sync_info', <String, String>{
                            'time': formatOnboardTime(
                              copy,
                              bookmark.lastImportedAt,
                            ),
                            'count': '${bookmark.itemCount}',
                          })
                        : offline
                        ? copy.text('status.bookmark_offline')
                        : null,
                    onOpen: onOpenBookmark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s4),
          if (!anyConnected) CmpNote(text: copy.text('empty.overview_note')),
          const SizedBox(height: AppSpacing.s4),
          Align(
            alignment: Alignment.centerLeft,
            child: syncing
                ? CmpButton(
                    label: copy.text('status.syncing'),
                    onPressed: null,
                    variant: CmpButtonVariant.primary,
                  )
                : anyConnected
                ? CmpButton(
                    label: copy.text('btn.sync_now'),
                    onPressed: offline ? null : onSyncNow,
                    variant: CmpButtonVariant.primary,
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _platformCard(OnboardAccount account, {required bool offline}) {
    final (
      CmpSourceCardStatus cardStatus,
      String statusText,
      String? hint,
    ) = switch (account.status) {
      OnboardAccountStatus.connected => (
        CmpSourceCardStatus.connected,
        copy.text('status.connected'),
        _connectedSubtitle(account),
      ),
      OnboardAccountStatus.expired => (
        CmpSourceCardStatus.expired,
        copy.text('status.expired'),
        copy.text('fail.auth_expired'),
      ),
      OnboardAccountStatus.loginInProgress => (
        CmpSourceCardStatus.needsNetwork,
        copy.text('status.syncing'),
        copy.text('status.login_success'),
      ),
      OnboardAccountStatus.research => (
        CmpSourceCardStatus.research,
        copy.text('status.research'),
        copy.text('status.research_reason'),
      ),
      OnboardAccountStatus.androidOnly => (
        CmpSourceCardStatus.androidOnly,
        copy.text('status.android_only'),
        copy.text('status.android_only_reason'),
      ),
      OnboardAccountStatus.disconnected => (
        CmpSourceCardStatus.disconnected,
        copy.text('status.disconnected'),
        null,
      ),
    };
    final bool enabled =
        !offline &&
        account.status != OnboardAccountStatus.research &&
        account.status != OnboardAccountStatus.androidOnly &&
        account.status != OnboardAccountStatus.loginInProgress;
    final VoidCallback? onOpen = enabled && onOpenPlatform != null
        ? () => onOpenPlatform!(account)
        : null;
    return _tappable(
      onOpen,
      CmpSourceCard(
        platform: cmpPlatformOf(account.platform),
        title: cmpPlatformOf(account.platform).label,
        status: offline ? CmpSourceCardStatus.needsNetwork : cardStatus,
        statusText: statusText,
        subtitle: hint,
        onOpen: onOpen,
      ),
    );
  }

  /// CmpSourceCard 的鼠标点击要靠外层 GestureDetector（组件只做了键盘激活），
  /// 回调为 null 时不包，保持「不可点」语义。
  Widget _tappable(VoidCallback? onOpen, Widget child) {
    if (onOpen == null) {
      return child;
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onOpen,
      child: child,
    );
  }

  String? _connectedSubtitle(OnboardAccount account) {
    final String name = account.displayName;
    final String time = formatOnboardTime(copy, account.lastSyncAt);
    if (name.isEmpty) {
      return time;
    }
    return '$name · $time';
  }
}
