/// 知乎阅读页文案（与 `ui-copy/ui-strings.json` 逐字对齐）。
library;

/// `zhihu.reader_answer_label`：知乎回答类型徽标。
const String zhihuReaderAnswerLabel = '知乎回答';

/// `zhihu.reader_article_label`：知乎文章类型徽标。
const String zhihuReaderArticleLabel = '知乎文章';

/// `zhihu.reader_pin_label`：知乎想法类型徽标。
const String zhihuReaderPinLabel = '知乎想法';

/// `zhihu.reader_loading`：正文首次加载中。
const String zhihuReaderLoading = '正在获取知乎正文…';

/// `zhihu.reader_refreshing`：已有缓存时后台刷新。
const String zhihuReaderRefreshing = '正在刷新正文…';

/// `zhihu.reader_refresh_tooltip`：刷新按钮提示。
const String zhihuReaderRefreshTooltip = '刷新正文';

/// `zhihu.reader_retry`：正文加载失败重试。
const String zhihuReaderRetry = '重试';

/// `zhihu.reader_load_full`：只有摘要时加载全文。
const String zhihuReaderLoadFull = '加载全文';

/// `zhihu.reader_failed_title`：正文加载失败标题。
const String zhihuReaderFailedTitle = '正文加载失败';

/// `zhihu.reader_failed_desc`：正文加载失败说明。
const String zhihuReaderFailedDesc = '先展示摘要；联网后可重试获取全文。';

/// `zhihu.reader_cache_failed`：缓存存在但刷新失败提示。
const String zhihuReaderCacheFailed = '刷新失败，当前显示已缓存的正文';

/// `zhihu.reader_summary_only`：没有正文时摘要兜底说明。
const String zhihuReaderSummaryOnly = '当前只有摘要，正文尚未加载';

/// `zhihu.reader_login_required`：登录态失效提示。
const String zhihuReaderLoginRequired = '知乎登录状态已失效，重新登录后可刷新正文';

/// `zhihu.reader_risk_control`：被风控提示。
const String zhihuReaderRiskControl = '知乎暂时限制了访问，稍后再试';

/// `zhihu.reader_network_error`：网络失败提示。
const String zhihuReaderNetworkError = '网络不可用，正文暂时无法加载';

/// `zhihu.reader_empty`：条目不包含可读内容。
const String zhihuReaderEmpty = '这条收藏没有可显示的正文';

/// `zhihu.reader_votes`：赞同数。
const String zhihuReaderVotes = '赞同 {voteCount}';

/// `zhihu.reader_comments`：评论数。
const String zhihuReaderComments = '评论 {commentCount}';

/// `zhihu.reader_read_minutes`：预计阅读时间。
const String zhihuReaderReadMinutes = '约 {minutes} 分钟读完';

/// 收藏信息区标题。
const String zhihuReaderLocalTitle = '收藏信息';

/// 复制正文按钮提示。
const String zhihuReaderCopyTextTooltip = '复制正文';

/// 选区菜单：复制选中文字。
const String zhihuReaderCopySelected = '复制';

/// 选区菜单：全选。
const String zhihuReaderSelectAll = '全选';

/// 图片菜单：复制图片。
const String zhihuReaderCopyImage = '复制图片';

/// 图片菜单：复制图片地址。
const String zhihuReaderCopyImageLink = '复制图片地址';

/// 复制正文成功提示。
const String toastTextCopied = '正文已复制';

/// 复制图片成功提示。
const String toastImageCopied = '图片已复制';

/// 复制图片失败提示。
const String toastImageCopyFailed = '图片复制失败';

/// 复制图片地址成功提示。
const String toastImageLinkCopied = '图片地址已复制';

/// 收藏信息区：收藏夹标签。
const String zhihuReaderInfoFolder = '收藏夹';

/// 收藏信息区：作者标签。
const String zhihuReaderInfoAuthor = '作者';

/// 收藏信息区：收藏日期标签。
const String zhihuReaderInfoSavedAt = '收藏于';

/// 收藏信息区：同步单元分组标题。
const String zhihuReaderInfoSyncUnits = '同步单元';

/// 收藏信息区：同步单元失败状态。
const String zhihuReaderInfoSyncFailed = '同步失败';

/// 收藏信息区：同步单元条目数。
String zhihuReaderInfoUnitCount(int count) => '$count 条';

/// `zhihu.reader_tags_title`：标签区标题。
const String zhihuReaderTagsTitle = '标签';

/// 收藏信息区：本机备注标题。
const String zhihuReaderInfoNote = '备注';

/// `zhihu.reader_published`：发布时间。
const String zhihuReaderPublished = '发布于 {date}';

/// `zhihu.reader_updated`：更新时间。
const String zhihuReaderUpdated = '更新于 {date}';

/// `zhihu.reader_image_failed`：正文图片加载失败占位。
const String zhihuReaderImageFailed = '图片加载失败';

/// `zhihu.reader_excerpt_title`：摘要区标题。
const String zhihuReaderExcerptTitle = '摘要';

/// `zhihu.reader_no_summary`：摘要为空时的占位。
const String zhihuReaderNoSummary = '暂无可显示的摘要';

/// `zhihu.reader_author_unknown`：作者名缺失时的显示名。
const String zhihuReaderAuthorUnknown = '知乎用户';

/// `zhihu.reader_cached_badge`：显示缓存内容时的小标签。
const String zhihuReaderCachedBadge = '离线缓存';

/// `zhihu.reader_refreshing_done`：后台刷新成功提示。
const String zhihuReaderRefreshingDone = '正文已更新';

/// `zhihu.reader_close`：关闭阅读按钮提示。
const String zhihuReaderCloseTooltip = '关闭阅读';

String zhihuReaderVotesText(int voteCount) =>
    zhihuReaderVotes.replaceAll('{voteCount}', '$voteCount');

String zhihuReaderCommentsText(int commentCount) =>
    zhihuReaderComments.replaceAll('{commentCount}', '$commentCount');

String zhihuReaderReadMinutesText(int minutes) =>
    zhihuReaderReadMinutes.replaceAll('{minutes}', '$minutes');

String zhihuReaderPublishedText(String date) =>
    zhihuReaderPublished.replaceAll('{date}', date);

String zhihuReaderUpdatedText(String date) =>
    zhihuReaderUpdated.replaceAll('{date}', date);
