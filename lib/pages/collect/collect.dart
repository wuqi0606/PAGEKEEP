/// 收藏箱域页面（P-08 列表 / P-09 详情 / P-11 搜索）导出入口。
///
/// 同时导出页面依赖与文案口径（collect_copy.dart），宿主外壳按此装配：
/// 构造 [AppGraph]、按连接状态与上次同步时间建 [CollectDeps]、再把页面挂进
/// 导航。页面本身不含路由与数据层初始化，方便单测与后续外壳替换。
library;

export 'add_to_collection_result.dart';
export 'add_to_collection_sheet.dart';
export 'collect_copy.dart';
export 'collect_widgets.dart';
export 'copy_bundle.dart';
export 'inbox_page.dart';
export 'item_detail_page.dart';
export 'search_page.dart';
