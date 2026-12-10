/// 限流与退避参数（arch 5.3 / 5.4），纯值对象与纯函数，可独立单测。
///
/// 页间隔：每页之间等待 [intervalMs]（来自契约，D4 建议值 verified=false）。
/// 退避序列：失败后 30s → 2min → 10min，最多 [maxBackoffRetries] 次自动重试；
/// 只有 network 分类可重试；限流/验证码不自动重试。
library;

/// 退避固定序列（arch 5.4）。
const List<Duration> kSyncBackoffSequence = <Duration>[
  Duration(seconds: 30),
  Duration(minutes: 2),
  Duration(minutes: 10),
];

/// 自动重试上限（arch 5.4：最多 2 次）。
const int kSyncMaxBackoffRetries = 2;

/// 截断阈值：单次同步超过 1000 条停止（D4 假设值，未实测）。
const int kSyncMaxItemsPerRun = 1000;

/// 截断阈值：页数超过 50 页停止（D4 假设值，未实测）。
const int kSyncMaxPagesPerRun = 50;

/// 第 [attempt] 次失败（0 起）应等待的时长；超出序列时返回最后一档。
Duration backoffDelayFor(int attempt) {
  if (attempt < 0) {
    return kSyncBackoffSequence.first;
  }
  if (attempt >= kSyncBackoffSequence.length) {
    return kSyncBackoffSequence.last;
  }
  return kSyncBackoffSequence[attempt];
}

/// 是否还应为第 [attempt] 次失败自动重试（0 起）。
///
/// 规则：分类必须可重试（network），且次数未超上限。
bool shouldRetry(int attempt, bool retryableCategory) =>
    retryableCategory && attempt < kSyncMaxBackoffRetries;

/// 页间隔时长。
Duration pageIntervalFor(int intervalMs) =>
    Duration(milliseconds: intervalMs < 0 ? 0 : intervalMs);
