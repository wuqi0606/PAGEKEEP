/// 同步源装配 v0.1：把五平台只读适配器装配成 [SyncSourcePort]。
///
/// 依据 #47 卡面与 #39 已验收的端口抽象：
/// - 能拉的平台只装配「已实测可用」的来源：B站收藏/点赞（#28）、知乎收藏条目
///   （#29）；其余来源（知乎点赞、贴吧收藏帖/点赞、小红书收藏/点赞、小黑盒
///   收藏/点赞）按各适配器的 `unsupported` 结论**原样透传**，不猜测实现；
/// - 贴吧「我喜欢的吧」（fetchLikedForums）返回的是吧列表不是帖子条目（契约
///   normalize 的 nativeId 是 tid），v0.1 不装配为同步来源，口径待 PMO 拍板
///   （Thread seq 2 已报）；
/// - 凭证：端口只接收「按平台取 cookie 原文」的回调（来源由调用方注入，
///   本层不实现安全存储、不落盘、不打日志）；[MapCredentialPort] 是示例实现；
/// - 限流参数逐端口取自各适配器的 rateLimit（契约值，D4 建议值 verified=false），
///   不伪装实测；
/// - 游标按 arch 契约：B站 pn 页码、知乎 offset；引擎约定 cursorValue 是
///   「下次 fetchPage 应传的值」（#39 语义）。
///
/// 本文件只 import 适配器，不改 adapters/ 与 core/ 任何文件。
library;

import '../adapters/bilibili/bilibili_adapter.dart' as bili;
import '../adapters/bilibili/bilibili_types.dart' as bili;
import '../adapters/tieba/tieba_adapter.dart' as tieba;
import '../adapters/tieba/tieba_models.dart' as tieba;
import '../adapters/tieba/tieba_result.dart' as tieba;
import '../adapters/xiaoheihe/xiaoheihe_adapter.dart' as xhh;
import '../adapters/xiaoheihe/xiaoheihe_models.dart' as xhh;
import '../adapters/xiaoheihe/xiaoheihe_result.dart' as xhh;
import '../adapters/xiaohongshu/xiaohongshu_adapter.dart' as xhs;
import '../adapters/xiaohongshu/xiaohongshu_result.dart' as xhs;
import '../adapters/zhihu/zhihu_adapter.dart' as zhihu;
import '../adapters/zhihu/zhihu_result.dart' as zhihu;
import '../core/models/item.dart' show Item;
import 'sync_models.dart';
import 'sync_ports.dart';

/// 按平台注入凭证的示例 [CredentialPort]。
///
/// 生产实现（安全存储）后续卡接入时替换这一层即可；本类只在内存持有映射，
/// 不落盘、不回显值。
class MapCredentialPort implements CredentialPort {
  /// 创建。[cookies] 为 平台标识（wire）→ cookie 原文（缺平台或 null 表示无凭证）。
  const MapCredentialPort(Map<String, String?> cookies) : _cookies = cookies;

  final Map<String, String?> _cookies;

  @override
  Future<String?> credentialFor(String platform) async => _cookies[platform];
}

/// 端口公共基座：限流参数与标识字段，[fetchPage] 由各端口实现。
abstract class _SyncSourceBase implements SyncSourcePort {
  const _SyncSourceBase({
    required this.platform,
    required this.scope,
    required this.batchSize,
    required this.intervalMs,
    required this.maxRetries,
    required this.rateLimitSource,
    required this.rateLimitVerified,
  });

  @override
  final String platform;

  @override
  final SyncScope scope;

  @override
  final int batchSize;

  @override
  final int intervalMs;

  @override
  final int maxRetries;

  @override
  final String rateLimitSource;

  @override
  final bool rateLimitVerified;
}

/// B站收藏列表端口（真实拉取）。
///
/// 游标：pn 页码（契约 cursor 字段）；首拉 cursor 为 null 从第 1 页开始，
/// 每页成功返回「下一页页码」作为 cursorValue（#39 引擎语义）。
class BilibiliFavoriteSource extends _SyncSourceBase {
  /// 创建端口。[adapter] 为 B站只读适配器；[folderId] 为收藏夹 media_id；
  /// [credential] 每次拉取前取 cookie 原文（null 走匿名，适配器会回 -101）；
  /// [pageSize] 为接口真实页大小（B站 fav/resource/list 的 ps 上限 20，POC 实测口径）；
  /// [batchIdFactory] 与 [clock] 便于测试固定。
  BilibiliFavoriteSource({
    required bili.BilibiliAdapter adapter,
    required this.folderId,
    this.folderName,
    required this.credential,
    this.pageSize = 20,
    String Function()? batchIdFactory,
    DateTime Function()? clock,
  }) : _adapter = adapter,
       _batchIdFactory = batchIdFactory ?? _defaultBatchId('bilibili'),
       _clock = clock ?? _defaultClock,
       super(
         platform: bili.BilibiliAdapter.platformId,
         scope: SyncScope.favorite,
         batchSize: adapter.rateLimit.batchSize,
         intervalMs: adapter.rateLimit.interval.inMilliseconds,
         maxRetries: adapter.rateLimit.maxRetries,
         rateLimitSource: adapter.rateLimit.source,
         rateLimitVerified: adapter.rateLimit.verified,
       );

  final bili.BilibiliAdapter _adapter;

  /// 收藏夹 media_id（接口参数）。
  final String folderId;

  /// 收藏夹显示名（写入条目来源信息；没有为 null）。
  final String? folderName;

  /// 每次拉取前取 cookie 原文（null 匿名）。
  final Future<String?> Function() credential;

  /// 接口真实页大小（适配器内部会把更大的值钳回 20）。
  final int pageSize;

  final String Function() _batchIdFactory;
  final DateTime Function() _clock;

  @override
  Future<SyncPageResult> fetchPage(String? cursor) async {
    final int page = _parsePage(cursor);
    final String? cookie = await credential();
    final bili.AdapterResult<bili.Page<bili.RawItem>> result = await _adapter
        .fetchFavorites(
          folderId: folderId,
          cursor: bili.FetchCursor(page: page),
          limit: pageSize,
          credential: bili.CredentialRef(cookie: cookie),
        );
    if (result is bili.AdapterFailure<bili.Page<bili.RawItem>>) {
      return _failFromBili(result.error);
    }
    final bili.Page<bili.RawItem> value =
        (result as bili.AdapterOk<bili.Page<bili.RawItem>>).value;
    final List<Item> items = <Item>[];
    for (final bili.RawItem raw in value.items) {
      try {
        final bili.ItemDraft draft = _adapter.normalize(
          raw,
          bili.SourceContext(
            source: bili.RawItemSource.favorite,
            folderId: folderId,
            folderName: folderName,
          ),
        );
        items.add(
          draft.toItem(importBatchId: _batchIdFactory(), importedAt: _clock()),
        );
      } on FormatException catch (e) {
        // 不静默丢弃：缺主键属数据异常，整页按 parse 分类失败（arch 5.6）。
        return SyncPageResult.fail(
          SyncErrorCategory.parse,
          errorCode: 'normalize_error',
          errorMessage: 'B站收藏条目标准化失败：${e.message}',
        );
      }
    }
    return _okFromBili(value, items);
  }
}

/// B站点赞列表端口（真实拉取）。
///
/// 游标：pn 页码；点赞接口没有收藏时间与收藏夹信息，[ItemDraft.toItem] 落
/// likeState=on、favoriteState=unknown（#28 适配器既有语义）。
class BilibiliLikeSource extends _SyncSourceBase {
  /// 创建端口。[mid] 为本人账号 ID（点赞列表按用户拉取）。
  BilibiliLikeSource({
    required bili.BilibiliAdapter adapter,
    required this.mid,
    required this.credential,
    this.pageSize = 20,
    String Function()? batchIdFactory,
    DateTime Function()? clock,
  }) : _adapter = adapter,
       _batchIdFactory = batchIdFactory ?? _defaultBatchId('bilibili'),
       _clock = clock ?? _defaultClock,
       super(
         platform: bili.BilibiliAdapter.platformId,
         scope: SyncScope.like,
         batchSize: adapter.rateLimit.batchSize,
         intervalMs: adapter.rateLimit.interval.inMilliseconds,
         maxRetries: adapter.rateLimit.maxRetries,
         rateLimitSource: adapter.rateLimit.source,
         rateLimitVerified: adapter.rateLimit.verified,
       );

  final bili.BilibiliAdapter _adapter;

  /// 本人账号 mid。
  final int mid;

  /// 每次拉取前取 cookie 原文（null 匿名）。
  final Future<String?> Function() credential;

  /// 接口真实页大小（适配器内部会把更大的值钳回 20）。
  final int pageSize;

  final String Function() _batchIdFactory;
  final DateTime Function() _clock;

  @override
  Future<SyncPageResult> fetchPage(String? cursor) async {
    final int page = _parsePage(cursor);
    final String? cookie = await credential();
    final bili.AdapterResult<bili.Page<bili.RawItem>> result = await _adapter
        .fetchLikes(
          mid: mid,
          cursor: bili.FetchCursor(page: page),
          limit: pageSize,
          credential: bili.CredentialRef(cookie: cookie),
        );
    if (result is bili.AdapterFailure<bili.Page<bili.RawItem>>) {
      return _failFromBili(result.error);
    }
    final bili.Page<bili.RawItem> value =
        (result as bili.AdapterOk<bili.Page<bili.RawItem>>).value;
    final List<Item> items = <Item>[];
    for (final bili.RawItem raw in value.items) {
      try {
        final bili.ItemDraft draft = _adapter.normalize(
          raw,
          const bili.SourceContext(source: bili.RawItemSource.like),
        );
        items.add(
          draft.toItem(importBatchId: _batchIdFactory(), importedAt: _clock()),
        );
      } on FormatException catch (e) {
        return SyncPageResult.fail(
          SyncErrorCategory.parse,
          errorCode: 'normalize_error',
          errorMessage: 'B站点赞条目标准化失败：${e.message}',
        );
      }
    }
    return _okFromBili(value, items);
  }
}

/// 知乎收藏条目端口（真实拉取）。
///
/// 游标：offset（契约 cursor 字段；paging.is_end 判定是否有下一页）。
/// 适配器直接返回标准化 [Item]，装配层只做游标与失败映射。
class ZhihuFavoriteSource extends _SyncSourceBase {
  /// 创建端口。[folderId] 为知乎收藏夹 ID；[folderName] 可选显示名。
  ZhihuFavoriteSource({
    required zhihu.ZhihuAdapter adapter,
    required this.folderId,
    this.folderName,
    this.pageSize = 20,
  }) : _adapter = adapter,
       super(
         platform: adapter.platform,
         scope: SyncScope.favorite,
         batchSize: adapter.rateLimit.batchSize,
         intervalMs: adapter.rateLimit.intervalMs,
         maxRetries: adapter.rateLimit.maxRetries,
         rateLimitSource: adapter.rateLimit.source,
         rateLimitVerified: adapter.rateLimit.verified,
       );

  final zhihu.ZhihuAdapter _adapter;

  /// 知乎收藏夹 ID。
  final String folderId;

  /// 收藏夹显示名（可选）。
  final String? folderName;

  /// 每页条数（适配器默认 20，契约 URL 的 limit 参数）。
  final int pageSize;

  @override
  Future<SyncPageResult> fetchPage(String? cursor) async {
    final int offset = cursor == null || cursor.isEmpty
        ? 0
        : (int.tryParse(cursor) ?? 0);
    final zhihu.AdapterResult<zhihu.Page<Item>> result = await _adapter
        .fetchFavoriteItems(folderId, offset: offset, limit: pageSize);
    if (result.isFailure) {
      return _failFromZhihu(result.error!);
    }
    final zhihu.Page<Item> value = result.value!;
    // 空页但 is_end=false 的防护：至少推进 pageSize，避免游标原地打转。
    final int advance = value.items.isEmpty ? pageSize : value.items.length;
    final int nextOffset = offset + advance;
    return SyncPageResult.ok(
      items: value.items,
      hasMore: value.hasMore,
      cursorValue: value.hasMore ? '$nextOffset' : null,
      total: value.total >= 0 ? value.total : null,
    );
  }
}

/// 知乎点赞列表端口：适配器结论为 unsupported（POC 未找到可用接口），原样透传。
class ZhihuLikeSource extends _SyncSourceBase {
  /// 创建端口。
  ZhihuLikeSource({required zhihu.ZhihuAdapter adapter})
    : super(
        platform: adapter.platform,
        scope: SyncScope.like,
        batchSize: adapter.rateLimit.batchSize,
        intervalMs: adapter.rateLimit.intervalMs,
        maxRetries: adapter.rateLimit.maxRetries,
        rateLimitSource: adapter.rateLimit.source,
        rateLimitVerified: adapter.rateLimit.verified,
      ) {
    _adapter = adapter;
  }

  late final zhihu.ZhihuAdapter _adapter;

  @override
  Future<SyncPageResult> fetchPage(String? cursor) async {
    final zhihu.AdapterResult<zhihu.Page<Item>> result = await _adapter
        .fetchLikes();
    if (result.isOk) {
      return _unexpectedOk();
    }
    return _failFromZhihu(result.error!);
  }
}

/// 贴吧收藏帖端口：老入口已死（#11 实测 302），适配器返回 unsupported，原样透传。
class TiebaFavoriteSource extends _SyncSourceBase {
  /// 创建端口。
  TiebaFavoriteSource({required tieba.TiebaAdapter adapter})
    : super(
        platform: adapter.platform,
        scope: SyncScope.favorite,
        batchSize: adapter.rateLimit.batchSize,
        intervalMs: adapter.rateLimit.intervalMs,
        maxRetries: adapter.rateLimit.maxRetries,
        rateLimitSource: adapter.rateLimit.source,
        rateLimitVerified: adapter.rateLimit.verified,
      ) {
    _adapter = adapter;
  }

  late final tieba.TiebaAdapter _adapter;

  @override
  Future<SyncPageResult> fetchPage(String? cursor) async {
    final tieba.AdapterResult<tieba.Page<tieba.TiebaLikedForum>> result =
        await _adapter.fetchFavorites();
    if (result.isOk) {
      return _unexpectedOk();
    }
    return _failFromTieba(result.error!);
  }
}

/// 贴吧点赞列表端口：平台没有个人维度点赞列表，适配器返回 unsupported，原样透传。
class TiebaLikeSource extends _SyncSourceBase {
  /// 创建端口。
  TiebaLikeSource({required tieba.TiebaAdapter adapter})
    : super(
        platform: adapter.platform,
        scope: SyncScope.like,
        batchSize: adapter.rateLimit.batchSize,
        intervalMs: adapter.rateLimit.intervalMs,
        maxRetries: adapter.rateLimit.maxRetries,
        rateLimitSource: adapter.rateLimit.source,
        rateLimitVerified: adapter.rateLimit.verified,
      ) {
    _adapter = adapter;
  }

  late final tieba.TiebaAdapter _adapter;

  @override
  Future<SyncPageResult> fetchPage(String? cursor) async {
    final tieba.AdapterResult<tieba.Page<tieba.TiebaLikedForum>> result =
        await _adapter.fetchLikes();
    if (result.isOk) {
      return _unexpectedOk();
    }
    return _failFromTieba(result.error!);
  }
}

/// 小红书收藏列表端口：接口未捕获（#11 实测），适配器返回 unsupported，原样透传。
class XiaohongshuFavoriteSource extends _SyncSourceBase {
  /// 创建端口。
  XiaohongshuFavoriteSource({required xhs.XhsAdapter adapter})
    : super(
        platform: adapter.platform,
        scope: SyncScope.favorite,
        batchSize: adapter.rateLimit.batchSize,
        intervalMs: adapter.rateLimit.intervalMs,
        maxRetries: adapter.rateLimit.maxRetries,
        rateLimitSource: adapter.rateLimit.source,
        rateLimitVerified: adapter.rateLimit.verified,
      ) {
    _adapter = adapter;
  }

  late final xhs.XhsAdapter _adapter;

  @override
  Future<SyncPageResult> fetchPage(String? cursor) async {
    final xhs.AdapterResult<xhs.Page<Item>> result = await _adapter
        .fetchFavorites();
    if (result.isOk) {
      return _unexpectedOk();
    }
    return _failFromXhs(result.error!);
  }
}

/// 小红书点赞列表端口：「赞过」接口名未确认（POC 404），适配器返回 unsupported，原样透传。
class XiaohongshuLikeSource extends _SyncSourceBase {
  /// 创建端口。
  XiaohongshuLikeSource({required xhs.XhsAdapter adapter})
    : super(
        platform: adapter.platform,
        scope: SyncScope.like,
        batchSize: adapter.rateLimit.batchSize,
        intervalMs: adapter.rateLimit.intervalMs,
        maxRetries: adapter.rateLimit.maxRetries,
        rateLimitSource: adapter.rateLimit.source,
        rateLimitVerified: adapter.rateLimit.verified,
      ) {
    _adapter = adapter;
  }

  late final xhs.XhsAdapter _adapter;

  @override
  Future<SyncPageResult> fetchPage(String? cursor) async {
    final xhs.AdapterResult<xhs.Page<Item>> result = await _adapter
        .fetchLikes();
    if (result.isOk) {
      return _unexpectedOk();
    }
    return _failFromXhs(result.error!);
  }
}

/// 小黑盒收藏列表端口：接口未定位（#11 实测 404），适配器返回 unsupported，原样透传。
class XiaoheiheFavoriteSource extends _SyncSourceBase {
  /// 创建端口。
  XiaoheiheFavoriteSource({required xhh.XiaoheiheAdapter adapter})
    : super(
        platform: adapter.platform,
        scope: SyncScope.favorite,
        batchSize: adapter.rateLimit.batchSize,
        intervalMs: adapter.rateLimit.intervalMs,
        maxRetries: adapter.rateLimit.maxRetries,
        rateLimitSource: adapter.rateLimit.source,
        rateLimitVerified: adapter.rateLimit.verified,
      ) {
    _adapter = adapter;
  }

  late final xhh.XiaoheiheAdapter _adapter;

  @override
  Future<SyncPageResult> fetchPage(String? cursor) async {
    final xhh.AdapterResult<xhh.Page<xhh.XhhMoment>> result = await _adapter
        .fetchFavorites();
    if (result.isOk) {
      return _unexpectedOk();
    }
    return _failFromXhh(result.error!);
  }
}

/// 小黑盒点赞列表端口：接口未定位（award 路径 404），适配器返回 unsupported，原样透传。
class XiaoheiheLikeSource extends _SyncSourceBase {
  /// 创建端口。
  XiaoheiheLikeSource({required xhh.XiaoheiheAdapter adapter})
    : super(
        platform: adapter.platform,
        scope: SyncScope.like,
        batchSize: adapter.rateLimit.batchSize,
        intervalMs: adapter.rateLimit.intervalMs,
        maxRetries: adapter.rateLimit.maxRetries,
        rateLimitSource: adapter.rateLimit.source,
        rateLimitVerified: adapter.rateLimit.verified,
      ) {
    _adapter = adapter;
  }

  late final xhh.XiaoheiheAdapter _adapter;

  @override
  Future<SyncPageResult> fetchPage(String? cursor) async {
    final xhh.AdapterResult<xhh.Page<xhh.XhhMoment>> result = await _adapter
        .fetchLikes();
    if (result.isOk) {
      return _unexpectedOk();
    }
    return _failFromXhh(result.error!);
  }
}

// —— 公共映射工具 ——

/// B站适配器错误 → 同步页失败结果（显式 switch，不依赖 enum 运行时反射）。
SyncPageResult _failFromBili(bili.AdapterError error) {
  final SyncErrorCategory category = switch (error.kind) {
    bili.AdapterErrorKind.notLoggedIn => SyncErrorCategory.authExpired,
    bili.AdapterErrorKind.privacyHidden => SyncErrorCategory.permission,
    bili.AdapterErrorKind.riskControl => SyncErrorCategory.rateLimited,
    bili.AdapterErrorKind.network => SyncErrorCategory.network,
    bili.AdapterErrorKind.parse => SyncErrorCategory.parse,
    bili.AdapterErrorKind.unknown => SyncErrorCategory.unknown,
  };
  return SyncPageResult.fail(
    category,
    errorCode: error.code?.toString() ?? '',
    errorMessage: error.message,
    retryable: error.retryable,
  );
}

/// 组装失败消息：带证据路径（各平台 AdapterError 同形字段）。
String _failMessage({required String message, String? evidence}) {
  if (evidence == null || evidence.isEmpty) {
    return message;
  }
  return '$message（证据：$evidence）';
}

/// 知乎适配器错误 → 同步页失败结果（unsupported/apiError 归 unknown，arch 5.6）。
SyncPageResult _failFromZhihu(zhihu.AdapterError error) {
  final SyncErrorCategory category = switch (error.kind) {
    zhihu.AdapterErrorKind.notLoggedIn => SyncErrorCategory.authExpired,
    zhihu.AdapterErrorKind.rateLimited => SyncErrorCategory.rateLimited,
    zhihu.AdapterErrorKind.network => SyncErrorCategory.network,
    zhihu.AdapterErrorKind.parse => SyncErrorCategory.parse,
    zhihu.AdapterErrorKind.unsupported => SyncErrorCategory.unknown,
    zhihu.AdapterErrorKind.apiError => SyncErrorCategory.unknown,
  };
  return SyncPageResult.fail(
    category,
    errorCode: error.code,
    errorMessage: _failMessage(
      message: error.message,
      evidence: error.evidence,
    ),
  );
}

/// 贴吧适配器错误 → 同步页失败结果。
SyncPageResult _failFromTieba(tieba.AdapterError error) {
  final SyncErrorCategory category = switch (error.kind) {
    tieba.AdapterErrorKind.notLoggedIn => SyncErrorCategory.authExpired,
    tieba.AdapterErrorKind.rateLimited => SyncErrorCategory.rateLimited,
    tieba.AdapterErrorKind.network => SyncErrorCategory.network,
    tieba.AdapterErrorKind.parse => SyncErrorCategory.parse,
    tieba.AdapterErrorKind.unsupported => SyncErrorCategory.unknown,
    tieba.AdapterErrorKind.apiError => SyncErrorCategory.unknown,
  };
  return SyncPageResult.fail(
    category,
    errorCode: error.code,
    errorMessage: _failMessage(
      message: error.message,
      evidence: error.evidence,
    ),
  );
}

/// 小红书适配器错误 → 同步页失败结果。
SyncPageResult _failFromXhs(xhs.AdapterError error) {
  final SyncErrorCategory category = switch (error.kind) {
    xhs.AdapterErrorKind.notLoggedIn => SyncErrorCategory.authExpired,
    xhs.AdapterErrorKind.rateLimited => SyncErrorCategory.rateLimited,
    xhs.AdapterErrorKind.network => SyncErrorCategory.network,
    xhs.AdapterErrorKind.parse => SyncErrorCategory.parse,
    xhs.AdapterErrorKind.unsupported => SyncErrorCategory.unknown,
    xhs.AdapterErrorKind.apiError => SyncErrorCategory.unknown,
  };
  return SyncPageResult.fail(
    category,
    errorCode: error.code,
    errorMessage: _failMessage(
      message: error.message,
      evidence: error.evidence,
    ),
  );
}

/// 小黑盒适配器错误 → 同步页失败结果。
SyncPageResult _failFromXhh(xhh.AdapterError error) {
  final SyncErrorCategory category = switch (error.kind) {
    xhh.AdapterErrorKind.notLoggedIn => SyncErrorCategory.authExpired,
    xhh.AdapterErrorKind.rateLimited => SyncErrorCategory.rateLimited,
    xhh.AdapterErrorKind.network => SyncErrorCategory.network,
    xhh.AdapterErrorKind.parse => SyncErrorCategory.parse,
    xhh.AdapterErrorKind.unsupported => SyncErrorCategory.unknown,
    xhh.AdapterErrorKind.apiError => SyncErrorCategory.unknown,
  };
  return SyncPageResult.fail(
    category,
    errorCode: error.code,
    errorMessage: _failMessage(
      message: error.message,
      evidence: error.evidence,
    ),
  );
}

/// B站页结果 → 同步页成功结果（cursorValue = 下一页页码）。
SyncPageResult _okFromBili(bili.Page<bili.RawItem> page, List<Item> items) {
  return SyncPageResult.ok(
    items: items,
    hasMore: page.hasMore,
    cursorValue: page.hasMore ? '${page.page + 1}' : null,
    total: page.total,
  );
}

/// unsupported 端口收到「成功」时的防御分支：声明不支持却返回成功属异常，
/// 按未知分类整批失败，不伪装、不转换非 Item 数据。
SyncPageResult _unexpectedOk() {
  return const SyncPageResult.fail(
    SyncErrorCategory.unknown,
    errorCode: 'unexpected_success',
    errorMessage: '适配器声明该来源不支持却返回了成功结果，装配层拒绝转换',
  );
}

int _parsePage(String? cursor) {
  if (cursor == null || cursor.isEmpty) {
    return 1;
  }
  final int? parsed = int.tryParse(cursor);
  if (parsed == null || parsed < 1) {
    return 1;
  }
  return parsed;
}

String Function() _defaultBatchId(String platform) {
  return () => 'sync-$platform-${DateTime.now().millisecondsSinceEpoch}';
}

DateTime _defaultClock() => DateTime.now().toUtc();
