/// 小黑盒只读适配器 v0.1。
///
/// 依据 `arch/adapter-contract.json` 的 xiaoheihe 能力块、`poc/records/05-xiaoheihe.md`
/// （hkey 自检 S30IS57、公开资料 status=ok、信息流 show_captcha）与 #11 登录态实测
/// （`poc/evidence/11-xiaoheihe.log`）：
/// - 登录态：Cookie（含 heybox_id）只从调用方注入，不落盘、不打印；判定口径按
///   poc 第一节——带 Cookie 调 profile?userid=本人 heybox_id，看返回 userid 是否一致
///   （匿名读公开资料也返回 ok，不能作为登录依据）；
/// - hkey 签名：纯函数（[XiaoheiheHkey] 简写见 xiaoheihe_hkey.dart），固定输入自检
///   S30IS57；
/// - 收藏/点赞列表：接口未定位（猜测路径 404，#11 实测），[fetchFavorites] 与
///   [fetchLikes] 返回明确的不支持结果（带证据路径），不发请求；
/// - 风控：status=show_captcha 人机验证按 POC 观察分类为 rateLimited，不做绕过；
///   status=login 分类为 notLoggedIn；
/// - 跳转链接：`heybox://link/{linkid}` + 网页回退（scheme 未验证，arch jump.note）。
///
/// 所有方法返回 [AdapterResult]，业务失败不抛异常；网络层异常在内部映射为
/// `AdapterErrorKind.network`。
library;

import 'xiaoheihe_credentials.dart';
import 'xiaoheihe_hkey.dart';
import 'xiaoheihe_models.dart';
import 'xiaoheihe_result.dart';
import 'xiaoheihe_transport.dart';

/// 小黑盒只读适配器。
class XiaoheiheAdapter {
  /// 创建适配器。
  ///
  /// [transport] 可注入假实现用于测试；[credentials] 每次调用时取最新凭证；
  /// [clock] 与 [nonceFactory] 便于测试固定时间与随机串。
  factory XiaoheiheAdapter({
    required XhhTransport transport,
    required Future<XhhCredentials?> Function() credentials,
    DateTime Function()? clock,
    String Function()? nonceFactory,
  }) {
    return XiaoheiheAdapter._(
      transport,
      credentials,
      clock ?? DateTime.now,
      nonceFactory ?? _defaultNonce,
    );
  }

  XiaoheiheAdapter._(
    this._transport,
    this._credentials,
    this._clock,
    this._nonceFactory,
  );

  final XhhTransport _transport;
  final Future<XhhCredentials?> Function() _credentials;
  final DateTime Function() _clock;
  final String Function() _nonceFactory;

  /// 平台标识。
  String get platform => 'xiaoheihe';

  /// 限流参数（与 arch 契约一致；单批 100 来自扩展实现 D4-A 级，间隔为建议值，未实测）。
  RateLimitPolicy get rateLimit => const RateLimitPolicy(
    batchSize: 100,
    intervalMs: 2000,
    maxRetries: 2,
    backoff: '指数退避，遇到 show_captcha 停止该来源当天同步',
    source:
        'research/平台可行性与风险对照表-v0.1.md 第 8 节 D4：'
        '扩展实现单次最多 100 条（A）；间隔取统一建议值',
    verified: false,
  );

  /// hkey 签名（转发纯函数，便于测试注入点统一）。
  String hkey(String pathname, int ts, String nonce) =>
      xiaoheiheHkey(pathname, ts, nonce);

  /// 构造带签名的请求 URL（与 POC signedUrl 参数拼装一致）。
  Uri signedUri(String pathWithQuery) {
    final String path = pathWithQuery.split('?').first;
    final int ts = _clock().millisecondsSinceEpoch ~/ 1000;
    final String nonce = _nonceFactory();
    final String sign = xiaoheiheHkey(path, ts, nonce);
    final Map<String, String> query = <String, String>{
      ...Uri.splitQueryString(
        pathWithQuery.contains('?')
            ? pathWithQuery.substring(pathWithQuery.indexOf('?') + 1)
            : '',
      ),
      ...kXhhCommonParams,
      'hkey': sign,
      '_time': '$ts',
      'nonce': nonce,
    };
    return Uri.https('api.xiaoheihe.cn', path, query);
  }

  /// 登录态检查（poc 第一节实测口径）。
  ///
  /// 判定：带 Cookie 调 `profile?userid={本人 heybox_id}`，返回 `status=ok` 且
  /// `result.account_detail.userid` 与本人 heybox_id 一致才算已登录。
  /// 匿名读公开资料也返回 ok（不带 Cookie 时公开用户也能读），不能作为登录依据。
  /// 缺 heybox_id 或 Cookie 时直接返回未登录结果，不发请求。
  Future<AdapterResult<LoginState>> checkLogin() async {
    final XhhCredentials? credentials = await _credentials();
    if (credentials == null || !credentials.isUsable) {
      return const AdapterResult<LoginState>.ok(LoginState(loggedIn: false));
    }
    final String ownId = credentials.heyboxId;
    final AdapterResult<XhhResponse> response = await _get(
      signedUri('/bbs/app/profile/user/profile?userid=$ownId'),
    );
    if (response.isFailure) {
      return AdapterResult<LoginState>.fail(response.error!);
    }
    return _classify<LoginState>(
      response.value!,
      onOk: (Map<String, Object?> json) {
        final Map<String, Object?>? result = _asMap(json['result']);
        final Map<String, Object?>? detail = _asMap(result?['account_detail']);
        final Object? userid = detail?['userid'];
        final bool loggedIn = userid != null && userid.toString() == ownId;
        return LoginState(
          loggedIn: loggedIn,
          accountMasked: loggedIn ? _mask(ownId) : null,
        );
      },
    );
  }

  /// 拉公开用户资料（profile 接口，匿名可读）。
  Future<AdapterResult<XhhProfile>> fetchProfile({required int userid}) async {
    final AdapterResult<XhhResponse> response = await _get(
      signedUri('/bbs/app/profile/user/profile?userid=$userid'),
    );
    if (response.isFailure) {
      return AdapterResult<XhhProfile>.fail(response.error!);
    }
    return _classify<XhhProfile>(
      response.value!,
      onOk: (Map<String, Object?> json) {
        final Map<String, Object?>? result = _asMap(json['result']);
        final Map<String, Object?>? detail = _asMap(result?['account_detail']);
        final Object? uid = detail?['userid'];
        if (detail == null || uid == null) {
          throw const FormatException(
            'profile 缺少 result.account_detail.userid',
          );
        }
        return XhhProfile(
          username: _asString(detail['username']) ?? '',
          userid: int.tryParse('$uid') ?? 0,
          ipLocation: _asString(detail['ip_location']),
          signature: _asString(detail['signature']),
        );
      },
    );
  }

  /// 拉公开用户最近动态（moments，游标分页 lastval）。
  ///
  /// 测试账号动态为空、条目级结构未在登录态实测（见 README 能力边界）；
  /// 本方法按契约 normalize 段解析 title/create_at/linkid/share_url，
  /// 字段缺失的条目跳过，不伪装成功。
  Future<AdapterResult<Page<XhhMoment>>> fetchMoments({
    required int userid,
    String lastval = '',
  }) async {
    final String query = 'list_type=moment&userid=$userid&dw=&lastval=$lastval';
    final AdapterResult<XhhResponse> response = await _get(
      signedUri('/bbs/app/profile/events?$query'),
    );
    if (response.isFailure) {
      return AdapterResult<Page<XhhMoment>>.fail(response.error!);
    }
    return _classify<Page<XhhMoment>>(
      response.value!,
      onOk: (Map<String, Object?> json) {
        final Map<String, Object?>? result = _asMap(json['result']);
        final List<Object?> moments =
            (result?['moments'] as List<Object?>?) ?? <Object?>[];
        final List<XhhMoment> items = <XhhMoment>[];
        for (final Object? node in moments) {
          final Map<String, Object?>? m = _asMap(node);
          if (m == null) {
            continue;
          }
          final String? linkId = _asString(m['linkid']);
          if (linkId == null || linkId.isEmpty) {
            continue; // 缺主键的条目跳过，不造数据
          }
          items.add(
            XhhMoment(
              linkId: linkId,
              title: _asString(m['title']) ?? '',
              createAt: _parseCreateAt(m['create_at']),
              shareUrl: _asString(m['share_url']),
              contentType: _asString(m['content_type']),
            ),
          );
        }
        final String cursor = _asString(result?['lastval']) ?? '';
        return Page<XhhMoment>(
          items: items,
          cursor: cursor,
          hasMore: cursor.isNotEmpty,
        );
      },
    );
  }

  /// 收藏列表：接口未定位（#11 实测猜测路径 404），返回明确的不支持结果，不发请求。
  Future<AdapterResult<Page<XhhMoment>>> fetchFavorites() async {
    return const AdapterResult<Page<XhhMoment>>.fail(
      AdapterError(
        kind: AdapterErrorKind.unsupported,
        code: 'favorites_not_available',
        message:
            '小黑盒收藏列表接口未定位：#11 实测猜测路径 /bbs/app/link/user/favour '
            '返回 404（带 hkey），真实接口需登录后抓包确认；按实测结论标不支持，不发请求',
        evidence: 'poc/records/05-xiaoheihe.md 第三节与第九节；poc/evidence/11-xiaoheihe.log（fav-like-lists 步）',
      ),
    );
  }

  /// 点赞列表：接口未定位（小黑盒把赞叫 award，Web 包未暴露路径），不支持，不发请求。
  Future<AdapterResult<Page<XhhMoment>>> fetchLikes() async {
    return const AdapterResult<Page<XhhMoment>>.fail(
      AdapterError(
        kind: AdapterErrorKind.unsupported,
        code: 'likes_not_available',
        message:
            '小黑盒点赞列表接口未定位：平台把「赞」叫 award，'
            '猜测路径 /bbs/app/link/award 实测 404（poc 第五节），接口需登录后抓包确认；'
            '按实测结论标不支持，不做推断实现',
        evidence:
            'poc/records/05-xiaoheihe.md 第五节；poc/evidence/11-xiaoheihe.log',
      ),
    );
  }

  /// 跳转链接：应用 `heybox://link/{linkid}`（scheme 未验证，arch jump.note）；
  /// 网页回退 `https://www.xiaoheihe.cn/app/bbs/link/{linkid}`。
  String buildJumpUrl(String linkId, {bool preferAppScheme = false}) {
    final String web = 'https://www.xiaoheihe.cn/app/bbs/link/$linkId';
    if (!preferAppScheme) {
      return web;
    }
    return 'heybox://link/$linkId';
  }

  Future<AdapterResult<XhhResponse>> _get(Uri uri) async {
    final XhhCredentials? credentials = await _credentials();
    final String? cookie = credentials?.cookie;
    try {
      return AdapterResult<XhhResponse>.ok(
        await _transport.get(uri, cookie: cookie),
      );
    } on XhhTransportException catch (e) {
      return AdapterResult<XhhResponse>.fail(
        AdapterError(
          kind: AdapterErrorKind.network,
          code: 'network',
          message: e.message,
        ),
      );
    }
  }

  /// 平台状态码分类（POC 观察口径：ok / login / show_captcha / failed）。
  AdapterResult<T> _classify<T>(
    XhhResponse response, {
    required T Function(Map<String, Object?> json) onOk,
  }) {
    final int status = response.statusCode;
    if (status == 301 || status == 302) {
      return AdapterResult<T>.fail(
        AdapterError(
          kind: AdapterErrorKind.rateLimited,
          code: '$status',
          message: '被重定向（疑似风控），location=${response.location}',
        ),
      );
    }
    if (status == 404) {
      return AdapterResult<T>.fail(
        AdapterError(
          kind: AdapterErrorKind.unsupported,
          code: '404',
          message: '接口路径不存在（404）',
        ),
      );
    }
    if (status >= 500) {
      return AdapterResult<T>.fail(
        AdapterError(
          kind: AdapterErrorKind.network,
          code: '$status',
          message: '服务端错误（$status），可稍后重试',
        ),
      );
    }
    if (status != 200) {
      return AdapterResult<T>.fail(
        AdapterError(
          kind: AdapterErrorKind.apiError,
          code: '$status',
          message: '接口返回 HTTP $status',
        ),
      );
    }
    final Map<String, Object?>? json = response.decodeJson();
    if (json == null) {
      return AdapterResult<T>.fail(
        const AdapterError(
          kind: AdapterErrorKind.parse,
          code: 'invalid_json',
          message: '响应不是合法 JSON',
        ),
      );
    }
    final String apiStatus = _asString(json['status']) ?? '';
    return switch (apiStatus) {
      'ok' => _runOnOk(onOk, json),
      'login' => AdapterResult<T>.fail(
        const AdapterError(
          kind: AdapterErrorKind.notLoggedIn,
          code: 'login',
          message: '请登录后使用该功能（status=login）',
        ),
      ),
      'show_captcha' => AdapterResult<T>.fail(
        const AdapterError(
          kind: AdapterErrorKind.rateLimited,
          code: 'show_captcha',
          message:
              '触发人机验证（show_captcha）；按 POC 观察不做绕过，'
              '该来源停止同步（建议当天不再重试）',
        ),
      ),
      '' => AdapterResult<T>.fail(
        const AdapterError(
          kind: AdapterErrorKind.parse,
          code: 'missing_status',
          message: '响应缺少 status 字段',
        ),
      ),
      _ => AdapterResult<T>.fail(
        AdapterError(
          kind: AdapterErrorKind.apiError,
          code: apiStatus,
          message: _asString(json['msg']) ?? '平台返回 status=$apiStatus',
        ),
      ),
    };
  }

  AdapterResult<T> _runOnOk<T>(
    T Function(Map<String, Object?> json) onOk,
    Map<String, Object?> json,
  ) {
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

  DateTime? _parseCreateAt(Object? value) {
    if (value == null) {
      return null;
    }
    // 契约口径：create_at 为秒级时间戳（moments 条目结构未实测，按契约假设实现，
    // 毫秒值会明显大于 1e12，此处兼容处理并保持秒级为主）。
    if (value is num) {
      final int v = value.toInt();
      if (v > 100000000000) {
        return DateTime.fromMillisecondsSinceEpoch(v);
      }
      return DateTime.fromMillisecondsSinceEpoch(v * 1000);
    }
    final int? parsed = int.tryParse('$value');
    if (parsed != null) {
      if (parsed > 100000000000) {
        return DateTime.fromMillisecondsSinceEpoch(parsed);
      }
      return DateTime.fromMillisecondsSinceEpoch(parsed * 1000);
    }
    return null;
  }

  static String _defaultNonce() {
    // 32 位大写 hex 随机串；Dart 侧用时间与微秒组合（测试注入固定值）。
    final int micros = DateTime.now().microsecondsSinceEpoch;
    return micros
        .toRadixString(16)
        .toUpperCase()
        .padLeft(32, '0')
        .substring(0, 32);
  }

  static String _mask(String value) {
    var hash = 2166136261;
    for (final int unit in value.codeUnits) {
      hash ^= unit;
      hash = (hash * 16777619) & 0xffffffff;
    }
    return '已脱敏·${hash.toRadixString(16).padLeft(8, '0').substring(0, 6)}';
  }

  static Map<String, Object?>? _asMap(Object? value) {
    if (value is Map<String, Object?>) {
      return value;
    }
    if (value is Map) {
      return value.map(
        (Object? k, Object? v) => MapEntry<String, Object?>('$k', v),
      );
    }
    return null;
  }

  static String? _asString(Object? value) {
    if (value == null) {
      return null;
    }
    return value is String ? value : '$value';
  }
}
