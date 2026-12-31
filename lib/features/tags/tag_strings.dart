// ── 文案（逐字照 #156《V2.0.10 标签管理页规格》）────────────────

const String tagListHeader = '标签 · 共 {n} 个';

const String btnNewTag = '新建标签';

const String tagMenuHint = '重命名、合并、删除都在菜单里；删除只解除关联，不删条目';

const String tagColorRule = '颜色只用 8 个预设色，同色不重复计数；新建时按标签名取默认色';

const String tagNamingRule = '标签名 1–24 个字符，不能只用空格；同名标签不能并存';

const String emptyTagsTitle = '还没有标签';

const String emptyTagsDesc = '给条目打标签后，可以在这里统一管理、合并与重命名。';

const String btnGoTagInbox = '去收藏箱打标签';

const String dialogTagRenameTitle = '重命名标签';

const String dialogTagRenameBody = '改名后所有关联条目同步显示新名字';

const String dialogTagMergeTitle = '合并标签';

const String dialogTagDeleteTitle = '删除标签';

const String toastTagRenamed = '标签已改名';

const String offlineTags = '离线：标签管理可用，变更只存本机';

/// `fail.load_retry`：加载失败横幅的提示。
const String failLoadRetry = '加载失败，请重试';

const String btnRetry = '重试';

const String btnCancel = '取消';

const String tagSearchPlaceholder = '搜索标签';

const String emptyTagSearchDesc = '换个关键词，或新建一个同名标签后合并。';

const String btnClearSearch = '清除搜索';

const String tagIrreversible = '此操作不可撤销';

const String listNoMore = '没有更多了';

const String btnCreate = '创建';

/// `btn.merge`：标签行菜单里的合并。
const String btnMergeConfirm = '合并';

/// `btn.delete`：标签行菜单里的删除。
const String btnDeleteConfirm = '删除';

// ── 本文件界面用到的通用文案键（#241 收口：界面中文一律按名引用）──────────

/// `nav.tags_manage`：标签管理页标题。
const String navTagsManage = '标签管理';

/// `btn.rename`：标签行菜单里的重命名。
const String btnRename = '重命名';

/// `unit.rename_save`：改名对话框的保存。
const String btnSaveTagRename = '保存';

// ── #252：带占位符的文案常量（值逐字等于 ui-copy/ui-strings.json 的登记文案）──

/// `tag.list_header_count`：标签列表表头计数。
const String tagListHeaderCount = '标签 · 共 {count} 个';

String tagHeader(int count) =>
    tagListHeaderCount.replaceAll('{count}', '$count');

String failTagDup(String name) => '标签重名：已有同名标签「$name」，可以合并';

/// `tag.search_no_match`：搜索无结果。
const String tagSearchNoMatch = '没有找到「{query}」';

String emptySearchQuery(String query) =>
    tagSearchNoMatch.replaceAll('{query}', query);

String dialogTagMergeBody(String from, String to) =>
    '合并后「$from」的条目并入「$to」，条目本身不删除';

/// `tag.delete_rel_note`：删除标签只解除关联。
const String tagDeleteRelNote = '删除只解除「{name}」与 {count} 条条目的关联，条目本身不删除';

String dialogTagDeleteBody(String name, int count) =>
    tagDeleteRelNote.replaceAll('{name}', name).replaceAll('{count}', '$count');

/// `tag.created`：新建标签成功。
const String tagCreated = '已新建标签「{name}」';

String toastTagCreated(String name) => tagCreated.replaceAll('{name}', name);

/// `tag.merged`：合并标签成功。
const String tagMerged = '已合并：{from} 并入 {to}，共 {count} 条';

String toastTagMerged(String from, String to, int count) => tagMerged
    .replaceAll('{from}', from)
    .replaceAll('{to}', to)
    .replaceAll('{count}', '$count');

/// `tag.row_with_count`：标签行「名称（N 条）」。
const String tagRowWithCount = '{name}（{itemCount} 条）';

/// `tag.item_count`：标签行右侧条数。
const String tagItemCount = '{itemCount} 条';

String toastTagDeleted(String name) => '已删除标签「$name」，条目保留';
