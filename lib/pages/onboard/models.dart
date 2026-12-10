/// 接入与同步域的页面视图模型：页面与控制器只吃这里的值对象。
///
/// 页面不直连 SQLite、不发网络：账号/收藏夹/书签状态由外壳（路由卡）汇总后
/// 传进来，同步进度与结果由 [OnboardSyncController] 从真实引擎回填
/// （数字全部来自 [SyncRunResult]，不假造百分比）。
library;

import '../../core/core.dart';
import '../../sync/sync.dart';

/// 账号状态（P-02 卡片与 P-20 设置行的状态机）。
enum OnboardAccountStatus {
  /// 未接入。
  disconnected,

  /// 登录中（扫码/WebView 进行中，P-03/P-04 负责）。
  loginInProgress,

  /// 已接入（凭证可用）。
  connected,

  /// 凭证过期（引擎回 authExpired 后置位）。
  expired,

  /// 待预研（小黑盒：登录方式未定）。
  research,

  /// 仅安卓端（小红书 PC：按 D2 默认假设）。
  androidOnly,
}

/// 一个平台账号的页面视图。
///
/// [credentialKeyName] 只放键名/脱敏标记（如 bilibili.cookie），
/// 不放凭证原文——安全口径见 [OnboardCopy] 的 guide.security_note。
class OnboardAccount {
  /// 创建账号视图。
  const OnboardAccount({
    required this.platform,
    required this.status,
    this.displayName = '',
    this.avatarUrl = '',
    this.lastSyncAt,
    this.credentialKeyName = '',
    this.writeAllowed = true,
    this.sourceItemCount,
  });

  /// 平台（与 Item.platform 枚举一致）。
  final Platform platform;

  /// 状态。
  final OnboardAccountStatus status;

  /// 昵称（脱敏展示；空串表示未提供）。
  final String displayName;

  /// 头像地址（可空；为空时页面显示平台默认标识，不留空白）。
  final String avatarUrl;

  /// 上次同步时间（无记录为 null）。
  final DateTime? lastSyncAt;

  /// 凭证键名（只展示键名，不展示值）。
  final String credentialKeyName;

  /// 是否允许写操作到平台（P-20 开关）。
  final bool writeAllowed;

  /// 平台侧报告的可同步条数（收藏夹汇总；未知为 null）。
  final int? sourceItemCount;

  /// 复制并替换字段。
  OnboardAccount copyWith({
    OnboardAccountStatus? status,
    String? displayName,
    String? avatarUrl,
    DateTime? lastSyncAt,
    bool? writeAllowed,
    int? sourceItemCount,
  }) {
    return OnboardAccount(
      platform: platform,
      status: status ?? this.status,
      displayName: displayName ?? this.displayName,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
      credentialKeyName: credentialKeyName,
      writeAllowed: writeAllowed ?? this.writeAllowed,
      sourceItemCount: sourceItemCount ?? this.sourceItemCount,
    );
  }
}

/// 浏览器书签来源状态（P-01/P-02 的书签卡）。
enum OnboardBookmarkState {
  /// 还没有导入记录。
  none,

  /// 正在探测本机书签文件。
  detecting,

  /// 已导入。
  imported,

  /// 探测失败（文件不存在或读取异常）。
  detectFailed,
}

/// 书签来源卡片视图。
class OnboardBookmarkCard {
  /// 创建书签卡视图。
  const OnboardBookmarkCard({
    this.state = OnboardBookmarkState.none,
    this.itemCount = 0,
    this.lastImportedAt,
  });

  /// 状态。
  final OnboardBookmarkState state;

  /// 已导入条数（页面态计数）。
  final int itemCount;

  /// 上次导入时间。
  final DateTime? lastImportedAt;
}

/// 同步范围里的一个收藏夹（P-05 勾选行）。
class SyncFolderView {
  /// 创建收藏夹视图。
  const SyncFolderView({
    required this.id,
    required this.name,
    required this.itemCount,
  });

  /// 平台侧收藏夹 ID。
  final String id;

  /// 收藏夹名。
  final String name;

  /// 收藏夹条数。
  final int itemCount;
}

/// 点赞范围的可拉取性：按 docs 第 7 节 D1 的 #11 实测口径。
enum OnboardLikeSupport {
  /// 实测可拉取（B站）。
  verified,

  /// 登录态有效但接口名未确认（小红书）。
  unconfirmed,

  /// 未验证/无接口（知乎、贴吧、小黑盒）。
  unverified,
}

/// 点赞范围选项（P-05 勾选行，可拉取才可勾选）。
class OnboardLikeScope {
  /// 创建点赞选项。
  const OnboardLikeScope({
    required this.platform,
    required this.support,
    required this.labelKey,
    this.itemCount,
  });

  /// 平台。
  final Platform platform;

  /// 可拉取性。
  final OnboardLikeSupport support;

  /// 勾选行文案 key（含平台名与能力注记，见 copy/）。
  final String labelKey;

  /// 平台报告的点赞条数（未知为 null）。
  final int? itemCount;

  /// 是否可勾选。
  bool get enabled => support != OnboardLikeSupport.unverified;
}

/// P-05 的勾选结果（交给外壳装配同步端口）。
class OnboardSyncSelection {
  /// 创建选择结果。
  const OnboardSyncSelection({
    required this.folderIds,
    required this.likePlatforms,
  });

  /// 选中的收藏夹 ID（默认全选）。
  final Set<String> folderIds;

  /// 选中的点赞平台（默认全选可勾选项）。
  final Set<Platform> likePlatforms;
}

/// 同步进度快照（P-06 只读）。
class OnboardSyncSnapshot {
  /// 创建快照。
  const OnboardSyncSnapshot({
    this.running = false,
    this.currentIndex = 0,
    this.total = 1,
    this.itemsRead = 0,
    this.pagesFetched = 0,
    this.limitHit = false,
    this.stopReason,
    this.outcome,
  });

  /// 是否正在跑。
  final bool running;

  /// 当前第几个来源（0 起）。
  final int currentIndex;

  /// 来源总数。
  final int total;

  /// 已读取条数（真实页拉取累计）。
  final int itemsRead;

  /// 已拉取页数。
  final int pagesFetched;

  /// 是否触发限流（引擎 stopReason=rate_limited）。
  final bool limitHit;

  /// 引擎提前停止原因（cancel / rate_limited / retry_exhausted / truncated /
  /// not_logged_in）。
  final String? stopReason;

  /// 全部来源跑完后的结果摘要（运行中为 null）。
  final OnboardSyncOutcome? outcome;

  /// 复制并替换字段。
  OnboardSyncSnapshot copyWith({
    bool? running,
    int? currentIndex,
    int? total,
    int? itemsRead,
    int? pagesFetched,
    bool? limitHit,
    String? stopReason,
    OnboardSyncOutcome? outcome,
  }) {
    return OnboardSyncSnapshot(
      running: running ?? this.running,
      currentIndex: currentIndex ?? this.currentIndex,
      total: total ?? this.total,
      itemsRead: itemsRead ?? this.itemsRead,
      pagesFetched: pagesFetched ?? this.pagesFetched,
      limitHit: limitHit ?? this.limitHit,
      stopReason: stopReason ?? this.stopReason,
      outcome: outcome ?? this.outcome,
    );
  }
}

/// 一条失败明细（P-07/P-06 复用）。
class OnboardFailureRow {
  /// 创建失败行。
  const OnboardFailureRow({
    required this.platform,
    required this.code,
    required this.category,
    required this.message,
    required this.page,
    required this.retryable,
  });

  /// 平台。
  final Platform platform;

  /// 平台错误码或 HTTP 状态。
  final String code;

  /// 失败分类。
  final SyncErrorCategory category;

  /// 引擎给出的可读说明（不含凭证）。
  final String message;

  /// 页序号（从 1 开始）。
  final int page;

  /// 是否可重试（只有 network 类可重试，arch 5.6）。
  final bool retryable;

  /// 单条重试用的标识。
  String get id => '${platform.wire}:$page';
}

/// 单个来源跑完的结果（平台 + 引擎结果），用于多来源汇总。
class OnboardJobResult {
  /// 创建单来源结果。
  const OnboardJobResult({required this.platform, required this.result});

  /// 平台。
  final Platform platform;

  /// 引擎批次结果。
  final SyncRunResult result;
}

/// 同步结果摘要（P-07 四数字与失败明细）。
class OnboardSyncOutcome {
  /// 创建结果摘要。
  const OnboardSyncOutcome({
    required this.added,
    required this.updated,
    required this.skipped,
    required this.failed,
    required this.truncated,
    required this.expectedTotal,
    required this.failures,
    required this.status,
    required this.stopReason,
  });

  /// 由多次引擎结果汇总（多收藏夹/多范围时逐项累加）。
  ///
  /// [expectedTotal] 为勾选范围在平台侧报告的条数合计（P-05 的收藏夹条数，
  /// 点赞条数未知时按已知项计），只用于「只同步了 N 条中的 M 条」提示；
  /// 所有计数都来自引擎 [SyncRunResult]，不编数字。
  factory OnboardSyncOutcome.fromResults(
    List<OnboardJobResult> results, {
    int expectedTotal = 0,
  }) {
    int added = 0;
    int updated = 0;
    const int skipped = 0;
    int failed = 0;
    bool truncated = false;
    final List<OnboardFailureRow> failures = <OnboardFailureRow>[];
    String? stopReason;
    for (final OnboardJobResult job in results) {
      final SyncRunResult r = job.result;
      added += r.itemsInserted;
      updated += r.itemsUpdated;
      // 引擎的 SyncRunResult v0.1 没有单独的「跳过重复」计数：同内容按键更新
      // 计入 updated（见 README 已知边界）。这里如实记 0，不编数字。
      truncated = truncated || r.truncated;
      stopReason ??= r.stopReason;
      for (final SyncPageFailure f in r.failures) {
        if (f.recovered) {
          continue;
        }
        failed += 1;
        failures.add(
          OnboardFailureRow(
            platform: job.platform,
            code: f.code,
            category: f.category,
            message: f.message,
            page: f.page,
            retryable: isRetryableCategory(f.category),
          ),
        );
      }
    }
    final SyncJobStatus status;
    if (results.isEmpty) {
      status = SyncJobStatus.failed;
    } else if (results.any(
      (OnboardJobResult job) => job.result.status == SyncJobStatus.cancelled,
    )) {
      status = SyncJobStatus.cancelled;
    } else if (failed == 0 &&
        results.every(
          (OnboardJobResult job) =>
              job.result.status == SyncJobStatus.succeeded,
        )) {
      status = SyncJobStatus.succeeded;
    } else if (added == 0 && updated == 0) {
      status = SyncJobStatus.failed;
    } else {
      status = SyncJobStatus.partial;
    }
    return OnboardSyncOutcome(
      added: added,
      updated: updated,
      skipped: skipped,
      failed: failed,
      truncated: truncated,
      expectedTotal: expectedTotal,
      failures: List<OnboardFailureRow>.unmodifiable(failures),
      status: status,
      stopReason: stopReason,
    );
  }

  /// 新增条数（引擎 itemsInserted）。
  final int added;

  /// 更新条数（引擎 itemsUpdated）。
  final int updated;

  /// 跳过重复条数（引擎无此计数，见 README 已知边界）。
  final int skipped;

  /// 失败条数（非 recovered 的失败页数）。
  final int failed;

  /// 是否触发截断。
  final bool truncated;

  /// 勾选范围在平台侧报告的条数合计（截断提示的「共」口径；未知为 0）。
  final int expectedTotal;

  /// 失败明细。
  final List<OnboardFailureRow> failures;

  /// 汇总终态。
  final SyncJobStatus status;

  /// 引擎提前停止原因。
  final String? stopReason;

  /// 是否有登录态失效类失败（失败按钮要换成「重新登录」）。
  bool get anyAuthExpired => failures.any(
    (OnboardFailureRow f) => f.category == SyncErrorCategory.authExpired,
  );

  /// 部分成功（有失败但也有产出）。
  bool get partial => failed > 0 && (added + updated) > 0;

  /// 有无可重试项。
  bool get hasRetryable => failures.any((OnboardFailureRow f) => f.retryable);
}
