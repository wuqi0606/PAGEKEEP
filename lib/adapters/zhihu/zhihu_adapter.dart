/// 知乎只读适配器 v0.1。
///
/// 依据 `arch/adapter-contract.json` 的 zhihu 能力块与 `poc/records/02-zhihu.md`：
/// - 登录态：Cookie（z_c0 等），只从调用方注入，不落盘、不打印；
/// - 读：收藏夹列表 `/api/v4/members/{token}/favlists`、收藏条目
///   `/api/v4/collections/{id}/items`，均为分页；
/// - 标准化：统一映射为 `core` 的 [Item]；
/// - 点赞列表：POC 未找到可用接口，[fetchLikes] 返回 `unsupported` 并带原因，不硬写；
/// - 写操作：只读适配器不实现，[write] 返回 `unsupported`。
///
/// 所有方法返回 [AdapterResult]，业务失败不抛异常；网络层异常在内部映射为
/// `AdapterErrorKind.network`。
library;

import 'dart:convert';

import '../../core/models/item.dart';
import '../../core/models/write_job.dart';
import 'zhihu_credentials.dart';
import 'zhihu_models.dart';
import 'zhihu_result.dart';
import 'zhihu_transport.dart';

/// 适配器单条写操作的请求（只读适配器不使用，保留签名以对齐契约）。
class ZhihuWriteRequest {
  /// 创建写请求。
  const ZhihuWriteRequest({required this.itemId, required this.action});

  /// 条目主键。
  final String itemId;

  /// 动作。
  final WriteAction action;
}

/// 写操作结果（只读适配器永远返回 unsupported，保留签名）。
class WriteResult {
  /// 创建写结果。
  const WriteResult({required this.attempted});

  /// 是否真的发起了写请求（只读适配器恒为 false）。
  final bool attempted;
}

/// 知乎只读适配器。
class ZhihuAdapter {
  /// 创建适配器。
  ///
  /// [transport] 可注入假实现用于测试；[credentials] 每次调用时取最新凭证；
  /// [batchIdFactory] 与 [clock] 便于测试固定批次号与时间。
  factory ZhihuAdapter({
    required ZhihuTransport transport,
    required Future<ZhihuCredentials?> Function() credentials,
    String Function()? batchIdFactory,
    DateTime Function()? clock,
  }) {
    return ZhihuAdapter._(
      transport,
      credentials,
      batchIdFactory ?? _defaultBatchId,
      clock ?? DateTime.now,
    );
  }

  ZhihuAdapter._(
    this._transport,
    this._credentials,
    this._batchIdFactory,
    this._clock,
  );

  final ZhihuTransport _transport;
  final Future<ZhihuCredentials?> Function() _credentials;
  final String Function() _batchIdFactory;
  final DateTime Function() _clock;

  static const String _base = 'https://www.zhihu.com';

  /// 平台标识。
  String get platform => 'zhihu';

  /// 限流参数（与 arch 契约一致；知乎无公开阈值，未实测）。
  RateLimitPolicy get rateLimit => const RateLimitPolicy(
    batchSize: 200,
    intervalMs: 2000,
    maxRetries: 2,
    source: 'research/平台可行性与风险对照表-v0.1.md 第 8 节 D4 建议值（公开无阈值，未实测）',
    verified: false,
  );

  /// 登录态检查：`GET /api/v4/me`。
  Future<AdapterResult<LoginState>> checkLogin() async {
    final AdapterResult<ZhihuResponse> response = await _get(
      Uri.parse('$_base/api/v4/me'),
    );
    if (response.isFailure) {
      return AdapterResult<LoginState>.fail(response.error!);
    }
    return _classify<LoginState>(
      response.value!,
      onOk: (Map<String, Object?> json) {
        final String? token = _asString(json['url_token']);
        return LoginState(
          loggedIn: token != null && token.isNotEmpty,
          accountMasked: token == null ? null : _mask(token),
        );
      },
      notLoggedInMessage: '未登录或登录态已过期（/api/v4/me 返回 401）',
    );
  }

  /// 拉收藏夹列表（分页）。
  Future<AdapterResult<Page<ZhihuFolder>>> fetchFavorites({
    int offset = 0,
    int limit = 20,
  }) async {
    final AdapterResult<String> token = await _accountToken();
    if (token.isFailure) {
      return AdapterResult<Page<ZhihuFolder>>.fail(token.error!);
    }
    final AdapterResult<ZhihuResponse> response = await _get(
      Uri.parse(
        '$_base/api/v4/members/${token.value}/favlists'
        '?offset=$offset&limit=$limit',
      ),
    );
    if (response.isFailure) {
      return AdapterResult<Page<ZhihuFolder>>.fail(response.error!);
    }
    return _classify<Page<ZhihuFolder>>(
      response.value!,
      onOk: (Map<String, Object?> json) {
        final Map<String, Object?> paging =
            _asMap(json['paging']) ?? <String, Object?>{};
        final List<ZhihuFolder> folders = _asList(json['data'])
            .whereType<Map<String, Object?>>()
            .map(
              (Map<String, Object?> f) => ZhihuFolder(
                id: _asString(f['id']) ?? '',
                title: _asString(f['title']) ?? '',
                isPublic: f['is_public'] == true,
              ),
            )
            .where((ZhihuFolder f) => f.id.isNotEmpty)
            .toList();
        return Page<ZhihuFolder>(
          items: folders,
          offset: offset,
          limit: limit,
          total: _asInt(paging['totals']) ?? -1,
          hasMore: paging['is_end'] != true,
        );
      },
      notLoggedInMessage: '未登录或登录态已过期（favlists 返回 401）',
    );
  }

  /// 拉某个收藏夹的条目（分页），并标准化为 [Item]。
  Future<AdapterResult<Page<Item>>> fetchFavoriteItems(
    String folderId, {
    int offset = 0,
    int limit = 20,
    String? folderName,
  }) async {
    if (folderId.isEmpty) {
      return const AdapterResult<Page<Item>>.fail(
        AdapterError(
          kind: AdapterErrorKind.parse,
          code: 'invalid_folder_id',
          message: '收藏夹 ID 不能为空',
        ),
      );
    }
    final AdapterResult<ZhihuResponse> response = await _get(
      Uri.parse(
        '$_base/api/v4/collections/$folderId/items'
        '?offset=$offset&limit=$limit',
      ),
    );
    if (response.isFailure) {
      return AdapterResult<Page<Item>>.fail(response.error!);
    }
    return _classify<Page<Item>>(
      response.value!,
      onOk: (Map<String, Object?> json) {
        final Map<String, Object?> paging =
            _asMap(json['paging']) ?? <String, Object?>{};
        final String batchId = _batchIdFactory();
        final List<Item> items = _asList(json['data'])
            .whereType<Map<String, Object?>>()
            .map(
              (Map<String, Object?> raw) => normalize(
                raw,
                folderId: folderId,
                folderName: folderName,
                importBatchId: batchId,
              ),
            )
            .toList();
        return Page<Item>(
          items: items,
          offset: offset,
          limit: limit,
          total: _asInt(paging['totals']) ?? -1,
          hasMore: paging['is_end'] != true,
        );
      },
      notLoggedInMessage: '未登录或登录态已过期（collections/items 返回 401）',
    );
  }

  /// 点赞（赞同）列表：POC 未找到可用接口，按结论返回未实现，不硬写。
  Future<AdapterResult<Page<Item>>> fetchLikes({
    int offset = 0,
    int limit = 20,
  }) async {
    return const AdapterResult<Page<Item>>.fail(
      AdapterError(
        kind: AdapterErrorKind.unsupported,
        code: 'likes_not_available',
        message: '知乎「我赞同过的内容」未找到可用接口；按 POC 结论标未实现，不做推断实现',
        evidence: 'poc/records/02-zhihu.md 第三节；poc/evidence/11-zhihu.log',
      ),
    );
  }

  /// 写操作：只读适配器 v0.1 不实现。
  Future<AdapterResult<WriteResult>> write(ZhihuWriteRequest request) async {
    return const AdapterResult<WriteResult>.fail(
      AdapterError(
        kind: AdapterErrorKind.unsupported,
        code: 'write_not_implemented',
        message: '只读适配器不实现写操作；知乎写接口在 #11 只验证到 404/422，未确认成功路径',
        evidence: 'poc/records/02-zhihu.md 第八节',
      ),
    );
  }

  /// 跳转链接：知乎端内 scheme 未验证，统一用规范化后的网页链接。
  String buildJumpUrl(Item item) => item.url;

  /// 把一条「收藏条目」原始 JSON 标准化为 [Item]。
  ///
  /// 结构依据真实响应：`data[i] = {content: {...}, created: '2025-12-24T18:39:37+08:00'}`，
  /// 其中 `created` 是收藏时间（ISO 8601），`content.created_time` 是内容发布时间（epoch 秒）。
  Item normalize(
    Map<String, Object?> raw, {
    required String importBatchId,
    String? folderId,
    String? folderName,
  }) {
    final Map<String, Object?> content = _asMap(raw['content']) ?? raw;
    final String nativeId =
        _asString(content['id']) ??
        _asString(_asMap(content['question'])?['id']) ??
        '';
    if (nativeId.isEmpty) {
      throw const FormatException('收藏条目缺少 content.id');
    }
    final String type = _asString(content['type']) ?? 'answer';
    final String? questionTitle = _asString(
      _asMap(content['question'])?['title'],
    );
    final String? excerpt = _asString(content['excerpt']);
    final String title =
        (type == 'article' ? _asString(content['title']) : questionTitle) ??
        _asString(content['title']) ??
        excerpt ??
        '（无标题）';
    final String? rawUrl = _asString(content['url']);
    if (rawUrl == null || rawUrl.isEmpty) {
      throw const FormatException('收藏条目缺少 content.url');
    }
    final DateTime? collectedAt = _parseCollectedAt(raw);
    final String? thumbnail = _asString(content['thumbnail']);
    final Map<String, Object?>? author = _asMap(content['author']);
    final int? createdTime = _asInt(content['created_time']);
    return Item(
      id: 'zhihu:$nativeId:favorite',
      contentKey: 'zhihu:$nativeId',
      sourceType: SourceType.favorite,
      platform: Platform.zhihu,
      nativeId: nativeId,
      title: title,
      summary: excerpt,
      url: normalizeZhihuUrl(rawUrl),
      jumpUrl: normalizeZhihuUrl(rawUrl),
      coverUrl: thumbnail != null && thumbnail.isNotEmpty ? thumbnail : null,
      authorName: _asString(author?['name']),
      authorUrl: _authorUrl(author),
      collectedAt: collectedAt,
      timeConfidence: collectedAt == null
          ? (createdTime == null
                ? TimeConfidence.unknown
                : TimeConfidence.approx)
          : TimeConfidence.exact,
      sourceFolderId: folderId,
      sourceFolderName: folderName,
      tags: const <String>[],
      note: null,
      status: content['is_deleted'] == true
          ? ItemStatus.gone
          : ItemStatus.available,
      favoriteState: StateValue.on,
      likeState: StateValue.unknown,
      importedAt: _clock(),
      lastSeenAt: _clock(),
      importBatchId: importBatchId,
      extra: <String, Object?>{
        'type': type,
        'answer_type': content['answer_type'],
        'voteup_count': content['voteup_count'],
        'comment_count': content['comment_count'],
        'created_time': createdTime,
      },
    );
  }

  /// 规范化知乎链接：api 域名换 www、`/questions/` 换 `/question/`、去 utm 与 fragment。
  static String normalizeZhihuUrl(String raw) {
    final Uri? uri = Uri.tryParse(raw.trim());
    if (uri == null || !uri.hasScheme) {
      return raw.trim();
    }
    String host = uri.host.toLowerCase();
    if (host == 'api.zhihu.com') {
      host = 'www.zhihu.com';
    }
    String path = uri.path.replaceFirst('/questions/', '/question/');
    if (path.isEmpty) {
      path = '/';
    }
    final Map<String, String> kept = <String, String>{
      for (final MapEntry<String, String> entry in uri.queryParameters.entries)
        if (!entry.key.startsWith('utm_')) entry.key: entry.value,
    };
    final String query = kept.isEmpty
        ? ''
        : '?${kept.entries.map((MapEntry<String, String> e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}').join('&')}';
    return '${uri.scheme}://$host$path$query';
  }

  Future<AdapterResult<String>> _accountToken() async {
    final AdapterResult<ZhihuResponse> response = await _get(
      Uri.parse('$_base/api/v4/me'),
    );
    if (response.isFailure) {
      return AdapterResult<String>.fail(response.error!);
    }
    return _classify<String>(
      response.value!,
      onOk: (Map<String, Object?> json) {
        final String? token = _asString(json['url_token']);
        if (token == null || token.isEmpty) {
          throw const FormatException('/me 未返回 url_token');
        }
        return token;
      },
      notLoggedInMessage: '未登录或登录态已过期（/api/v4/me 返回 401）',
    );
  }

  Future<AdapterResult<ZhihuResponse>> _get(Uri uri) async {
    final ZhihuCredentials? credentials = await _credentials();
    if (credentials == null || !credentials.isUsable) {
      return const AdapterResult<ZhihuResponse>.fail(
        AdapterError(
          kind: AdapterErrorKind.notLoggedIn,
          code: 'missing_credential',
          message: '缺少 z_c0 凭证；请先在「导入与同步」里完成知乎登录',
        ),
      );
    }
    try {
      return AdapterResult<ZhihuResponse>.ok(
        await _transport.get(uri, cookie: credentials.cookie),
      );
    } on ZhihuTransportException catch (e) {
      return AdapterResult<ZhihuResponse>.fail(
        AdapterError(
          kind: AdapterErrorKind.network,
          code: 'network',
          message: e.message,
        ),
      );
    }
  }

  AdapterResult<T> _classify<T>(
    ZhihuResponse response, {
    required T Function(Map<String, Object?> json) onOk,
    required String notLoggedInMessage,
  }) {
    final int status = response.statusCode;
    final String location = response.location;
    if (status == 401) {
      return AdapterResult<T>.fail(
        AdapterError(
          kind: AdapterErrorKind.notLoggedIn,
          code: '401',
          message: notLoggedInMessage,
        ),
      );
    }
    if (status == 403) {
      final bool challenge =
          response.contentType.contains('html') ||
          response.body.contains('zse-ck');
      return AdapterResult<T>.fail(
        AdapterError(
          kind: challenge
              ? AdapterErrorKind.rateLimited
              : AdapterErrorKind.apiError,
          code: '403',
          message: challenge
              ? '触发知乎风控（403 + zse-ck 挑战页），请稍后再试或手动打开知乎完成验证'
              : '知乎拒绝访问（403）',
        ),
      );
    }
    if (status == 302 || status == 301) {
      final bool toLogin =
          location.contains('/login') ||
          location.contains('/signin') ||
          location.contains('passport');
      return AdapterResult<T>.fail(
        AdapterError(
          kind: toLogin
              ? AdapterErrorKind.notLoggedIn
              : AdapterErrorKind.rateLimited,
          code: '$status',
          message: toLogin ? '登录态已失效（被重定向到登录页）' : '被知乎重定向（疑似风控），请稍后再试',
        ),
      );
    }
    if (status >= 500) {
      return AdapterResult<T>.fail(
        AdapterError(
          kind: AdapterErrorKind.network,
          code: '$status',
          message: '知乎服务端错误（$status），可稍后重试',
        ),
      );
    }
    if (status != 200) {
      return AdapterResult<T>.fail(
        AdapterError(
          kind: AdapterErrorKind.apiError,
          code: '$status',
          message: '知乎接口返回非 200（$status）',
        ),
      );
    }
    final Map<String, Object?>? json = _decode(response.body);
    if (json == null) {
      return const AdapterResult<Never>.fail(
        AdapterError(
          kind: AdapterErrorKind.parse,
          code: 'invalid_json',
          message: '响应不是合法 JSON',
        ),
      );
    }
    final Map<String, Object?>? error = _asMap(json['error']);
    if (error != null) {
      final String code = _asString(error['code']) ?? 'unknown';
      final String message = _asString(error['message']) ?? '知乎接口返回错误';
      return AdapterResult<T>.fail(
        AdapterError(
          kind: AdapterErrorKind.apiError,
          code: code,
          message: message,
        ),
      );
    }
    try {
      return AdapterResult<T>.ok(onOk(json));
    } on Object catch (e) {
      return AdapterResult<T>.fail(
        AdapterError(
          kind: AdapterErrorKind.parse,
          code: 'parse_error',
          message: '响应结构不符合预期：${e.toString().split('\n').first}',
        ),
      );
    }
  }

  DateTime? _parseCollectedAt(Map<String, Object?> raw) {
    final String? iso = _asString(raw['created']);
    if (iso != null && iso.isNotEmpty) {
      return DateTime.tryParse(iso)?.toLocal();
    }
    final int? epochSeconds = _asInt(raw['created_time']);
    if (epochSeconds != null && epochSeconds > 0) {
      return DateTime.fromMillisecondsSinceEpoch(epochSeconds * 1000).toLocal();
    }
    return null;
  }

  String? _authorUrl(Map<String, Object?>? author) {
    final String? token = _asString(author?['url_token']);
    if (token == null || token.isEmpty) {
      return null;
    }
    return 'https://www.zhihu.com/people/$token';
  }

  static String _defaultBatchId() =>
      'zhihu-${DateTime.now().millisecondsSinceEpoch}';

  static String _mask(String value) {
    var hash = 2166136261;
    for (final int unit in value.codeUnits) {
      hash ^= unit;
      hash = (hash * 16777619) & 0xffffffff;
    }
    return '已脱敏·${hash.toRadixString(16).padLeft(8, '0').substring(0, 6)}';
  }

  static Map<String, Object?>? _decode(String body) {
    try {
      return _asMap(jsonDecode(body));
    } on FormatException {
      return null;
    }
  }

  static Map<String, Object?>? _asMap(Object? value) {
    if (value is Map<String, Object?>) {
      return value;
    }
    if (value is Map<Object?, Object?>) {
      return value.map(
        (Object? k, Object? v) => MapEntry<String, Object?>('$k', v),
      );
    }
    return null;
  }

  static List<Object?> _asList(Object? value) {
    if (value is List<Object?>) {
      return value;
    }
    return const <Object?>[];
  }

  static String? _asString(Object? value) {
    if (value == null) {
      return null;
    }
    return value is String ? value : '$value';
  }

  static int? _asInt(Object? value) {
    if (value is int) {
      return value;
    }
    if (value is String) {
      return int.tryParse(value);
    }
    if (value is double) {
      return value.toInt();
    }
    return null;
  }
}
