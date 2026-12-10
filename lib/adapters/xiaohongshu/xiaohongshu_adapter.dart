/// 小红书只读适配器 v0.1。
///
/// 依据 `arch/adapter-contract.json` 的 xiaohongshu 能力块、`poc/records/04-xiaohongshu.md`
/// （含第八节登录态实测）与 `poc/evidence/11-xiaohongshu.log`，结构照
/// #29 知乎、#32 贴吧已定型的适配器样式：
///
/// - 登录态：凭证（web_session 等）只从调用方注入，不落盘、不打印；确认登录按
///   第八节实测口径——页面内 `window.__INITIAL_STATE__.user.loggedIn`（Cookie 注入
///   16 条成功后 loggedIn=true）；纯 HTTP 看到的是 302 登录页或 406，不作为判定依据；
/// - 读数据：WebView 页面内拦截（[XhsWebViewChannel] + [kXhsInterceptorScript] +
///   [XhsInterceptor] 解析），复用页面自己的签名与登录态，不实现 x-s/x-t；
/// - 收藏列表：接口名预计 `/api/sns/web/v1/user_faved`，但 #11 实测未捕获到该请求
///   （测试号收藏为空、首屏 SSR），[fetchFavorites] 返回明确的未实现结果（带证据路径），
///   不发请求、不用空列表冒充成功；
/// - 点赞列表：「赞过」接口名未确认（poc 第三节：猜测路径 404），[fetchLikes] 返回
///   未实现结果（带证据路径），不发请求；
/// - 写操作：#11 实测未验证（无可点收藏），[write] 返回不支持，本卡为只读；
/// - 跳转链接：`xhsdiscover://item/{noteId}` 未验证，默认给规范化网页链接；
/// - 限流参数与错误分类与 arch 契约一致；所有方法返回 [AdapterResult]，不抛业务异常。
///
/// PC 端按 D2 默认假设不接入：本目录不含任何 PC 入口代码。
library;

import '../../core/models/item.dart';
import 'xiaohongshu_credentials.dart';
import 'xiaohongshu_interceptor.dart';
import 'xiaohongshu_interceptor_script.dart';
import 'xiaohongshu_models.dart';
import 'xiaohongshu_result.dart';
import 'xiaohongshu_webview_channel.dart';

/// 单条写操作的请求（只读适配器不使用，保留签名以对齐契约）。
class XhsWriteRequest {
  /// 创建写请求。
  const XhsWriteRequest({required this.itemId, required this.action});

  /// 条目主键。
  final String itemId;

  /// 动作（core 枚举；小红书四动作均未验证）。
  final String action;
}

/// 写操作结果（只读适配器永远返回 unsupported，保留签名）。
class WriteResult {
  /// 创建写结果。
  const WriteResult({required this.attempted});

  /// 是否真的发起了写请求（只读适配器恒为 false）。
  final bool attempted;
}

/// 小红书只读适配器。
class XhsAdapter {
  /// 创建适配器。
  ///
  /// [channel] 可注入假 WebView 通道用于测试；[credentials] 每次调用时取最新凭证；
  /// [batchIdFactory] 与 [clock] 便于测试固定批次号与时间。
  factory XhsAdapter({
    required XhsWebViewChannel channel,
    required Future<XhsCredentials?> Function() credentials,
    String Function()? batchIdFactory,
    DateTime Function()? clock,
  }) {
    return XhsAdapter._(
      channel,
      credentials,
      batchIdFactory ?? _defaultBatchId,
      clock ?? DateTime.now,
    );
  }

  XhsAdapter._(
    this._channel,
    this._credentials,
    this._batchIdFactory,
    this._clock,
  );

  final XhsWebViewChannel _channel;
  final Future<XhsCredentials?> Function() _credentials;
  final String Function() _batchIdFactory;
  final DateTime Function() _clock;

  static const String _base = 'https://www.xiaohongshu.com';

  /// 平台标识。
  String get platform => 'xiaohongshu';

  /// 限流参数（与 arch 契约 xiaohongshu.rateLimit 一致；风控等级高、无公开阈值，
  /// 参数取统一建议值，未实测）。
  RateLimitPolicy get rateLimit => const RateLimitPolicy(
    batchSize: 200,
    intervalMs: 3000,
    maxRetries: 1,
    source: 'research/平台可行性与风险对照表-v0.1.md 第 4.4 节（风控等级高，无公开阈值，未实测）',
    verified: false,
  );

  /// 登录态检查：打开小红书页面（带 Cookie 注入），读页面内登录状态。
  ///
  /// 判定口径（poc/records/04-xiaohongshu.md 第八节实测）：已登录 ⇔
  /// `__INITIAL_STATE__.user.loggedIn === true`。
  Future<AdapterResult<LoginState>> checkLogin() async {
    final XhsCredentials? credentials = await _credentials();
    if (credentials == null || !credentials.isUsable) {
      return const AdapterResult<LoginState>.fail(
        AdapterError(
          kind: AdapterErrorKind.notLoggedIn,
          code: 'missing_credential',
          message: '缺少 web_session 凭证；请先在「导入与同步」里完成小红书登录（仅安卓端 WebView）',
        ),
      );
    }
    final AdapterResult<LoginStateParse> parsed = await _withPage(
      Uri.parse('$_base/user/profile/'),
      cookie: credentials.cookie,
    );
    if (parsed.isFailure) {
      return AdapterResult<LoginState>.fail(parsed.error!);
    }
    final LoginStateParse state = parsed.value!;
    if (state.error != null) {
      return AdapterResult<LoginState>.fail(
        AdapterError(
          kind: AdapterErrorKind.parse,
          code: 'page_state_error',
          message: '页面登录状态读取失败：${state.error}',
        ),
      );
    }
    final bool loggedIn = state.loggedIn;
    return AdapterResult<LoginState>.ok(
      LoginState(
        loggedIn: loggedIn,
        accountMasked: loggedIn && state.userId.isNotEmpty
            ? _mask(state.userId)
            : null,
        inAntiSpamChecking: state.inAntiSpamChecking,
      ),
    );
  }

  /// 收藏列表：接口名预计 `/api/sns/web/v1/user_faved`，但 #11 实测未捕获
  /// （测试号收藏为空、首屏走 SSR hydration），返回明确的未实现结果，不发请求。
  Future<AdapterResult<Page<Item>>> fetchFavorites() async {
    return const AdapterResult<Page<Item>>.fail(
      AdapterError(
        kind: AdapterErrorKind.unsupported,
        code: 'favorites_not_available',
        message:
            '小红书收藏列表接口未捕获：#11 登录态实测中收藏子 tab 计数为 0 且'
            '首屏走 SSR hydration，没有截到 user_faved 请求；接口路径属待确认项，'
            '不猜测实现',
        evidence: 'poc/records/04-xiaohongshu.md 第二、八节；poc/evidence/11-xiaohongshu.log',
      ),
    );
  }

  /// 点赞列表：「赞过」接口名未确认（poc 第三节：猜测路径 404），返回明确的
  /// 未实现结果，不发请求。
  Future<AdapterResult<Page<Item>>> fetchLikes() async {
    return const AdapterResult<Page<Item>>.fail(
      AdapterError(
        kind: AdapterErrorKind.unsupported,
        code: 'likes_not_available',
        message:
            '小红书「赞过」接口名未确认：猜测路径直接请求 404，真实接口需在'
            '登录态页面里拦截确认；按实测结论标不支持，不猜测实现',
        evidence:
            'poc/records/04-xiaohongshu.md 第三节；poc/evidence/11-xiaohongshu.log',
      ),
    );
  }

  /// 写操作：#11 实测未验证（测试号无可用收藏可点，净零未做），只读适配器不实现。
  Future<AdapterResult<WriteResult>> write(XhsWriteRequest request) async {
    return const AdapterResult<WriteResult>.fail(
      AdapterError(
        kind: AdapterErrorKind.unsupported,
        code: 'write_not_implemented',
        message:
            '只读适配器不实现写操作；小红书四动作（收藏/取消收藏、点赞/取消点赞）'
            '在 #11 均未验证，页面内触发方案仅离线夹具验证过',
        evidence: 'poc/records/04-xiaohongshu.md 第五、八节',
      ),
    );
  }

  /// 跳转链接：端内 scheme `xhsdiscover://item/{noteId}` 未验证（arch 契约 jump.note），
  /// 默认给规范化网页链接。
  String buildJumpUrl(String noteId, {bool preferAppScheme = false}) {
    final String web = '$_base/explore/$noteId';
    if (!preferAppScheme) {
      return web;
    }
    final bool validId = RegExp(r'^[0-9a-f]{24}$').hasMatch(noteId);
    return validId ? 'xhsdiscover://item/$noteId' : web;
  }

  /// 把一条解析出的笔记标准化为 [Item]。
  ///
  /// 结构依据 arch 契约 xiaohongshu.normalize：noteId、displayTitle、
  /// noteCard.user.nickname、time（毫秒时间戳）。来源标记为 favorite（本卡目录
  /// 只服务收藏场景）；点赞来源按 #11 结论不可拉取，不构造 like 条目冒充能力。
  Item normalize(
    XhsNote note, {
    required String importBatchId,
    String? sourceFolderName,
  }) {
    if (note.noteId.isEmpty) {
      throw const FormatException('笔记缺少 noteId');
    }
    final DateTime? collectedAt = note.collectedAtMs == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(note.collectedAtMs!, isUtc: true);
    final String url = note.webUrl;
    return Item(
      id: 'xiaohongshu:${note.noteId}:favorite',
      contentKey: 'xiaohongshu:${note.noteId}',
      sourceType: SourceType.favorite,
      platform: Platform.xiaohongshu,
      nativeId: note.noteId,
      title: note.title.isEmpty ? '（无标题）' : note.title,
      url: url,
      jumpUrl: url,
      coverUrl: note.coverUrl.isEmpty ? null : note.coverUrl,
      authorName: note.authorName.isEmpty ? null : note.authorName,
      collectedAt: collectedAt,
      timeConfidence: collectedAt == null
          ? TimeConfidence.unknown
          : TimeConfidence.exact,
      sourceFolderName: sourceFolderName,
      status: ItemStatus.available,
      favoriteState: StateValue.on,
      likeState: StateValue.unknown,
      importedAt: _clock(),
      lastSeenAt: _clock(),
      importBatchId: importBatchId,
      extra: <String, Object?>{'source_path': note.sourcePath},
    );
  }

  /// 从一批截获报文里解析并标准化笔记（宿主拿到 dump 后调这一步）。
  AdapterResult<Page<Item>> normalizeDump(
    String dumpJson, {
    String? sourceFolderName,
  }) {
    final List<CapturedRecord> records = XhsInterceptor.parseDump(dumpJson);
    if (records.isEmpty && dumpJson.trim().isNotEmpty) {
      return const AdapterResult<Page<Item>>.fail(
        AdapterError(
          kind: AdapterErrorKind.parse,
          code: 'invalid_dump',
          message: '拦截报文不是合法 JSON 数组',
        ),
      );
    }
    final List<XhsNote> notes = XhsInterceptor.extractNotes(records);
    final String batchId = _batchIdFactory();
    try {
      final List<Item> items = notes
          .map(
            (XhsNote n) => normalize(
              n,
              importBatchId: batchId,
              sourceFolderName: sourceFolderName,
            ),
          )
          .toList();
      return AdapterResult<Page<Item>>.ok(
        Page<Item>(items: items, total: items.length, hasMore: false),
      );
    } on Object catch (e) {
      return AdapterResult<Page<Item>>.fail(
        AdapterError(
          kind: AdapterErrorKind.parse,
          code: 'parse_error',
          message: '笔记标准化失败：${e.toString().split('\n').first}',
        ),
      );
    }
  }

  /// 注入脚本的源码（宿主注入用；本文件只做搬运，不重复实现）。
  String get interceptorScript => kXhsInterceptorScript;

  Future<AdapterResult<LoginStateParse>> _withPage(
    Uri uri, {
    required String cookie,
  }) async {
    try {
      await _channel.open(uri, cookie: cookie);
      final String raw = await _channel.evaluateJavascript(
        'window.__XHS_COLLECTOR__ ? window.__XHS_COLLECTOR__.loginState() : "null"',
      );
      final LoginStateParse? state = XhsInterceptor.parseLoginStateJson(raw);
      if (state == null) {
        return const AdapterResult<LoginStateParse>.fail(
          AdapterError(
            kind: AdapterErrorKind.parse,
            code: 'login_state_null',
            message: '页面未返回登录状态（拦截脚本未注入或页面未就绪）',
          ),
        );
      }
      return AdapterResult<LoginStateParse>.ok(state);
    } on Object catch (e) {
      return AdapterResult<LoginStateParse>.fail(
        AdapterError(
          kind: AdapterErrorKind.network,
          code: 'channel_error',
          message: 'WebView 通道失败：${e.toString().split('\n').first}',
        ),
      );
    } finally {
      await _channel.close();
    }
  }

  static String _defaultBatchId() =>
      'xhs-${DateTime.now().millisecondsSinceEpoch}';

  /// 与知乎/贴吧适配器相同的脱敏：FNV-1a 取前 6 位十六进制。
  static String _mask(String value) {
    var hash = 2166136261;
    for (final int unit in value.codeUnits) {
      hash ^= unit;
      hash = (hash * 16777619) & 0xffffffff;
    }
    return '已脱敏·${hash.toRadixString(16).padLeft(8, '0').substring(0, 6)}';
  }
}
