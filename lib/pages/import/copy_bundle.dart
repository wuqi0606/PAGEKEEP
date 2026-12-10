/// 导入与同步域（P-16 选择来源 / P-17 预览与去重 / P-18 导入结果）的
/// 界面文案快照。
///
/// 值逐条抄自 `copy/ui-strings.json`（#38 已验收）；测试会比对源文件，
/// 快照与源文件不一致时测试变红。页面只通过 [ImportCopy] 取词，不写死中文。
library;

/// P-16/P-17/P-18 页面用到的文案快照。
const Map<String, String> importCopyBundle = <String, String>{
  // P-16 选择来源
  'guide.bookmark_export': '浏览器导出书签 HTML',
  'guide.bookmark_file_hint': '也可以手动选择导出的 bookmarks.html',
  'guide.bookmark_source_file': '选择 HTML 文件',
  'guide.bookmark_source_chrome': 'Chrome 书签',
  'guide.bookmark_source_edge': 'Edge 书签',
  'guide.bookmark_detected': '检测到 {n} 个书签文件（{count} 个文件夹）',
  'guide.bookmark_firefox': 'Firefox 书签：可在浏览器导出 HTML 后导入，格式与 Chrome、Edge 一致',
  'status.importable': '可导入',
  'empty.bookmarks.title': '没有检测到浏览器书签',
  'empty.bookmarks.desc': '先在浏览器里导出书签 HTML，再回来选择这个文件。',
  'fail.bookmark_format': '文件格式不符：请选择浏览器导出的 HTML 书签文件',
  'fail.details_summary': '展开失败明细（{n} 条）',
  'btn.parse_bookmarks': '开始解析',
  'btn.repick_file': '重新选择',
  // P-17 预览与去重
  'filter.stat_added': '新增',
  'filter.stat_dupes': '重复',
  'filter.stat_invalid': '无效',
  'filter.folder_row': '选择文件夹 {label}（{n} 条）',
  'guide.folder_deep': '层级超过 10 层折叠显示并提示',
  'guide.bookmark_folder': '文件夹可以转成标签或集合；重复条目再次导入不会重复',
  'fail.bookmark_invalid': '{n} 条 URL 无效，已跳过',
  'empty.dupes.title': '全部是重复条目',
  'empty.dupes.desc': '这些书签已经导入过，再次导入不会重复写入。',
  'btn.import_n': '导入 {n} 条',
  'btn.import_continue': '继续导入',
  'btn.cancel': '取消',
  'btn.back': '返回',
  // P-18 导入结果
  'status.result_bookmark_done': '导入完成',
  'status.result_bookmark_partial': '部分失败',
  'status.result_bookmark_empty': '没有新增',
  'status.result_bookmark_failed': '失败 {n} 条：{reason}',
  'status.result_sync_added': '新增 {n} 条',
  'status.result_bookmark_skipped': '重复跳过 {n} 条',
  'status.result_bookmark_invalid': '无效 {n} 条',
  'empty.bookmark_all_exists': '所有书签都已存在',
  'btn.view_bookmarks': '查看导入的书签',
  'btn.view_bookmarks_short': '查看书签',
  'btn.import_again': '再次导入',
  'btn.retry_failed': '重试失败项',
};
