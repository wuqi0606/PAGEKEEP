/// 贴吧只读适配器 v0.1。
///
/// 依据 `arch/adapter-contract.json` 的 tieba 能力块、`poc/records/03-tieba.md`
/// （含第八节登录态实测）与 #11 的登录态证据（`poc/evidence/11-tieba.log`）：
/// - 登录态：Cookie（BDUSS、STOKEN）只从调用方注入，不落盘、不打印；判定接口
///   `/mo/q/newmoindex`，按实测口径**只看 `data.uid`**——「下发了 tbs」不代表已登录
///   （匿名请求也下发 tbs，见 poc 第三节实测）；
/// - 「我喜欢的吧」：`GET /f/like/mylike?pn=`，网页是 GBK 编码，必须按 GBK 解码；
///   按 `tl_list`/`j_forum_list` 标记区分登录墙与正常列表（登录墙按未登录分类，
///   不当作空列表）；
/// - 收藏的帖子：POC 第八节实测带 Cookie 仍 302 到 tb/error.html，老入口已死，
///   [fetchFavorites] 返回明确的不支持结果（带证据路径），不发请求；
/// - 点赞列表：平台没有个人维度的点赞列表（赞按楼计数），[fetchLikes] 返回不支持；
/// - 跳转链接：`tieba://thread?tid={tid}` + 网页回退（scheme 未验证，标注见 README）。
///
/// 所有方法返回 [AdapterResult]，业务失败不抛异常；网络层异常在内部映射为
/// `AdapterErrorKind.network`。
library;

import 'dart:convert';

import 'tieba_credentials.dart';
import 'tieba_gbk_decoder.dart';
import 'tieba_models.dart';
import 'tieba_result.dart';
import 'tieba_transport.dart';

/// 贴吧只读适配器。
class TiebaAdapter {
  /// 创建适配器。
  ///
  /// [transport] 可注入假实现用于测试；[credentials] 每次调用时取最新凭证；
  /// [gbkDecoder] 可注入假解码器（生产用 [kTiebaGbkDecoder]）；
  /// [clock] 便于测试固定时间。
  factory TiebaAdapter({
    required TiebaTransport transport,
    required Future<TiebaCredentials?> Function() credentials,
    String Function(List<int> bytes)? gbkDecoder,
  }) {
    return TiebaAdapter._(
      transport,
      credentials,
      gbkDecoder ?? kTiebaGbkDecoder.decode,
    );
  }

  TiebaAdapter._(this._transport, this._credentials, this._gbkDecoder);

  final TiebaTransport _transport;
  final Future<TiebaCredentials?> Function() _credentials;
  final String Function(List<int> bytes) _gbkDecoder;

  static const String _base = 'https://tieba.baidu.com';

  /// 平台标识。
  String get platform => 'tieba';

  /// 限流参数（与 arch 契约一致；贴吧无公开阈值，来自研究建议值，未实测）。
  RateLimitPolicy get rateLimit => const RateLimitPolicy(
    batchSize: 200,
    intervalMs: 2000,
    maxRetries: 2,
    source: 'research/平台可行性与风险对照表-v0.1.md 第 8 节 D4 建议值（公开无阈值，未实测）',
    verified: false,
  );

  /// 登录态检查：`GET /mo/q/newmoindex`。
  ///
  /// 判定口径（poc/records/03-tieba.md 第八节实测）：已登录 ⇔ 响应 `data.uid`
  /// 存在且非空。`is_login` 字段新版响应可能缺失；`tbs` 匿名也下发，只记录不判定。
  Future<AdapterResult<LoginState>> checkLogin() async {
    final AdapterResult<TiebaResponse> response = await _get(
      Uri.parse('$_base/mo/q/newmoindex?kw='),
      requireLogin: false,
    );
    if (response.isFailure) {
      return AdapterResult<LoginState>.fail(response.error!);
    }
    final TiebaResponse resp = response.value!;
    if (resp.statusCode != 200) {
      return AdapterResult<LoginState>.fail(
        AdapterError(
          kind: resp.statusCode == 403
              ? AdapterErrorKind.rateLimited
              : AdapterErrorKind.network,
          code: '${resp.statusCode}',
          message: '登录态接口返回 HTTP ${resp.statusCode}',
        ),
      );
    }
    // allowMalformed：newmoindex 理论上返回 UTF-8 JSON，但若风控页返回 200 + GBK
    // 字节，utf8.decode 会抛 FormatException 违反「不抛业务异常」；宽容解码后
    // 得到乱码字符串，走下方 _decodeJson → null → parse 分类的既有路径。
    final Map<String, Object?>? json = _decodeJson(
      utf8.decode(resp.bodyBytes, allowMalformed: true),
    );
    if (json == null) {
      return const AdapterResult<LoginState>.fail(
        AdapterError(
          kind: AdapterErrorKind.parse,
          code: 'invalid_json',
          message: '登录态接口响应不是合法 JSON',
        ),
      );
    }
    final Map<String, Object?>? data = _asMap(json['data']);
    final String? uid = _asString(data?['uid']);
    final bool loggedIn = uid != null && uid.isNotEmpty;
    return AdapterResult<LoginState>.ok(
      LoginState(
        loggedIn: loggedIn,
        accountMasked: loggedIn ? _mask(uid) : null,
        tbsAvailable: _asString(data?['tbs'])?.isNotEmpty ?? false,
      ),
    );
  }

  /// 拉「我喜欢的吧」列表（分页，pn 从 1 开始）。
  ///
  /// 页面是 GBK 编码 HTML。判定：
  /// - 302 到 tb/error.html → `notLoggedIn`（登录墙的另一种形态）；
  /// - HTML 含 `tl_list` 或 `j_forum_list` 标记 → 正常列表，解析 `<a href="/f?kw=...">`；
  /// - 没有标记 → 登录墙，返回 `notLoggedIn`（不当作空列表）。
  ///
  /// 解析到的 `forum_id` 与 `user_level` 依赖页面结构（`forum_id` 从吧链接参数里
  /// 拿不到，HTML 里为空时记 -1）；详细条目字段（等级等）未在登录态实测页面结构，
  /// 见 README 的能力边界表。
  Future<AdapterResult<Page<TiebaLikedForum>>> fetchLikedForums({
    int pn = 1,
  }) async {
    if (pn < 1) {
      return const AdapterResult<Page<TiebaLikedForum>>.fail(
        AdapterError(
          kind: AdapterErrorKind.parse,
          code: 'invalid_pn',
          message: '页码 pn 必须从 1 开始',
        ),
      );
    }
    final AdapterResult<TiebaResponse> response = await _get(
      Uri.parse('$_base/f/like/mylike?pn=$pn'),
    );
    if (response.isFailure) {
      return AdapterResult<Page<TiebaLikedForum>>.fail(response.error!);
    }
    final TiebaResponse resp = response.value!;
    // 302 到错误页：登录态失效（poc 第八节：收藏帖老入口 302 到 tb/error.html，
    // mylike 登录墙形态之一）。
    if (resp.statusCode == 301 || resp.statusCode == 302) {
      return AdapterResult<Page<TiebaLikedForum>>.fail(
        AdapterError(
          kind: AdapterErrorKind.notLoggedIn,
          code: '${resp.statusCode}',
          message: '被重定向到错误页（location=${resp.location}），登录态可能已失效',
        ),
      );
    }
    if (resp.statusCode != 200) {
      return AdapterResult<Page<TiebaLikedForum>>.fail(
        AdapterError(
          kind: resp.statusCode == 403
              ? AdapterErrorKind.rateLimited
              : AdapterErrorKind.network,
          code: '${resp.statusCode}',
          message:
              '「我喜欢的吧」返回 HTTP ${resp.statusCode}'
              '${resp.statusCode == 403 ? '（百度安全验证）' : ''}',
        ),
      );
    }
    final String html = _gbkDecoder(resp.bodyBytes);
    final bool hasForumList =
        html.contains('tl_list') || html.contains('j_forum_list');
    if (!hasForumList) {
      // 登录墙：页面标题是「管理我喜欢的吧」但没有吧列表（poc 第三节实测）。
      return const AdapterResult<Page<TiebaLikedForum>>.fail(
        AdapterError(
          kind: AdapterErrorKind.notLoggedIn,
          code: 'login_wall',
          message: '「我喜欢的吧」页面没有吧列表标记（tl_list/j_forum_list），判定为登录墙',
        ),
      );
    }
    try {
      final List<TiebaLikedForum> items = _parseLikedForums(html);
      final bool hasMore =
          html.contains('下一页') ||
          RegExp(r'href="[^"]*\bf/like/mylike\?pn=\d+"[^>]*>\s*下一页')
              .hasMatch(html);
      return AdapterResult<Page<TiebaLikedForum>>.ok(
        Page<TiebaLikedForum>(
          items: items,
          pn: pn,
          total: -1,
          hasMore: hasMore,
        ),
      );
    } on Object catch (e) {
      return AdapterResult<Page<TiebaLikedForum>>.fail(
        AdapterError(
          kind: AdapterErrorKind.parse,
          code: 'parse_error',
          message: '吧列表解析失败：${e.toString().split('\n').first}',
        ),
      );
    }
  }

  /// 收藏的帖子：POC 第八节实测带 Cookie 仍 302 到 tb/error.html（老入口已死），
  /// 返回明确的不支持结果，不发请求。
  Future<AdapterResult<Page<TiebaLikedForum>>> fetchFavorites({
    int pn = 1,
  }) async {
    return const AdapterResult<Page<TiebaLikedForum>>.fail(
      AdapterError(
        kind: AdapterErrorKind.unsupported,
        code: 'favorites_not_available',
        message:
            '贴吧「收藏的帖子」老入口 /f/like/mycollection 已失效：'
            '#11 登录态实测带 Cookie 与 tbs 仍 302 到 tb/error.html，读不到列表；'
            '按实测结论标不支持，不发请求',
        evidence: 'poc/records/03-tieba.md 第八节；poc/evidence/11-tieba.log（fav-threads 步）',
      ),
    );
  }

  /// 点赞列表：贴吧没有个人维度的点赞列表（赞按楼计数），返回不支持，不发请求。
  Future<AdapterResult<Page<TiebaLikedForum>>> fetchLikes({int pn = 1}) async {
    return const AdapterResult<Page<TiebaLikedForum>>.fail(
      AdapterError(
        kind: AdapterErrorKind.unsupported,
        code: 'likes_not_available',
        message:
            '贴吧没有个人维度的点赞列表（赞是按楼聚合的计数）；'
            '探测 /f/like/myagree 与不存在路由返回完全一致，无法证明接口存在；'
            '按 POC 结论标不支持，不做推断实现',
        evidence: 'poc/records/03-tieba.md 第三节；poc/evidence/11-tieba.log（liked-list 步）',
      ),
    );
  }

  /// 跳转链接：应用 `tieba://thread?tid={tid}`（scheme 未验证，见 arch 契约 jump.note）；
  /// 网页回退 `https://tieba.baidu.com/p/{tid}`。
  String buildJumpUrl(String tid, {bool preferAppScheme = false}) {
    final String web = '$_base/p/$tid';
    if (!preferAppScheme) {
      return web;
    }
    final bool validTid = RegExp(r'^\d+$').hasMatch(tid);
    return validTid ? 'tieba://thread?tid=$tid' : web;
  }

  /// 解析「我喜欢的吧」页面的吧列表。
  ///
  /// 结构依据 poc 脚本与真实页面：吧列表项是 `<a href="/f?kw={吧名编码}" ...>{吧名}</a>`。
  /// 匿名登录墙与正常列表的区分靠 tl_list/j_forum_list 标记（见 fetchLikedForums）。
  List<TiebaLikedForum> _parseLikedForums(String html) {
    final RegExp linkPattern = RegExp(
      r'<a[^>]+href="/f\?kw=([^"]+)"[^>]*>([^<]{1,80})</a>',
      multiLine: true,
    );
    final List<TiebaLikedForum> items = <TiebaLikedForum>[];
    for (final RegExpMatch m in linkPattern.allMatches(html)) {
      final String name = _decodeHtmlEntities(m.group(2) ?? '').trim();
      if (name.isEmpty) {
        continue;
      }
      final Uri? forumUri = Uri.tryParse('$_base/f?kw=${m.group(1)}');
      items.add(
        TiebaLikedForum(
          name: name,
          forumId: -1,
          detailUrl: forumUri?.toString(),
        ),
      );
    }
    return items;
  }

  Future<AdapterResult<TiebaResponse>> _get(
    Uri uri, {
    bool requireLogin = true,
  }) async {
    final TiebaCredentials? credentials = await _credentials();
    final String? cookie = credentials?.isUsable == true
        ? credentials?.cookie
        : null;
    if (requireLogin && cookie == null) {
      return const AdapterResult<TiebaResponse>.fail(
        AdapterError(
          kind: AdapterErrorKind.notLoggedIn,
          code: 'missing_credential',
          message: '缺少 BDUSS 凭证；请先在「导入与同步」里完成贴吧登录',
        ),
      );
    }
    try {
      return AdapterResult<TiebaResponse>.ok(
        await _transport.get(uri, cookie: cookie),
      );
    } on TiebaTransportException catch (e) {
      return AdapterResult<TiebaResponse>.fail(
        AdapterError(
          kind: AdapterErrorKind.network,
          code: 'network',
          message: e.message,
        ),
      );
    }
  }

  static Map<String, Object?>? _decodeJson(String body) {
    try {
      final Object? decoded = jsonDecode(body);
      if (decoded is Map<String, Object?>) {
        return decoded;
      }
      if (decoded is Map) {
        return decoded.map(
          (Object? k, Object? v) => MapEntry<String, Object?>('$k', v),
        );
      }
      return null;
    } on FormatException {
      return null;
    }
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

  /// 与知乎适配器相同的脱敏：FNV-1a 取前 6 位十六进制。
  static String _mask(String value) {
    var hash = 2166136261;
    for (final int unit in value.codeUnits) {
      hash ^= unit;
      hash = (hash * 16777619) & 0xffffffff;
    }
    return '已脱敏·${hash.toRadixString(16).padLeft(8, '0').substring(0, 6)}';
  }

  static String _decodeHtmlEntities(String input) {
    return input
        .replaceAllMapped(
          RegExp(r'&#(\d+);'),
          (Match m) => String.fromCharCode(int.parse(m.group(1)!)),
        )
        .replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (Match m) {
          return String.fromCharCode(int.parse(m.group(1)!, radix: 16));
        })
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'");
  }
}
