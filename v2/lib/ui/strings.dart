import 'package:bookmarkhub_android/domain/entries/entry.dart';

// ── V2 20 屏骨架（占位版）──────────────────────────────────────────

/// `search.placeholder`：收藏箱搜索框占位提示（#243 登记）。
///
/// 七类搜索范围，按 #181 §2.1 的「用户看到的叫法」逐字写。**按名引用 #243
/// 登记的键，不自己拼字符串**——#221 留下后由本卡一并收口。
const String searchPlaceholder = '搜索标题、正文、作者、备注、标签、来源收藏夹或平台';

// 每屏保留：标题、主列表/空态、入口按钮。第二轮起逐屏填真实组件。

// ── 本文件用到的文案键（#241 收口：界面上的中文一律按名引用，不写内联字面量）──
//
// 只放「本文件自己声明、别处没有」的那些。凡 `link_add.dart` / `tag_management.dart`
// / `trash.dart` / `sync_units.dart` / `data_privacy.dart` / `notifications.dart`
// 已经声明过同 key 同文案的常量，直接引用那一份，不在这里再抄一遍
// ——同一个键只留一条声明路径。

/// `nav.inbox`：应用标题、收藏箱页标题、启动页字样。
const String navInbox = '收藏箱';

/// 应用英文名（侧栏主标、关于页使用）。
const String appName = '藏页';
const String appNameEn = 'PAGEKEEP';

/// 侧栏品牌副标。
const String brandTagline = '收藏聚合工具';

/// 收藏箱宽屏右栏未选中时的空态。
const String inboxSelectTitle = '条目详情';

const String inboxSelectDesc = '从左侧选择一条收藏查看详情';

/// 收藏箱平台筛选的「全部」项。
///
/// `nav.chip.all`：沿用文案库既有键，避免再登记一条同义文案。
const String platformFilterAll = '全部';

/// 平台筛选 key：优先用内部标识，旧数据没有标识时退回展示名。
String platformFilterKey(FavEntry entry) =>
    entry.platformKey.isNotEmpty ? entry.platformKey : entry.platform;

/// `nav.settings`：设置页标题与侧栏入口。
const String navSettings = '设置';

/// `nav.more`：侧栏与「更多」页入口。
const String navMore = '更多';

/// `btn.clear_input`：搜索框清除按钮的提示。
const String btnClearInput = '清除';

/// `btn.dismiss_hint`：检索提示条的关闭按钮。
const String btnDismissHint = '关闭提示';

/// `btn.view_card`：卡片视图分段。
const String btnViewCard = '卡片';

/// `btn.view_table`：表格视图分段。
const String btnViewTable = '表格';

/// `empty.inbox_v2.title`：收藏箱空态标题。
const String emptyInboxV2Title = '还没有收藏';

/// `empty.folders.desc`：收藏箱空态说明。
const String emptyFoldersDesc = '登录平台并同步后，各平台的收藏会自动汇总到这里。';

/// `btn.sync_now`：收藏箱空态的主按钮。
const String btnSyncNow = '立即同步';

/// `empty.search.title`：筛选后无结果。
const String emptySearchTitle = '没有找到匹配的条目';

/// `guide.column_title`：表格视图表头「标题」。
const String guideColumnTitle = '标题';

/// `guide.field_platform`：表格视图表头「平台」。
const String guideFieldPlatform = '平台';

/// `detail.field_folder`：表格视图表头「来源夹」。
const String detailFieldFolder = '来源夹';

/// `guide.field_time`：表格视图表头「收藏时间」。
const String guideFieldTime = '收藏时间';

/// `fail.load_pull_retry`：收藏夹页加载失败。
const String failLoadPullRetry = '加载失败，下拉重试';

/// `empty.folders.title`：收藏夹页空态。
const String emptyFoldersTitle = '还没有收藏夹';

/// `fail.load`：播放页加载失败。
const String failLoad = '加载失败';

/// `detail.video_placeholder`：视频详情占位。
const String detailVideoPlaceholder = '视频详情（播放直链，占位）';

/// `platform.bilibili`：登录平台显示名。
const String platformBilibiliLabel = 'B站';

/// `platform.zhihu`：登录平台显示名。
const String platformZhihuLabel = '知乎';

/// `platform.xiaoheihe`：登录平台显示名。
const String platformXiaoheiheLabel = '小黑盒';

/// `platform.xiaohongshu`：登录平台显示名。
const String platformXiaohongshuLabel = '小红书';

/// `btn.paste_cookie_first`：未输入时的提示。
const String btnPasteCookieFirst = '先粘贴 Cookie';

/// `status.validating`：登录态校验中。
const String statusValidating = '正在校验…';

/// `btn.login`：登录主按钮。
const String btnLogin = '登录';

/// `set.theme`：设置页入口。
const String setTheme = '主题';

/// `nav.sync_units_manage`：设置页入口。
const String navSyncUnitsManage = '同步单元管理';

/// `settings.add_platform_login`：设置页登录其他平台入口。
const String settingsAddPlatformLogin = '登录其他平台';

/// `nav.network_diag`：设置页入口与诊断页标题。
const String navNetworkDiag = '网络与诊断';

/// `btn.logout`：设置页入口。
const String btnLogout = '退出登录';

/// `nav.about`：设置页入口与关于页标题。
const String navAbout = '关于';

/// `diag.panel_placeholder`：诊断面板占位。
const String diagPanelPlaceholder = '诊断面板（占位：连接测试/域名/延迟）';

/// `nav.inbox_pending`：待整理页标题。
const String navInboxPending = '待整理';

/// `status.placeholder`：占位页正文。
const String statusPlaceholder = '占位';

/// `nav.history`：历史页标题。
const String navHistory = '历史';

/// `nav.guide`：更多页入口。
const String navGuide = '使用指南';

/// `nav.faq`：更多页入口。
const String navFaq = '常见问题';

/// `btn.check_update`：更多页入口。
const String btnCheckUpdate = '检查更新';

// ── #252：带占位符的文案常量（值逐字等于 copy/ui-strings.json 的登记文案）──

/// `empty.sync_last`：上次同步时间。
const String emptySyncLast = '上次同步：{lastSyncAt}';

/// `item.row_folder`：列表行副标题里的来源夹段。
const String itemRowFolder = '{sourceFolderName} · ';

/// `fail.not_logged_in_sync`：还没登录就同步。
const String failNotLoggedInSync = '还没登录{platform}，先完成登录再来同步吧。';

/// `fail.auth_expired_pc_android`：登录过期（PC 与安卓两端）。
const String failAuthExpiredPcAndroid = '{platform}的登录状态已过期，请重新登录一次。';

/// `fail.rate_limited_30min_long`：平台限流（长版）。
const String failRateLimited30minLong = '{platform}暂时限制了访问，请过 30 分钟再试，别连着重试。';

/// `login.login_platform`：登录页标题。
const String loginLoginPlatform = '登录 {label}';

/// `unit.folder_fallback`：视频详情页标题（收藏夹 ID）。
const String unitFolderFallback = '收藏夹 {folderId}';

// ── 登录 ──────────────────────────────────────────────────────────

/// 业务口径 #138 §6 的四档失败文案（平台固定为 B 站）。
const String loginMessageNotLoggedIn = '还没登录B站，先完成登录再来同步吧。';

const String loginMessageExpired = 'B站的登录状态已过期，请重新登录一次。';

const String loginMessageRiskControl = 'B站暂时限制了访问，请过 30 分钟再试，别连着重试。';

const String loginMessageNetwork = '网络连接失败，请检查网络后再试。';

const String loginMessageFormat =
    'Cookie 格式不对：请粘贴完整的一行 Cookie（key=value; key=value）。';

const String loginMessageMissingSessdata =
    'Cookie 格式不对：缺少必需的 SESSDATA，请重新复制完整 Cookie。';

/// #138 §6 的四档文案（按平台取值；B 站的取值与上面的常量逐字相同）。
String loginMessageNotLoggedInFor(String platform) =>
    failNotLoggedInSync.replaceAll('{platform}', platform);

String loginMessageExpiredFor(String platform) =>
    failAuthExpiredPcAndroid.replaceAll('{platform}', platform);

String loginMessageRiskControlFor(String platform) =>
    failRateLimited30minLong.replaceAll('{platform}', platform);

String loginMessageNetworkFor(String platform) => '网络连接失败，请检查网络后再试。';

/// 缺少必需 Cookie 字段时的提示（字段名按平台取）。
String loginMessageMissingKeyFor(String key) =>
    'Cookie 格式不对：缺少必需的 $key，请重新复制完整 Cookie。';

/// 登录页主按钮：打开应用内登录页。
const String loginOpenWebView = '打开登录页面';

/// 打开登录页期间的提示。
const String loginWebOpeningText = '正在打开登录页面…';

/// 登录页底部说明（凭证只留在本机）。
const String loginPrivacyNote = '登录在应用内页面完成，凭证只保存在本机。';

// ── 设置组 ────────────────────────────────────────────────────────
const String settingsGroupGeneral = '通用';

const String settingsGroupContent = '内容与同步';

const String settingsGroupData = '数据与存储';

const String settingsGroupOther = '其他';

const String themeModeSystemLabel = '跟随系统';

const String themeModeLightLabel = '浅色';

const String themeModeDarkLabel = '深色';

/// 设置项：主题色。
const String setAccentColor = '主题色';

const String accentCrimsonLabel = '朱砂红';

const String accentIndigoLabel = '靛蓝';

const String accentTealLabel = '松石绿';

const String accentVioletLabel = '紫藤';

const String accentAmberLabel = '琥珀';

const String aboutVersionLine = '版本 2.0.10（工程批）';

const String guideBody =
    '1. 点右上角账号入口，选择平台完成登录。\n'
    '2. 打开「收藏箱」会自动同步，各平台收藏夹会出现在「同步单元」。\n'
    '3. 点击任意条目查看正文与详情，可在详情页打开原平台。\n'
    '4. 其他内容可用「添加链接」手动收进收藏箱。';

const String faqBody =
    '问：为什么有些平台不能自动同步？\n'
    '答：目前已接入 B 站、知乎、小黑盒和小红书；其他平台可用「添加链接」手动收藏。\n\n'
    '问：删除的收藏还能找回吗？\n'
    '答：会先进入回收站，保留 30 天，可在「设置 → 回收站」恢复。\n\n'
    '问：退出登录会删掉本地收藏吗？\n'
    '答：不会，只清除本机登录凭证。';

const String updateLatestToast = '当前已是最新版本（V2.0.10）';
