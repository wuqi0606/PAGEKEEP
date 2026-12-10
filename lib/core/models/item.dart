/// 统一条目的枚举与实体。
///
/// 字段与 `docs/item.schema.json` 一一对应；SQLite 列名见
/// `arch/schema-field-map.json`（camelCase → snake_case）。
library;

/// 来源平台，与 docs/item.schema.json 的 platform 枚举一致。
enum Platform {
  bilibili('bilibili'),
  zhihu('zhihu'),
  tieba('tieba'),
  xiaohongshu('xiaohongshu'),
  xiaoheihe('xiaoheihe'),
  browser('browser');

  const Platform(this.wire);

  /// 落库/传输用的字符串值。
  final String wire;

  /// 从字符串解析，未知值抛 [ArgumentError]。
  static Platform fromWire(String value) {
    for (final Platform p in Platform.values) {
      if (p.wire == value) {
        return p;
      }
    }
    throw ArgumentError.value(value, 'platform', '未知平台');
  }
}

/// 来源类型：收藏 / 点赞 / 书签。
enum SourceType {
  favorite('favorite'),
  like('like'),
  bookmark('bookmark');

  const SourceType(this.wire);

  /// 落库/传输用的字符串值。
  final String wire;

  /// 从字符串解析，未知值抛 [ArgumentError]。
  static SourceType fromWire(String value) {
    for (final SourceType t in SourceType.values) {
      if (t.wire == value) {
        return t;
      }
    }
    throw ArgumentError.value(value, 'sourceType', '未知来源类型');
  }
}

/// 时间可信度：平台原值 / 推断 / 未知。
enum TimeConfidence {
  exact('exact'),
  approx('approx'),
  unknown('unknown');

  const TimeConfidence(this.wire);

  /// 落库/传输用的字符串值。
  final String wire;

  /// 从字符串解析，未知值抛 [ArgumentError]。
  static TimeConfidence fromWire(String value) {
    for (final TimeConfidence c in TimeConfidence.values) {
      if (c.wire == value) {
        return c;
      }
    }
    throw ArgumentError.value(value, 'timeConfidence', '未知时间可信度');
  }
}

/// 条目状态：正常 / 已失效。
enum ItemStatus {
  available('available'),
  gone('gone');

  const ItemStatus(this.wire);

  /// 落库/传输用的字符串值。
  final String wire;

  /// 从字符串解析，未知值抛 [ArgumentError]。
  static ItemStatus fromWire(String value) {
    for (final ItemStatus s in ItemStatus.values) {
      if (s.wire == value) {
        return s;
      }
    }
    throw ArgumentError.value(value, 'status', '未知条目状态');
  }
}

/// 平台侧状态（收藏/点赞各一份）。
enum StateValue {
  on('on'),
  off('off'),
  unknown('unknown');

  const StateValue(this.wire);

  /// 落库/传输用的字符串值。
  final String wire;

  /// 从字符串解析，未知值抛 [ArgumentError]。
  static StateValue fromWire(String value) {
    for (final StateValue s in StateValue.values) {
      if (s.wire == value) {
        return s;
      }
    }
    throw ArgumentError.value(value, 'state', '未知状态值');
  }
}

/// 统一条目：六类来源共用一套字段。
class Item {
  /// 创建条目。
  const Item({
    required this.id,
    required this.contentKey,
    required this.sourceType,
    required this.platform,
    required this.nativeId,
    required this.title,
    required this.url,
    required this.jumpUrl,
    required this.timeConfidence,
    required this.status,
    required this.favoriteState,
    required this.likeState,
    required this.importedAt,
    required this.lastSeenAt,
    required this.importBatchId,
    this.summary,
    this.coverUrl,
    this.authorName,
    this.authorUrl,
    this.collectedAt,
    this.sourceFolderId,
    this.sourceFolderName,
    this.tags = const <String>[],
    this.note,
    this.extra,
  });

  /// 本地主键：平台:平台内ID:来源类型。
  final String id;

  /// 内容去重键：平台:平台内ID。
  final String contentKey;

  /// 来源类型。
  final SourceType sourceType;

  /// 来源平台。
  final Platform platform;

  /// 平台内 ID。
  final String nativeId;

  /// 标题。
  final String title;

  /// 摘要。
  final String? summary;

  /// 规范化链接。
  final String url;

  /// 端内跳转地址。
  final String jumpUrl;

  /// 封面图。
  final String? coverUrl;

  /// 作者 / UP 主 / 吧名。
  final String? authorName;

  /// 作者主页。
  final String? authorUrl;

  /// 收藏 / 点赞 / 加入书签时间。
  final DateTime? collectedAt;

  /// 时间可信度。
  final TimeConfidence timeConfidence;

  /// 来源收藏夹 / 书签文件夹 ID。
  final String? sourceFolderId;

  /// 来源分组显示名。
  final String? sourceFolderName;

  /// 本地标签（导入与同步都不覆盖）。
  final List<String> tags;

  /// 本地备注（导入与同步都不覆盖）。
  final String? note;

  /// 条目状态。
  final ItemStatus status;

  /// 平台侧收藏状态。
  final StateValue favoriteState;

  /// 平台侧点赞状态。
  final StateValue likeState;

  /// 首次入库时间。
  final DateTime importedAt;

  /// 最近一次同步仍出现的时间。
  final DateTime lastSeenAt;

  /// 导入批次 ID。
  final String importBatchId;

  /// 平台原始字段，仅排查用。
  final Map<String, Object?>? extra;

  /// 复制并替换部分字段。
  Item copyWith({
    String? title,
    String? summary,
    String? url,
    String? jumpUrl,
    String? coverUrl,
    String? authorName,
    String? authorUrl,
    DateTime? collectedAt,
    TimeConfidence? timeConfidence,
    String? sourceFolderId,
    String? sourceFolderName,
    List<String>? tags,
    String? note,
    ItemStatus? status,
    StateValue? favoriteState,
    StateValue? likeState,
    DateTime? lastSeenAt,
    Map<String, Object?>? extra,
  }) {
    return Item(
      id: id,
      contentKey: contentKey,
      sourceType: sourceType,
      platform: platform,
      nativeId: nativeId,
      title: title ?? this.title,
      summary: summary ?? this.summary,
      url: url ?? this.url,
      jumpUrl: jumpUrl ?? this.jumpUrl,
      coverUrl: coverUrl ?? this.coverUrl,
      authorName: authorName ?? this.authorName,
      authorUrl: authorUrl ?? this.authorUrl,
      collectedAt: collectedAt ?? this.collectedAt,
      timeConfidence: timeConfidence ?? this.timeConfidence,
      sourceFolderId: sourceFolderId ?? this.sourceFolderId,
      sourceFolderName: sourceFolderName ?? this.sourceFolderName,
      tags: tags ?? this.tags,
      note: note ?? this.note,
      status: status ?? this.status,
      favoriteState: favoriteState ?? this.favoriteState,
      likeState: likeState ?? this.likeState,
      importedAt: importedAt,
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
      importBatchId: importBatchId,
      extra: extra ?? this.extra,
    );
  }
}
