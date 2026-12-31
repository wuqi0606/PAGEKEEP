// ── #252：带占位符的文案常量（值逐字等于 ui-copy/ui-strings.json 的登记文案）──

/// `notif.sync_done_platform`：单平台同步完成通知。
const String notifSyncDonePlatform = '同步完成 · {platform} 新增 {count} 条';

String notifDone(String platform, int count) => notifSyncDonePlatform
    .replaceAll('{platform}', platform)
    .replaceAll('{count}', '$count');

/// `notif.sync_done_units`：多单元同步完成通知。
const String notifSyncDoneUnits = '同步完成 · {units} 个单元 · 共 {count} 条';

String notifDoneMerged(int units, int count) => notifSyncDoneUnits
    .replaceAll('{units}', '$units')
    .replaceAll('{count}', '$count');

/// `notif.sync_fail_platform`：单平台同步失败通知。
const String notifSyncFailPlatform = '同步失败 · {platform}，点开查看原因';

String notifFail(String platform) =>
    notifSyncFailPlatform.replaceAll('{platform}', platform);

/// `notif.sync_fail_units`：多单元同步失败通知。
const String notifSyncFailUnits = '同步失败 · {units} 个单元，点开查看原因';

String notifFailMerged(int units) =>
    notifSyncFailUnits.replaceAll('{units}', '$units');
