// ── 文案（逐字照 #145《同步单元业务口径与失败文案》）────────────────

const String unitEmptyTitle = '还没有同步单元';

/// `unit.empty.cta`：空态与新建对话框的入口按钮。
const String unitEmptyCta = '新建同步单元';

/// 页头主按钮（与空态 CTA 区分，避免同文案出现两处）。
const String unitNewActionLabel = '新建单元';

const String unitPickOne = '先选一个收藏夹';

const String unitBatchConfirm = '确认创建';

const String unitBatchBack = '返回修改';

const String unitBindTaken = '该收藏夹已绑定';

const String unitBindKnow = '知道了';

const String unitBindGo = '去看看那个单元';

const String unitLockTitle = '同步单元刚被改过';

const String unitLockRetry = '刷新并重试';

const String unitLockCancel = '取消';

const String unitDelTitle = '删除同步单元？';

const String unitDelConfirm = '删除';

const String unitDelCancel = '取消';

const String unitTiebaBlocked = '贴吧暂不支持自动同步收藏。';

/// `unit.sync_action`：单元行上的同步按钮提示。
const String unitSyncAction = '同步';

/// `status.syncing_now`：单元同步中的状态文案。
const String statusSyncingNow = '正在同步…';

/// `unit.sync_progress`：批量同步时的进度文案。
const String unitSyncProgress = '正在同步 {done}/{total} 个单元…';

String unitSyncProgressText(int done, int total) => unitSyncProgress
    .replaceAll('{done}', '$done')
    .replaceAll('{total}', '$total');

// ── 本文件界面用到的通用文案键（#241 收口：界面中文一律按名引用）──────────

/// `nav.sync_units`：同步单元页标题与侧栏入口。
const String navSyncUnits = '同步单元';

/// `btn.edit`：单元行上的编辑按钮提示。
const String btnEdit = '编辑';

/// `btn.delete`：单元行上的删除按钮提示。
const String btnDelete = '删除';

/// `btn.cancel`：新建单元各步的取消。
const String btnCancel = '取消';

/// `btn.back`：新建单元各步的返回。
const String btnBack = '返回';

/// `btn.next`：新建单元的下一步。
const String btnNext = '下一步';

/// `btn.close`：档位拦截横幅的关闭提示。
const String btnClose = '关闭';

/// `btn.retry`：收藏夹加载失败后的重试。
///
/// 名字带 Folders 后缀是因为 `ui.dart` 同时导入本文件与 `tag_management.dart`，
/// 后者已有 `btnRetry`；同名会让导入方出现歧义引用。
const String btnRetryFolders = '重试';

/// `btn.relogin`：登录态过期后的重新登录。
const String btnRelogin = '重新登录';

/// `btn.select_all`：收藏夹列表全选。
const String btnSelectAll = '全选';

// ── 档位文案（按 #206 登记在 copy/ 里的 key 名引用，文本与 ui-strings.csv 一致）──

/// `tier.need_device.badge`：小红书档角标。
const String tierNeedDeviceBadge = '需应用内登录';

/// `tier.need_device.pc`：小红书需真机说明（PC 版）。
/// `tier.need_device.pc`：小红书需真机说明（PC 版）。
///
/// #220 定稿：带「电脑上暂时不行」这个原因——PC 用户要知道**为什么这台机器上不行**。
const String tierNeedDevicePc =
    '小红书要在手机应用内登录后才能同步；电脑上暂时不行，这条登录路径我们还没做，做好之后就能用。';

/// `tier.need_device.android`：小红书需真机说明（安卓版）。
///
/// 本轮 PC 与安卓**两端都灰显**（安卓的应用内登录路径本轮没实现），
/// 所以两端统一用这一句——它不承诺「换手机就能用」。
const String tierNeedDeviceAndroid = '小红书要在应用内登录后才能同步；应用内登录我们还没做，做好之后就能用。';

/// `tier.need_adapter`：小黑盒需适配说明。
const String tierNeedAdapter = '小黑盒的接口每次都要算一串校验码，我们还没做这块；做好之后这里就能用，现在先不占你时间。';

/// `tier.need_adapter.badge`：小黑盒档角标。
const String tierNeedAdapterBadge = '待适配';

/// `tier.unavailable.badge`：贴吧档角标。
const String tierUnavailableBadge = '暂不支持';

/// `tier.card.title`：不可用档说明卡标题（{platform}：{condition}）。
const String tierCardTitle = '{platform}：{condition}';

/// `tier.action.guide`：说明卡的下一步。
const String tierActionGuide = '看使用指南';

/// `tier.action.dismiss`：说明卡的关闭按钮。
const String tierActionDismiss = '知道了';

/// `tier.blocked.batch`：批量创建里含多个不可用平台时的拦截横幅。
const String tierBlockedBatch = '有 {n} 个平台现在还不能同步：{list}';

/// `unit.tier_changed`：平台档位后来变了时，单元上的角标。
const String unitTierChanged = '这个平台现在需要{条件}';

const String unitStatusOk = '正常';

const String unitStatusFailed = '同步失败';

const String unitEmptyFolder = '这个收藏夹里还没有内容';

const String unitAllFavoriteSuffix = '全部收藏';

const String unitRenameTitle = '重命名同步单元';

/// `unit.rename_save`：重命名对话框的保存。
const String unitRenameSave = '保存';

// ── #252：带占位符的文案常量（值逐字等于 copy/ui-strings.json 的登记文案）──

/// `unit.will_create`：批量创建标题。
const String unitWillCreate = '将创建 {count} 个同步单元';

String unitBatchTitle(int count) =>
    unitWillCreate.replaceAll('{count}', '$count');

/// `unit.will_create_detail`：批量创建正文。
const String unitWillCreateDetail =
    '这次会创建：{folderNames}。确认后开始创建，重复的收藏夹会提示「该收藏夹已绑定」并跳过。';

String unitBatchBody(List<String> folderNames) =>
    unitWillCreateDetail.replaceAll('{folderNames}', folderNames.join('、'));

/// `unit.folder_already_bound`：收藏夹已有同步单元。
const String unitFolderAlreadyBound =
    '「{folderName}」已经有一个同步单元了：{unitName}。换个收藏夹，或者直接去那个单元看。';

String unitBindBody(String folderName, String unitName) =>
    unitFolderAlreadyBound
        .replaceAll('{folderName}', folderName)
        .replaceAll('{unitName}', unitName);

/// `unit.lock_conflict`：同步单元在别处被改过。
const String unitLockConflict =
    '你打开这个窗口之后，同步单元在别处有变动（{change}）。这次保存没有生效，刷新后再试一次。';

String unitLockBody(String change) =>
    unitLockConflict.replaceAll('{change}', change);

/// `unit.delete_body`：删除同步单元确认框正文（前半）。
const String unitDeleteBody =
    '「{unitName}」会从同步单元列表移除，之后不再自动同步{platform}的「{folderName}」。';

/// `unit.deleted_keep_items`：删除同步单元确认框正文（后半）。
const String unitDeletedKeepItems = '已经导入收藏箱的 {count} 条内容仍留在收藏箱，不会跟着删除。';

String unitDelBody(
  String unitName,
  String platform,
  String folderName,
  int count,
) =>
    unitDeleteBody
        .replaceAll('{unitName}', unitName)
        .replaceAll('{platform}', platform)
        .replaceAll('{folderName}', folderName) +
    unitDeletedKeepItems.replaceAll('{count}', '$count');

/// `unit.deleted_note`：删除后的提示。
const String unitDeletedNote = '已删除同步单元；已导入的 {count} 条内容仍在收藏箱';

String unitDelDone(int count) =>
    unitDeletedNote.replaceAll('{count}', '$count');

/// `unit.bound_skipped`：已绑定的收藏夹被跳过。
const String unitBoundSkipped = '有 {count} 个收藏夹已绑定，已跳过';

String unitBoundSummary(int count) =>
    unitBoundSkipped.replaceAll('{count}', '$count');

/// `fail.slow_or_unreachable`：平台响应太慢或连不上。
const String failSlowOrUnreachable = '{platform}响应太慢或连不上，请检查网络后再试。';

String failNetwork(String platform) =>
    failSlowOrUnreachable.replaceAll('{platform}', platform);

/// `fail.auth_expired_read_folders_period`：登录过期读不到收藏夹（带句号）。
const String failAuthExpiredReadFoldersPeriod =
    '{platform}的登录已过期，需要重新登录才能读收藏夹。';

String failLoginExpired(String platform) =>
    failAuthExpiredReadFoldersPeriod.replaceAll('{platform}', platform);

/// `fail.rate_limited_30min_long`：平台限流（长版）。
const String failRateLimited30minLong = '{platform}暂时限制了访问，请过 30 分钟再试，别连着重试。';

String failRateLimited(String platform) =>
    failRateLimited30minLong.replaceAll('{platform}', platform);

/// `unit.no_folders_platform`：该平台还没有收藏夹。
const String unitNoFoldersPlatform = '这个账号在{platform}还没有收藏夹，先去平台上建一个吧。';

String failNoFolders(String platform) =>
    unitNoFoldersPlatform.replaceAll('{platform}', platform);

/// `unit.name_with_suffix`：同名单元加序号后缀。
const String unitNameWithSuffix = '{name}（{suffix}）';

/// `unit.row_platform_folder_count`：同步单元行副标题。
const String unitRowPlatformFolderCount =
    '{label} · {folderName} · {itemCount} 条';

/// `sync.count_items`：收藏夹条数。
const String syncCountItems = '{count} 条';
