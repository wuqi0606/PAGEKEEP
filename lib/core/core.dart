/// 核心数据层（v0.1）导出入口。
///
/// 模块划分见 `arch/技术架构方案-v0.1.md` 第 5 节；本库只做数据层，
/// 不含 UI 与平台适配器逻辑。
library;

export 'db/core_database.dart';
export 'db/schema.dart';
export 'models/collection.dart';
export 'models/item.dart';
export 'models/write_job.dart';
export 'repositories/repositories.dart';
export 'repositories/sqlite_collection_repository.dart';
export 'repositories/sqlite_item_repository.dart';
export 'repositories/sqlite_sync_cursor_repository.dart';
export 'repositories/sqlite_tag_repository.dart';
export 'security/security.dart';
