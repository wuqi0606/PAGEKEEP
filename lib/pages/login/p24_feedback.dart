/// P-24 全局状态与反馈：横幅堆栈、同步角标与 toast 的宿主组件。
///
/// 依据 #35 P-24 与 #53 第 4 节：
/// - 三类主横幅：登录过期（fail.auth_expired / btn.relogin）、限流等待
///   （fail.limit_wait / btn.retry_later）、写操作待确认（fail.unknown_banner /
///   fail.recheck）；另带同步中、部分结果、离线三条汇总横幅；
/// - 多条并存按 error > warn > info 排序，同平台同类型合并为一条，最多同显
///   3 条；本层只承载横幅/角标/toast，业务页面不自己弹全屏错误；
/// - 登录过期横幅由 [LoginStatusBannerBridge] 从 [LoginSessionBus] 同步，
///   重登成功后自动消失。
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/cmp_foundation.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/cmp_banner.dart';
import 'copy.dart';
import 'login_session.dart';
import 'platform_map.dart';

/// 全局横幅类型（P-24 的六类：三类主横幅 + 同步中/部分结果/离线汇总）。
enum FeedbackBannerType {
  /// 登录过期（error）。
  authExpired,

  /// 限流等待（warn，含建议等待时间）。
  limit,

  /// 写操作待确认（warn）。
  unknownWrite,

  /// 同步中（info）。
  syncing,

  /// 部分结果（warn）。
  partial,

  /// 离线（warn）。
  offline,
}

/// 一条全局横幅的语义数据；文案由视图按 [FeedbackBannerType] 查 copy key 生成。
class FeedbackBannerSpec {
  /// 创建横幅数据。
  const FeedbackBannerSpec({
    required this.type,
    this.platformLabel,
    this.expiredCount,
    this.waitTime,
    this.readCount,
    this.folderIndex,
    this.folderTotal,
    this.action,
  });

  /// 横幅类型。
  final FeedbackBannerType type;

  /// 平台展示文字（同平台合并用）。
  final String? platformLabel;

  /// 多平台同时过期的合并数量。
  final int? expiredCount;

  /// 限流建议等待时间（如「30 分钟」）。
  final String? waitTime;

  /// 已读取条数（限流/同步中）。
  final int? readCount;

  /// 当前收藏夹序号（同步中）。
  final int? folderIndex;

  /// 收藏夹总数（同步中）。
  final int? folderTotal;

  /// 动作回调（重新登录/稍后重试/重新检查/取消同步/查看失败明细）。
  final VoidCallback? action;

  /// 展示用标题（诊断，不进界面）。
  String get debugLabel => type.name;
}

/// 横幅控制器：显示、合并、排序（error > warn > info）与最多同显 3 条。
class FeedbackBannerController extends ChangeNotifier {
  /// 创建控制器。
  FeedbackBannerController({this.maxBanners = 3});

  /// 同屏最多横幅数（#53 4.3：最多同显 3 条）。
  final int maxBanners;

  final List<FeedbackBannerSpec> _banners = <FeedbackBannerSpec>[];

  /// 当前横幅（已按 error > warn > info 排序）。
  List<FeedbackBannerSpec> get banners =>
      List<FeedbackBannerSpec>.unmodifiable(_banners);

  /// 显示一条横幅：同平台同类型合并（替换），超出上限折叠最低优先级。
  void show(FeedbackBannerSpec spec) {
    final int existing = _banners.indexWhere(
      (FeedbackBannerSpec banner) =>
          banner.type == spec.type &&
          banner.platformLabel == spec.platformLabel,
    );
    if (existing >= 0) {
      _banners[existing] = spec;
    } else {
      _banners.add(spec);
    }
    _sort();
    _trim();
    notifyListeners();
  }

  /// 收起某类横幅（platformLabel 为 null 时收全部同类）。
  void dismiss(FeedbackBannerType type, {String? platformLabel}) {
    _banners.removeWhere(
      (FeedbackBannerSpec banner) =>
          banner.type == type &&
          (platformLabel == null || banner.platformLabel == platformLabel),
    );
    notifyListeners();
  }

  /// 清空全部横幅。
  void clear() {
    _banners.clear();
    notifyListeners();
  }

  /// 是否显示了某类横幅。
  bool contains(FeedbackBannerType type) =>
      _banners.any((FeedbackBannerSpec banner) => banner.type == type);

  int _rank(FeedbackBannerType type) {
    switch (type) {
      case FeedbackBannerType.authExpired:
        return 0; // error
      case FeedbackBannerType.limit:
      case FeedbackBannerType.unknownWrite:
      case FeedbackBannerType.partial:
      case FeedbackBannerType.offline:
        return 1; // warn
      case FeedbackBannerType.syncing:
        return 2; // info
    }
  }

  void _sort() {
    final List<int> order = List<int>.generate(_banners.length, (int i) => i);
    order.sort((int a, int b) {
      final int byRank = _rank(_banners[a].type)
          .compareTo(_rank(_banners[b].type));
      return byRank != 0 ? byRank : a.compareTo(b);
    });
    final List<FeedbackBannerSpec> sorted = <FeedbackBannerSpec>[
      for (final int index in order) _banners[index],
    ];
    _banners
      ..clear()
      ..addAll(sorted);
  }

  void _trim() {
    while (_banners.length > maxBanners) {
      _banners.removeLast();
    }
  }
}

/// P-24 横幅堆栈宿主：挂在应用外壳层，覆盖所有路由。
class P24GlobalFeedbackLayer extends StatelessWidget {
  /// 创建全局横幅层。
  const P24GlobalFeedbackLayer({
    super.key,
    required this.copy,
    required this.controller,
    this.onRelogin,
    this.onRetryLater,
    this.onRecheck,
    this.onCancelSync,
    this.onViewFailures,
  });

  /// 文案源。
  final LoginCopy copy;

  /// 横幅控制器。
  final FeedbackBannerController controller;

  /// 重新登录（登录过期横幅）。
  final VoidCallback? onRelogin;

  /// 稍后重试（限流横幅）。
  final VoidCallback? onRetryLater;

  /// 重新检查（写操作待确认横幅）。
  final VoidCallback? onRecheck;

  /// 取消同步（同步中横幅）。
  final VoidCallback? onCancelSync;

  /// 查看失败明细（部分结果横幅）。
  final VoidCallback? onViewFailures;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, Widget? child) {
        final List<FeedbackBannerSpec> shown = controller.banners
            .take(controller.maxBanners)
            .toList(growable: false);
        if (shown.isEmpty) {
          return const SizedBox.shrink();
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (int i = 0; i < shown.length; i++)
              Padding(
                padding: EdgeInsets.only(
                  bottom: i == shown.length - 1 ? 0 : AppSpacing.s2,
                ),
                child: _bannerFor(shown[i]),
              ),
          ],
        );
      },
    );
  }

  Widget _bannerFor(FeedbackBannerSpec banner) {
    final (
      CmpBannerTone tone,
      String message,
      String? actionLabel,
    ) = switch (banner.type) {
      FeedbackBannerType.authExpired => (
        CmpBannerTone.error,
        _authExpiredMessage(banner),
        copy.text('btn.relogin'),
      ),
      FeedbackBannerType.limit => (
        CmpBannerTone.warn,
        '${copy.format('fail.limit_wait', <String, String>{'time': banner.waitTime ?? ''})} ${copy.text('fail.limit_note')}',
        copy.text('btn.retry_later'),
      ),
      FeedbackBannerType.unknownWrite => (
        CmpBannerTone.warn,
        '${copy.text('fail.unknown_banner')} ${copy.text('guide.unknown_write_note')}',
        copy.text('fail.recheck'),
      ),
      FeedbackBannerType.partial => (
        CmpBannerTone.warn,
        copy.text('status.partial'),
        copy.text('btn.view_failures'),
      ),
      FeedbackBannerType.offline => (
        CmpBannerTone.warn,
        '${copy.text('offline.global')} ${copy.text('offline.recover_note')}',
        null,
      ),
      FeedbackBannerType.syncing => (
        CmpBannerTone.info,
        copy.format('status.syncing_detail', <String, String>{
          'platform': banner.platformLabel ?? '',
          'i': '${banner.folderIndex ?? 1}',
          'n': '${banner.folderTotal ?? 1}',
          'count': '${banner.readCount ?? 0}',
        }),
        copy.text('btn.cancel_sync'),
      ),
    };
    return CmpBanner(
      tone: tone,
      message: message,
      actionLabel: actionLabel,
      onAction: banner.action ?? _defaultAction(banner.type),
    );
  }

  String _authExpiredMessage(FeedbackBannerSpec banner) {
    final int count = banner.expiredCount ?? 0;
    if (count > 1) {
      return copy.format('fail.expired_multi', <String, String>{'n': '$count'});
    }
    final String platform =
        banner.platformLabel ?? loginPlatformLabel(Platform.bilibili);
    // 文案模板以平台名开头（#53 4.1：平台名替换）；锚点是模板里的「登录」
    // 二字，只做数据级替换，不是页面 UI 文案字面量。
    const String anchor = '登录';
    final String template = copy.text('fail.auth_expired');
    final int cut = template.indexOf(anchor);
    if (cut <= 0) {
      return template;
    }
    return template.replaceFirst(template.substring(0, cut), platform);
  }

  VoidCallback? _defaultAction(FeedbackBannerType type) {
    return switch (type) {
      FeedbackBannerType.authExpired => onRelogin,
      FeedbackBannerType.limit => onRetryLater,
      FeedbackBannerType.unknownWrite => onRecheck,
      FeedbackBannerType.syncing => onCancelSync,
      FeedbackBannerType.partial => onViewFailures,
      FeedbackBannerType.offline => null,
    };
  }
}

/// 同步中角标（顶栏/侧栏底部，info 色）。
class P24SyncBadge extends StatelessWidget {
  /// 创建同步角标。
  const P24SyncBadge({super.key, required this.copy, this.visible = true});

  /// 文案源。
  final LoginCopy copy;

  /// 是否显示。
  final bool visible;

  @override
  Widget build(BuildContext context) {
    if (!visible) {
      return const SizedBox.shrink();
    }
    final CmpPalette palette = cmpPaletteOf(context);
    return Semantics(
      label: copy.text('status.syncing'),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s2,
          vertical: AppSpacing.s1,
        ),
        decoration: BoxDecoration(
          color: palette.infoSoft,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              width: 8,
              height: 8,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.info,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.s1),
            Text(
              copy.text('status.syncing'),
              style: TextStyle(
                fontSize: AppTextSize.bodySm,
                color: palette.info,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 全局 toast 控制器（2 秒自动消失、底部居中，a11y polite）。
class ToastController extends ChangeNotifier {
  /// 创建 toast 控制器。
  ToastController({this.duration = const Duration(seconds: 2)});

  /// 显示时长（#53 4.5：2 秒）。
  final Duration duration;

  Timer? _timer;
  String? _message;
  bool _disposed = false;

  /// 当前 toast 文案（null = 无）。
  String? get message => _message;

  /// 显示一条 toast（重复显示时重新计时）。
  void show(String message) {
    _message = message;
    _notify();
    _timer?.cancel();
    _timer = Timer(duration, () {
      _message = null;
      _notify();
    });
  }

  /// 立即收起。
  void clear() {
    _timer?.cancel();
    _timer = null;
    _message = null;
    _notify();
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}

/// 全局 toast 宿主：底部居中，键盘弹起时由外壳上移。
class P24ToastHost extends StatelessWidget {
  /// 创建 toast 宿主。
  const P24ToastHost({super.key, required this.controller});

  /// toast 控制器。
  final ToastController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, Widget? child) {
        final String? message = controller.message;
        if (message == null) {
          return const SizedBox.shrink();
        }
        final CmpPalette palette = cmpPaletteOf(context);
        return Semantics(
          liveRegion: true,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s4),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s3,
                  vertical: AppSpacing.s2,
                ),
                decoration: BoxDecoration(
                  color: palette.text,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Text(
                  message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: AppTextSize.bodySm,
                    color: palette.surface,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 登录过期 → P-24 横幅的桥：总线变化时自动显示/收起过期横幅。
class LoginStatusBannerBridge {
  /// 创建桥。
  LoginStatusBannerBridge({
    required this.bus,
    required this.banners,
    this.onRelogin,
  });

  /// 登录状态总线。
  final LoginSessionBus bus;

  /// 横幅控制器。
  final FeedbackBannerController banners;

  /// 重新登录入口（由外壳接到 P-03/P-04）。
  final VoidCallback? onRelogin;

  /// 开始监听（外壳初始化时调用）。
  void start() {
    bus.addListener(_sync);
    _sync();
  }

  /// 停止监听（外壳销毁时调用）。
  void dispose() {
    bus.removeListener(_sync);
  }

  void _sync() {
    final List<Platform> expired = bus.expiredPlatforms;
    if (expired.isEmpty) {
      banners.dismiss(FeedbackBannerType.authExpired);
      return;
    }
    if (expired.length == 1) {
      banners.show(
        FeedbackBannerSpec(
          type: FeedbackBannerType.authExpired,
          platformLabel: loginPlatformLabel(expired.single),
          action: onRelogin,
        ),
      );
      return;
    }
    banners.show(
      FeedbackBannerSpec(
        type: FeedbackBannerType.authExpired,
        expiredCount: expired.length,
        action: onRelogin,
      ),
    );
  }
}
