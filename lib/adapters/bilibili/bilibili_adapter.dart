/// B站只读适配器 v0.1。
///
/// 方法形状对齐 `arch/技术架构方案-v0.1.md` 第 3.1 节的 `PlatformAdapter`：
/// 所有方法返回 [AdapterResult]，失败包成 [AdapterError]，不抛业务异常。
/// 只做读：登录态检查、收藏夹列表、收藏明细（分页 + has_more）、点赞列表；
/// 写操作不在本卡范围。
library;

import 'bilibili_endpoints.dart';
import 'bilibili_mapper.dart';
import 'bilibili_transport.dart';
import 'bilibili_types.dart';

/// B站只读适配器。
class BilibiliAdapter {
  /// 创建适配器。[transport] 为空时用真实 HTTP；单测必须注入夹具传输层。
  BilibiliAdapter({BilibiliTransport? transport})
    : _transport = transport ?? HttpBilibiliTransport();

  final BilibiliTransport _transport;

  /// 平台标识。
  static const String platformId = 'bilibili';

  /// 契约里的限流参数（来源：arch 限流表）。
  RateLimitPolicy get rateLimit => const RateLimitPolicy(
    batchSize: bilibiliBatchSize,
    interval: Duration(milliseconds: bilibiliIntervalMs),
    maxRetries: bilibiliMaxRetries,
    backoff: bilibiliBackoffText,
    source: bilibiliRateLimitSource,
    verified: false,
  );

  /// 登录态：调 `nav` 接口，`code=0` 且 `data.isLogin=true` 视为已登录。
  ///
  /// 未登录返回 [AdapterOk]（`isLoggedIn=false`），不当作失败——「没登录」是正常状态。
  Future<AdapterResult<LoginState>> checkLogin(CredentialRef credential) async {
    final AdapterResult<Map<String, Object?>> body = await _getJson(
      bilibiliNavUri(),
      credential.headers,
    );
    if (body is AdapterFailure<Map<String, Object?>>) {
      // -101 在 nav 接口里就是「未登录」，转成正常结果而不是错误。
      if (body.error.kind == AdapterErrorKind.notLoggedIn) {
        return const AdapterOk<LoginState>(LoginState(isLoggedIn: false));
      }
      return AdapterFailure<LoginState>(body.error);
    }
    final Map<String, Object?>? data = _asMap(
      (body as AdapterOk<Map<String, Object?>>).value['data'],
    );
    final bool isLogin = data?['isLogin'] == true;
    final int? mid = _asInt(data?['mid']);
    final String? uname = _asStringOrNull(data?['uname']);
    return AdapterOk<LoginState>(
      LoginState(isLoggedIn: isLogin, mid: mid, uname: isLogin ? uname : null),
    );
  }

  /// 收藏夹列表。匿名只能读到公开收藏夹。
  Future<AdapterResult<List<FavoriteFolder>>> fetchFavoriteFolders({
    required int upMid,
    CredentialRef credential = const CredentialRef(),
  }) async {
    final AdapterResult<Map<String, Object?>> body = await _getJson(
      bilibiliFavoriteFoldersUri(upMid),
      credential.headers,
    );
    if (body is AdapterFailure<Map<String, Object?>>) {
      return AdapterFailure<List<FavoriteFolder>>(body.error);
    }
    final Map<String, Object?> data =
        _asMap(_payload(body)) ?? const <String, Object?>{};
    final Object? list = data['list'];
    if (list is! List<Object?>) {
      return const AdapterFailure<List<FavoriteFolder>>(
        AdapterError(
          kind: AdapterErrorKind.parse,
          message: '收藏夹列表缺少 data.list',
        ),
      );
    }
    final List<FavoriteFolder> folders = <FavoriteFolder>[];
    for (final Object? node in list) {
      final Map<String, Object?>? map = _asMap(node);
      if (map == null) {
        continue;
      }
      final Object? id = map['id'];
      if (id == null) {
        continue;
      }
      folders.add(
        FavoriteFolder(
          id: id.toString(),
          title: _asStringOrNull(map['title']) ?? '',
          mediaCount: _asInt(map['media_count']) ?? 0,
        ),
      );
    }
    return AdapterOk<List<FavoriteFolder>>(folders);
  }

  /// 收藏明细，按页拉取；`has_more` 来自平台，直接映射到 [Page.hasMore]。
  Future<AdapterResult<Page<RawItem>>> fetchFavorites({
    required String folderId,
    FetchCursor cursor = const FetchCursor(),
    int limit = 20,
    CredentialRef credential = const CredentialRef(),
  }) async {
    final Uri uri = bilibiliFavoriteItemsUri(
      mediaId: folderId,
      page: cursor.page,
      pageSize: _clampPageSize(limit),
    );
    final AdapterResult<Map<String, Object?>> body = await _getJson(
      uri,
      credential.headers,
    );
    if (body is AdapterFailure<Map<String, Object?>>) {
      return AdapterFailure<Page<RawItem>>(body.error);
    }
    final Map<String, Object?> data =
        _asMap(_payload(body)) ?? const <String, Object?>{};
    final Object? medias = data['medias'];
    if (medias is! List<Object?>) {
      return const AdapterFailure<Page<RawItem>>(
        AdapterError(
          kind: AdapterErrorKind.parse,
          message: '收藏明细缺少 data.medias',
        ),
      );
    }
    final List<RawItem> items = <RawItem>[];
    for (final Object? node in medias) {
      final Map<String, Object?>? map = _asMap(node);
      if (map != null) {
        items.add(RawItem(source: RawItemSource.favorite, json: map));
      }
    }
    final Map<String, Object?>? info = _asMap(data['info']);
    return AdapterOk<Page<RawItem>>(
      Page<RawItem>(
        items: items,
        hasMore: data['has_more'] == true,
        page: cursor.page,
        total: _asInt(info?['media_count']),
      ),
    );
  }

  /// 点赞列表。用户没公开时平台返回 53013，这里分类成 [AdapterErrorKind.privacyHidden]。
  Future<AdapterResult<Page<RawItem>>> fetchLikes({
    required int mid,
    FetchCursor cursor = const FetchCursor(),
    int limit = 20,
    CredentialRef credential = const CredentialRef(),
  }) async {
    final Uri uri = bilibiliLikeListUri(
      mid: mid,
      page: cursor.page,
      pageSize: _clampPageSize(limit),
    );
    final AdapterResult<Map<String, Object?>> body = await _getJson(
      uri,
      credential.headers,
    );
    if (body is AdapterFailure<Map<String, Object?>>) {
      return AdapterFailure<Page<RawItem>>(body.error);
    }
    final Map<String, Object?> data =
        _asMap(_payload(body)) ?? const <String, Object?>{};
    final Object? list = data['list'];
    if (list is! List<Object?>) {
      return const AdapterFailure<Page<RawItem>>(
        AdapterError(kind: AdapterErrorKind.parse, message: '点赞列表缺少 data.list'),
      );
    }
    final List<RawItem> items = <RawItem>[];
    for (final Object? node in list) {
      final Map<String, Object?>? map = _asMap(node);
      if (map != null) {
        items.add(RawItem(source: RawItemSource.like, json: map));
      }
    }
    // 点赞接口没有 has_more：用「本页条数是否等于页大小」判断还有没有下一页。
    final bool hasMore = items.length >= _clampPageSize(limit);
    return AdapterOk<Page<RawItem>>(
      Page<RawItem>(
        items: items,
        hasMore: hasMore,
        page: cursor.page,
        total: _asInt(data['count']),
      ),
    );
  }

  /// 标准化：纯函数，见 [normalizeBilibiliItem]。
  ItemDraft normalize(RawItem raw, SourceContext ctx) =>
      normalizeBilibiliItem(raw, ctx);

  /// 跳转链接：`preferAppScheme` 为 true 时给 `bilibili://video/{bvid}`。
  String buildJumpUrl(ItemDraft draft, {bool preferAppScheme = false}) =>
      buildBilibiliJumpUrl(draft, preferAppScheme: preferAppScheme);

  /// 发请求并把平台 `code` 分类成 [AdapterError]。
  Future<AdapterResult<Map<String, Object?>>> _getJson(
    Uri uri,
    Map<String, String> headers,
  ) async {
    final TransportResponse response;
    try {
      response = await _transport.get(uri, headers: headers);
    } on TransportException catch (e) {
      return AdapterFailure<Map<String, Object?>>(
        AdapterError(
          kind: AdapterErrorKind.network,
          message: e.message,
          retryable: true,
        ),
      );
    } catch (e) {
      return AdapterFailure<Map<String, Object?>>(
        AdapterError(
          kind: AdapterErrorKind.network,
          message: '请求失败：$e',
          retryable: true,
        ),
      );
    }

    if (response.statusCode != 200) {
      return AdapterFailure<Map<String, Object?>>(
        AdapterError(
          kind: response.statusCode == 412
              ? AdapterErrorKind.riskControl
              : AdapterErrorKind.network,
          code: response.statusCode,
          message: 'HTTP ${response.statusCode}',
          retryable: response.statusCode >= 500,
        ),
      );
    }

    final Object? decoded = response.decodeJson();
    final Map<String, Object?>? body = _asMap(decoded);
    if (body == null) {
      return const AdapterFailure<Map<String, Object?>>(
        AdapterError(kind: AdapterErrorKind.parse, message: '响应不是 JSON 对象'),
      );
    }

    final int? code = _asInt(body['code']);
    if (code == null) {
      return const AdapterFailure<Map<String, Object?>>(
        AdapterError(kind: AdapterErrorKind.parse, message: '响应缺少 code 字段'),
      );
    }
    return switch (code) {
      bilibiliCodeOk => AdapterOk<Map<String, Object?>>(body),
      bilibiliCodeNotLoggedIn => AdapterFailure<Map<String, Object?>>(
        AdapterError(
          kind: AdapterErrorKind.notLoggedIn,
          code: code,
          message: '账号未登录',
        ),
      ),
      bilibiliCodePrivacyHidden => AdapterFailure<Map<String, Object?>>(
        AdapterError(
          kind: AdapterErrorKind.privacyHidden,
          code: code,
          message: '用户隐私设置未公开',
        ),
      ),
      bilibiliCodeRiskControl412 ||
      bilibiliCodeRiskControl509 => AdapterFailure<Map<String, Object?>>(
        AdapterError(
          kind: AdapterErrorKind.riskControl,
          code: code,
          message: '命中风控，不要重试',
        ),
      ),
      _ => AdapterFailure<Map<String, Object?>>(
        AdapterError(
          kind: AdapterErrorKind.unknown,
          code: code,
          message: '平台返回 code=$code',
        ),
      ),
    };
  }

  Object? _payload(AdapterResult<Map<String, Object?>> body) =>
      body is AdapterOk<Map<String, Object?>> ? body.value['data'] : null;

  int _clampPageSize(int limit) {
    if (limit < 1) {
      return 1;
    }
    return limit > 20 ? 20 : limit;
  }
}

Map<String, Object?>? _asMap(Object? value) =>
    value is Map<String, Object?> ? value : null;

String? _asStringOrNull(Object? value) {
  final String text = value?.toString().trim() ?? '';
  return text.isEmpty ? null : text;
}

int? _asInt(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return int.tryParse(value?.toString() ?? '');
}
