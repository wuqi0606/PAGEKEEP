/// P-01 首次引导页：一屏说明产品做什么，给出平台接入与浏览器书签两条路径。
///
/// 状态（#35 P-01）：默认 / 已跳过 / 失败（书签探测失败）/ 离线；
/// 本页本身是空库入口，按规格豁免独立空态。
/// 文案全部来自 [OnboardCopy]（key 见 copy/ui-strings.json）。
library;

import 'package:material_ui/material_ui.dart';

import '../../ui/cmp_foundation.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/cmp_banner.dart';
import '../../ui/widgets/cmp_buttons.dart';
import '../../ui/widgets/cmp_hero.dart';
import '../../ui/widgets/cmp_note.dart';
import 'copy.dart';
import 'models.dart';

/// P-01 首次引导页。
class P01GuidePage extends StatelessWidget {
  /// 创建引导页。
  ///
  /// [libraryItemCount] 为本地库条目数（数据层只读统计）：已有条目时本页
  /// 不出现（入口规则「已有条目直接进收藏箱」）；[firstRunDone] 为本地
  /// 首次启动标记，已跳过时不再显示跳过按钮（轻提示由外壳按 P-24 弹）。
  const P01GuidePage({
    super.key,
    required this.copy,
    this.libraryItemCount = 0,
    this.firstRunDone = false,
    this.connectivity = true,
    this.bookmark = const OnboardBookmarkCard(),
    this.onConnect,
    this.onImportBookmarks,
    this.onSkip,
  });

  /// 文案源。
  final OnboardCopy copy;

  /// 本地库条目数（只读统计）。
  final int libraryItemCount;

  /// 首次启动标记是否已置位（跳过过）。
  final bool firstRunDone;

  /// 连通性（false = 离线）。
  final bool connectivity;

  /// 书签来源状态。
  final OnboardBookmarkCard bookmark;

  /// 接入平台账号（→ P-02）。
  final VoidCallback? onConnect;

  /// 导入浏览器书签（→ P-16）。
  final VoidCallback? onImportBookmarks;

  /// 跳过引导（置 firstRunDone）。
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    if (libraryItemCount > 0) {
      return const SizedBox.shrink();
    }
    final bool offline = !connectivity;
    final bool detectFailed =
        bookmark.state == OnboardBookmarkState.detectFailed;
    final bool detecting = bookmark.state == OnboardBookmarkState.detecting;
    final VoidCallback? connectAction = offline ? null : onConnect;
    final VoidCallback? bookmarkAction = detecting ? null : onImportBookmarks;

    final String heroTitle = detectFailed
        ? copy.text('guide.detect_fallback')
        : offline
        ? copy.text('guide.offline_bookmark_first')
        : copy.text('guide.hero.title');
    final String heroDesc = detectFailed
        ? copy.text('guide.detect_fallback_desc')
        : offline
        ? copy.text('guide.offline_bookmark_desc')
        : copy.text('guide.hero.desc');

    // 失败态主按钮换成「导入 HTML 文件」路径；离线态主按钮是书签导入，
    // 平台接入按钮保留但置灰（不消失）；探测中主按钮是平台接入，书签按钮置灰。
    final String primaryLabel = detectFailed
        ? copy.text('guide.bookmark_source_file')
        : offline
        ? copy.text('btn.import_bookmarks')
        : copy.text('btn.connect');
    final VoidCallback? primaryAction = detectFailed || offline
        ? bookmarkAction
        : connectAction;
    final String secondaryLabel = detectFailed
        ? copy.text('btn.connect')
        : offline
        ? copy.text('btn.connect')
        : copy.text('btn.import_bookmarks');
    final VoidCallback? secondaryAction = detectFailed || offline
        ? connectAction
        : bookmarkAction;

    // 平台接入被禁用（离线）或书签导入被禁用（探测中）时，CmpHero 的按钮
    // 无法表达禁用态，改用同版式的排版 + 可禁用的 CmpButton。
    final bool useHero = !offline && !detecting;

    return Semantics(
      container: true,
      label: copy.text('guide.hero.title'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.s6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Spacer(),
                if (!firstRunDone)
                  CmpButton(
                    label: copy.text('btn.skip'),
                    variant: CmpButtonVariant.ghost,
                    onPressed: onSkip,
                  ),
              ],
            ),
            if (offline) ...<Widget>[
              CmpBanner(
                tone: CmpBannerTone.warn,
                message: copy.text('offline.onboarding'),
              ),
              const SizedBox(height: AppSpacing.s3),
            ],
            if (detectFailed) ...<Widget>[
              CmpBanner(
                tone: CmpBannerTone.error,
                message: copy.text('fail.detect_no_bookmark'),
                actionLabel: copy.text('btn.import_bookmarks'),
                onAction: onImportBookmarks,
              ),
              const SizedBox(height: AppSpacing.s3),
            ],
            if (useHero)
              CmpHero(
                title: heroTitle,
                description: heroDesc,
                primaryLabel: primaryLabel,
                onPrimary: primaryAction ?? () {},
                secondaryLabel: secondaryLabel,
                onSecondary: secondaryAction ?? () {},
              )
            else
              _GuideHeroFallback(
                title: heroTitle,
                description: heroDesc,
                primaryLabel: primaryLabel,
                primaryAction: primaryAction,
                secondaryLabel: secondaryLabel,
                secondaryAction: secondaryAction,
              ),
            const SizedBox(height: AppSpacing.s4),
            if (detecting) ...<Widget>[
              CmpNote(text: copy.text('guide.bookmark_file_hint')),
              const SizedBox(height: AppSpacing.s2),
            ],
            CmpNote(text: copy.text('guide.skip_note')),
          ],
        ),
      ),
    );
  }
}

/// 与 [CmpHero] 同版式的引导区，但两个按钮可以是禁用态（离线/探测中）。
class _GuideHeroFallback extends StatelessWidget {
  const _GuideHeroFallback({
    required this.title,
    required this.description,
    required this.primaryLabel,
    required this.primaryAction,
    required this.secondaryLabel,
    required this.secondaryAction,
  });

  final String title;
  final String description;
  final String primaryLabel;
  final VoidCallback? primaryAction;
  final String secondaryLabel;
  final VoidCallback? secondaryAction;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    return Semantics(
      header: true,
      label: title,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: TextStyle(
              fontSize: AppTextSize.display,
              height: AppLineHeight.display / AppTextSize.display,
              fontWeight: FontWeight.w600,
              color: palette.text,
            ),
          ),
          const SizedBox(height: AppSpacing.s2),
          Text(
            description,
            style: TextStyle(
              fontSize: AppTextSize.body,
              height: AppLineHeight.body / AppTextSize.body,
              color: palette.text,
            ),
          ),
          const SizedBox(height: AppSpacing.s4),
          Row(
            children: <Widget>[
              CmpButton(
                label: primaryLabel,
                onPressed: primaryAction,
                variant: CmpButtonVariant.primary,
              ),
              const SizedBox(width: AppSpacing.s2),
              CmpButton(
                label: secondaryLabel,
                onPressed: secondaryAction,
                variant: CmpButtonVariant.secondary,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
