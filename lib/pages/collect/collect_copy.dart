/// 收藏箱域（P-08 收藏箱列表 / P-09 条目详情 / P-11 搜索页）的共享口径。
///
/// 三件事收在这里：
/// - [CollectCopy]：界面文案一律按 key 从 copy/ui-strings.json 取（快照见
///   copy_bundle.dart），页面代码不写字面量中文；
/// - [CollectDeps]：页面需要的全部外部依赖（数据层装配图 [AppGraph]、离线
///   标志、上次同步时间、写能力平台集合、宿主回调）走构造注入，页面自己不
///   连网络、不读写本机文件；
/// - 展示用小函数：时间格式、来源/时间标签、平台角标映射。
library;

import 'package:bookmark_hub/bootstrap/bootstrap.dart';
import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/ui/cmp_ui.dart';

import 'add_to_collection_result.dart';
import 'copy_bundle.dart';

/// 界面文案表：key → 文本，值来自 copy/ui-strings.json（#38 已验收）。
///
/// 取不到 key 时返回 `⟪key⟫`（显式暴露缺文案，而不是静默显示空串）；测试
/// 断言页面用到的 key 都在表里、表里的值都与源文件一致。
class CollectCopy {
  /// 用给定映射建文案表（测试可传自己的表）。
  const CollectCopy(this._strings);

  /// 标准文案表（copy/ui-strings.json 中本域的快照）。
  const CollectCopy.standard() : _strings = collectCopyBundle;

  final Map<String, String> _strings;

  /// 按 key 取文案；[vars] 替换文本里的 `{name}` 占位符。
  String text(String key, [Map<String, Object?>? vars]) {
    final String? raw = _strings[key];
    if (raw == null) {
      return '⟪$key⟫';
    }
    if (vars == null || vars.isEmpty) {
      return raw;
    }
    String out = raw;
    vars.forEach((String name, Object? value) {
      out = out.replaceAll('{$name}', '${value ?? ''}');
    });
    return out;
  }

  /// 表里是否有该 key（测试与防御用）。
  bool has(String key) => _strings.containsKey(key);

  /// 表内 key 集合（防漂移测试用）。
  Iterable<String> get keys => _strings.keys;

  /// 表内条目数。
  int get length => _strings.length;
}

/// 一次同步「截断」的说明（部分结果横幅用）：读到的条数 / 本应收到的条数。
class CollectTruncation {
  /// 创建截断说明。
  const CollectTruncation({required this.synced, required this.total});

  /// 本次实际写入的条数。
  final int synced;

  /// 平台侧声明的总数。
  final int total;
}

/// 搜索历史（P-11 最近搜索）。页面只依赖这个接口。
abstract class SearchHistory {
  /// 当前历史（新的在前，最多 5 条）。
  List<String> get entries;

  /// 记一条搜索词（去重、去空白、置顶）。
  Future<void> record(String keyword);

  /// 删除单条。
  Future<void> remove(String keyword);

  /// 清空。
  Future<void> clear();
}

/// 内存实现：页面内的默认历史（重启不保留）。
///
/// 持久化历史需要数据层加表/字段，属后续数据卡；本卡先用内存实现，
/// 换实现时只要满足 [SearchHistory] 接口即可，页面不改。
class InMemorySearchHistory implements SearchHistory {
  /// 创建内存历史；[limit] 最多保留条数（默认 5，与规格一致）。
  InMemorySearchHistory({this.limit = 5});

  /// 最多保留条数。
  final int limit;

  final List<String> _entries = <String>[];

  @override
  List<String> get entries => List<String>.unmodifiable(_entries);

  @override
  Future<void> record(String keyword) async {
    final String trimmed = keyword.trim();
    if (trimmed.isEmpty) {
      return;
    }
    _entries.removeWhere(
      (String e) => e.toLowerCase() == trimmed.toLowerCase(),
    );
    _entries.insert(0, trimmed);
    if (_entries.length > limit) {
      _entries.removeRange(limit, _entries.length);
    }
  }

  @override
  Future<void> remove(String keyword) async {
    _entries.removeWhere((String e) => e == keyword);
  }

  @override
  Future<void> clear() async {
    _entries.clear();
  }
}

/// 页面依赖：数据层装配图 + 环境与宿主回调（全部构造注入，页面不自己连网络）。
class CollectDeps {
  /// 创建依赖。
  ///
  /// [writeCapablePlatforms] 与写路由注册的执行器一致（当前仅 B站，D9 口径
  /// 「默认开启 + 按平台能力开关」）：不在集合里的平台不渲染写入口，因为写了
  /// 也只会得到「平台不支持」。宿主装配时应传 `graph.writeExecutors.keys`。
  const CollectDeps({
    required this.graph,
    this.copy = const CollectCopy.standard(),
    this.offline = false,
    this.lastSyncedAt,
    this.truncation,
    this.changedContentKeys = const <String>{},
    this.writeCapablePlatforms = const <Platform>{Platform.bilibili},
    this.searchHistory,
    this.onOpenDetail,
    this.onGoConnect,
    this.onGoImportBookmarks,
    this.onGoSync,
    this.onOpenFilter,
    this.onOpenSearch,
    this.onAddToCollection,
    this.onOpenItemUrl,
    this.onOpenItemSearchUrl,
    this.onShare,
    this.onCopyLink,
    this.onDeleted,
    this.onTagsChanged,
  });

  /// 数据层装配图（条目/标签/写任务仓储与写路由都从这里取）。
  final AppGraph graph;

  /// 文案表。
  final CollectCopy copy;

  /// 是否离线（由外壳的连接状态注入；页面不探测网络）。
  final bool offline;

  /// 上次同步时间（无同步记录时为空）。
  final DateTime? lastSyncedAt;

  /// 上次同步被截断的说明（为空表示没有部分结果）。
  final CollectTruncation? truncation;

  /// 平台状态发生变化的 contentKey 集合（同步回读结果，由外壳注入）。
  final Set<String> changedContentKeys;

  /// 有写能力的平台（默认只有 B站，与写执行器注册表一致）。
  final Set<Platform> writeCapablePlatforms;

  /// 搜索历史实现；为空时页面用内存实现。
  final SearchHistory? searchHistory;

  /// 点条目 → 打开详情（参数为条目 id）。
  final void Function(String itemId)? onOpenDetail;

  /// 「接入平台账号」入口（跳 P-01/P-03 登录）。
  final void Function()? onGoConnect;

  /// 「导入浏览器书签」入口（跳 P-05）。
  final void Function()? onGoImportBookmarks;

  /// 「去同步」入口（跳 P-02）。
  final void Function()? onGoSync;

  /// 「筛选与排序」入口（打开 P-10 面板）。
  final void Function()? onOpenFilter;

  /// 「搜索」入口（打开 P-11 搜索页）。
  final void Function()? onOpenSearch;

  /// 「加入集合」多选动作（参数为选中的 contentKey 集合）。
  ///
  /// 宿主负责打开集合选择器并写入（写入放在选择器里，见
  /// [AddToCollectionResult] 的说明），返回结果给页面出 toast 与失败横幅；
  /// 返回 null 表示用户取消（页面不提示）。未接线时页面给
  /// `toast.collection_pending` 轻提示，不伪造成功。
  final Future<AddToCollectionResult?> Function(Set<String> contentKeys)?
  onAddToCollection;

  /// 打开原平台（宿主负责用系统打开 [Item.jumpUrl]，缺省回退 [Item.url]）。
  final void Function(Item item)? onOpenItemUrl;

  /// 失效条目的替代动作：打开平台搜索页。
  final void Function(Item item)? onOpenItemSearchUrl;

  /// 分享（安卓系统分享面板；PC 走 [onCopyLink]）。
  final void Function(Item item)? onShare;

  /// 复制链接（宿主注入剪贴板实现）。回调返回后页面出 toast。
  final void Function(String text)? onCopyLink;

  /// 删除本地成功后通知宿主（参数为条目 id）：宿主把该条从列表移除，
  /// 必要时返回列表页（P-09 的「删除本地」）。
  final void Function(String itemId)? onDeleted;

  /// 多选「加标签」写库成功后通知宿主（参数为被挂标签的条目 id 集合）：
  /// 宿主据此让已打开的 P-09 详情重载该条，避免跨页数据过期（#83）。
  final void Function(Set<String> itemIds)? onTagsChanged;

  /// 该平台是否具备写能力。
  bool canWrite(Platform platform) => writeCapablePlatforms.contains(platform);
}

/// 统一时间展示：本地时区 `yyyy-MM-dd HH:mm`（空值返回空串）。
String formatCollectMoment(DateTime? at) {
  if (at == null) {
    return '';
  }
  final DateTime local = at.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)} '
      '${two(local.hour)}:${two(local.minute)}';
}

/// 条目来源标签：收藏 / 点赞 / 书签（按 key 取文案）。
String collectSourceLabel(CollectCopy copy, SourceType sourceType) {
  switch (sourceType) {
    case SourceType.favorite:
      return copy.text('status.fav');
    case SourceType.like:
      return copy.text('status.like');
    case SourceType.bookmark:
      return copy.text('nav.chip.bookmark');
  }
}

/// 条目时间标签：按来源选「收藏于 / 点赞于 / 加入书签于」；无时间给「时间未知」。
String collectItemTimeLabel(CollectCopy copy, Item item) {
  final String time = formatCollectMoment(item.collectedAt);
  if (time.isEmpty) {
    return copy.text('status.time_unknown');
  }
  final String key = switch (item.sourceType) {
    SourceType.favorite => 'status.time_collected',
    SourceType.like => 'status.time_liked',
    SourceType.bookmark => 'guide.time_label',
  };
  return copy.text(key, <String, Object?>{'time': time});
}

/// 时间可信度标签：平台原值 / 推断 / 平台未提供。
String collectTimeConfidenceLabel(CollectCopy copy, TimeConfidence confidence) {
  switch (confidence) {
    case TimeConfidence.exact:
      return copy.text('guide.time_exact');
    case TimeConfidence.approx:
      return copy.text('guide.time_approx');
    case TimeConfidence.unknown:
      return copy.text('guide.time_unknown');
  }
}

/// 数据层平台 → CMP 平台角标（文字 + 颜色，不引入 Logo）。
CmpPlatform cmpPlatformOf(Platform platform) {
  switch (platform) {
    case Platform.bilibili:
      return CmpPlatform.bilibili;
    case Platform.zhihu:
      return CmpPlatform.zhihu;
    case Platform.tieba:
      return CmpPlatform.tieba;
    case Platform.xiaohongshu:
      return CmpPlatform.xiaohongshu;
    case Platform.xiaoheihe:
      return CmpPlatform.xiaoheihe;
    case Platform.browser:
      return CmpPlatform.browser;
  }
}

/// 同一条内容多来源时的状态取值：任一行非 unknown 即取到（与写路由同口径）。
StateValue favoriteStateOf(List<Item> items) {
  for (final Item item in items) {
    if (item.favoriteState != StateValue.unknown) {
      return item.favoriteState;
    }
  }
  return StateValue.unknown;
}

/// 同一条内容多来源时的点赞状态取值。
StateValue likeStateOf(List<Item> items) {
  for (final Item item in items) {
    if (item.likeState != StateValue.unknown) {
      return item.likeState;
    }
  }
  return StateValue.unknown;
}
