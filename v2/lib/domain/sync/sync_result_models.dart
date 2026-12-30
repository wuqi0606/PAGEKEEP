/// `SyncFailureKind` 是同步结果模型的一部分，文案在界面层按平台拼接。
library;

// ── 结果模型 ───────────────────────────────────────────────────────

/// 失败原因四类（引 #138 判定信号）。
enum SyncFailureKind { login, network, rateLimit, retryLater }

extension SyncFailureKindInfo on SyncFailureKind {
  bool get retryable =>
      this == SyncFailureKind.login ||
      this == SyncFailureKind.network ||
      this == SyncFailureKind.retryLater;
}

class SyncFailure {
  const SyncFailure({
    required this.platform,
    required this.itemId,
    required this.kind,
  });

  final String platform;
  final String itemId;
  final SyncFailureKind kind;
}

/// 结果四档，判定有先后：失败 → 被截断 → 部分成功 → 成功。
enum SyncOutcomeTier { failed, truncated, partial, success }

class SyncBatchResult {
  const SyncBatchResult({
    required this.batchId,
    this.added = 0,
    this.updated = 0,
    this.skipped = 0,
    this.failed = 0,
    this.truncated = false,
    this.totalCount = 0,
    this.syncedCount = 0,
    this.failures = const <SyncFailure>[],
    this.missingFolders = const <String>[],
    this.wholeRunFailed = false,
    this.runFailure = SyncFailureKind.retryLater,
  });

  final String batchId;
  final int added;
  final int updated;
  final int skipped;
  final int failed;
  final bool truncated;
  final int totalCount;
  final int syncedCount;
  final List<SyncFailure> failures;
  final List<String> missingFolders;

  /// 整轮未能开始（登录失效 / 被限流 / 无网络）。
  final bool wholeRunFailed;
  final SyncFailureKind runFailure;

  int get changed => added + updated + skipped;

  SyncOutcomeTier get tier {
    if (wholeRunFailed || (changed == 0 && failed > 0)) {
      return SyncOutcomeTier.failed;
    }
    // 截断必须排在成功与部分成功前面：不齐的数据不能显示成绿色完成。
    if (truncated) return SyncOutcomeTier.truncated;
    if (failed > 0) return SyncOutcomeTier.partial;
    return SyncOutcomeTier.success;
  }

  bool get isEmpty => changed == 0 && failed == 0 && !truncated;
}
