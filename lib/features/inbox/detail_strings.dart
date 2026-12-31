// ── 文案（逐字照 #155《条目详情三tab与内容浏览业务口径》）────────

const String btnOpenPlatform = '打开原平台';

const String btnCopyLink = '复制链接';

/// `btn.open_in_browser`：无原平台链接时的打开方式标签。
const String btnOpenInBrowser = '在浏览器打开';

/// 名字带 Chip 后缀是因为 `ui.dart` 同时导入本文件与 `sync_units.dart`，
/// 后者已有 `unitStatusFailed`；同名会让导入方出现歧义引用。
///
/// `unit.status_failed`
const String unitStatusFailedChip = '同步失败';

/// `status.normal`：同步单元状态「正常」。
const String statusNormal = '正常';

/// 名字带 Comments 后缀是因为 `ui.dart` 同时导入本文件与 `tag_management.dart`，
/// 两处若都叫 `btnRetry` 会在导入方出现歧义引用。
///
/// `btn.retry`
const String btnRetryComments = '重试';

// ── #252：带占位符的文案常量（值逐字等于 ui-copy/ui-strings.json 的登记文案）──

/// `detail.author_value`：详情页作者行。
const String detailAuthorValue = '作者：{author}';

/// `detail.folder_value`：详情页来源夹行。
const String detailFolderValue = '来源夹：{sourceFolder}';

/// `detail.platform_value`：详情页平台行。
const String detailPlatformValue = '平台：{platform}';

/// `detail.collected_at_value`：详情页收藏时间行。
const String detailCollectedAtValue = '收藏时间：{collectedAt}';

/// `detail.note_value`：详情页备注行。
const String detailNoteValue = '备注：{note}';

/// `detail.will_open`：打开前的确认提示。
const String detailWillOpen = '将打开：{platform} · {linkForm}';

const String detailBrowserNote = '将在系统默认浏览器中打开';

const String detailNoLink = '这条没有原链接，无法跳转';

const String detailOpenSearch = '打开平台搜索页';

const String detailOpenSearchNote = '原内容可能已删除，可在平台里搜标题';

const String failOpenPlatform = '打不开浏览器，可以复制链接手动打开';

const String failOpenPlatformUnsupported = '这台手机上没有可用的打开方式，可以复制链接';

const String offlineOpenPlatform = '联网后可打开原平台';

const String tabContent = '内容';

const String tabComments = '评论';

const String tabOriginal = '原平台';

const String emptySyncUnitsTitle = '这条还没有同步单元';

const String emptySyncUnitsDesc = '同步完成后会在这里列出。';

const String emptyCommentsTitle = '还没有评论';

const String failCommentsPrefix = '评论加载失败：';

String failComments(String reason) => '$failCommentsPrefix$reason';

const String statusGone = '已失效';

const String timeUnknown = '平台未提供';

String toastLinkCopied(String title) => '链接已复制：$title';
