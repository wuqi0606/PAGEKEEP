export 'package:bookmarkhub_android/domain/notifications/notification_copy.dart'
    show
        notifDone,
        notifDoneMerged,
        notifFail,
        notifFailMerged,
        notifSyncDonePlatform,
        notifSyncDoneUnits,
        notifSyncFailPlatform,
        notifSyncFailUnits;

// ── 文案（逐字照 #154）────────────────────────────────────────────

const String notifSection = '通知';
const String notifToggle = '同步完成时提醒';
const String notifDesc = '同步完成或失败时在系统里提醒，点开可看结果。';
const String notifPermissionOff = '通知权限已关闭';
const String btnOpenSystemSettings = '去系统设置开启';
const String notifFreqNote = '同一轮同步只提醒一次；两次提醒至少隔 5 分钟。';
const String toastNotifOn = '通知已开启';
const String toastNotifOff = '已关闭通知';
const String notifResultGone = '这次同步的结果已过期，已回到收藏箱';

/// `nav.notifications`：通知设置页标题。
const String navNotifications = '通知设置';
