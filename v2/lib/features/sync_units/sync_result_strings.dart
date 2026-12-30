import 'package:bookmarkhub_android/domain/sync/sync_result_models.dart';

// ── 文案（逐字照 #154《通知设置与同步结果业务口径及文案》）────────

const String resultSyncTitle = '同步完成';
const String resultSyncEmpty = '本次没有新增';
const String resultEmptyHint = '平台侧收藏夹为空，或已有条目都是最新。';
const String btnGoInbox = '去收藏箱';
const String btnClose = '关闭';
const String btnRetryFailed = '重试失败项';
const String btnCopyFailures = '复制失败明细';
const String btnRelogin = '重新登录';
const String btnContinueSync = '继续同步';

// ── 本文件界面用到的通用文案键（#241 收口：界面中文一律按名引用）──────────

/// `sync.result_title`：同步结果页标题。
const String syncResultTitle = '同步结果';

/// `btn.retry`：单条失败项的重试。
const String btnRetry = '重试';

// ── #252：带占位符的文案常量（值逐字等于 copy/ui-strings.json 的登记文案）──

/// `fail.partial_sync_count`：部分成功。
const String failPartialSyncCount = '部分成功：有 {count} 条没同步上';

String failPartial(int count) =>
    failPartialSyncCount.replaceAll('{count}', '$count');

/// `fail.sync_done_with_failures`：完成但有失败。
const String failSyncDoneWithFailures = '同步完成，但有 {count} 条失败';

String failPartialResult(int count) =>
    failSyncDoneWithFailures.replaceAll('{count}', '$count');

/// `sync.expand_failures`：展开失败明细。
const String syncExpandFailures = '展开失败明细（{count} 条）';

String resultDetailsSummary(int count) =>
    syncExpandFailures.replaceAll('{count}', '$count');

String resultFailureRow(String platform, String itemId, String reason) =>
    '$platform · $itemId · $reason';

/// `sync.more_rows`：还有更多行。
const String syncMoreRows = '还有 {count} 条，可复制明细查看';

String resultFailureMore(int count) =>
    syncMoreRows.replaceAll('{count}', '$count');

/// `sync.partial_count`：本次只同步了一部分。
const String syncPartialCount = '本次只同步了 {total} 条中的 {synced} 条';

String failTruncated(int total, int synced) => syncPartialCount
    .replaceAll('{total}', '$total')
    .replaceAll('{synced}', '$synced');

/// `unit.folders_not_synced`：未同步的收藏夹清单。
const String unitFoldersNotSynced = '还没同步的收藏夹：{folders}';

String resultTruncatedFolders(List<String> folders) =>
    unitFoldersNotSynced.replaceAll('{folders}', folders.join('、'));

/// `sync.copied_failures`：已复制失败明细。
const String syncCopiedFailures = '已复制 {count} 条失败明细';

String toastFailuresCopied(int count) =>
    syncCopiedFailures.replaceAll('{count}', '$count');

/// `fail.auth_expired_short`：登录已过期（短）。
const String failAuthExpiredShort = '{platform} 登录已过期，需要重新登录';

String failReasonLogin(String platform) =>
    failAuthExpiredShort.replaceAll('{platform}', platform);

/// `fail.unreachable_check_network`：连不上平台。
const String failUnreachableCheckNetwork = '连不上{platform}，检查网络后再试';

String failReasonNetwork(String platform) =>
    failUnreachableCheckNetwork.replaceAll('{platform}', platform);

/// `fail.rate_limited_30min`：平台限流。
const String failRateLimited30min = '{platform} 暂时限制了访问，过 30 分钟再试';

String failReasonLimit(String platform) =>
    failRateLimited30min.replaceAll('{platform}', platform);

/// `fail.sync_retry_later`：这次没成功。
const String failSyncRetryLater = '{platform} 这次没成功，稍后再试';

String failReasonRetryLater(String platform) =>
    failSyncRetryLater.replaceAll('{platform}', platform);


extension SyncFailureKindMessage on SyncFailureKind {
  String message(String platform) {
    switch (this) {
      case SyncFailureKind.login:
        return failReasonLogin(platform);
      case SyncFailureKind.network:
        return failReasonNetwork(platform);
      case SyncFailureKind.rateLimit:
        return failReasonLimit(platform);
      case SyncFailureKind.retryLater:
        return failReasonRetryLater(platform);
    }
  }
}
