/// 小红书无头 WebView 网关：在后台打开官方页面，复用页面登录态与签名能力。
///
/// 真实实现依赖 `flutter_inappwebview` 的 `HeadlessInAppWebView`（Windows 与
/// Android 均有原生实现）。页面数据来源分两层：
/// 1. 页面自身发出的收藏/详情接口响应（注入脚本 hook `fetch` / `XMLHttpRequest`）；
/// 2. 页面渲染后的 DOM 卡片（首屏 SSR 与滚动加载都兜底）。
library;

import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'package:bookmarkhub_android/domain/platform/xiaohongshu_web.dart';

class XiaohongshuWebViewGateway implements XiaohongshuWebGateway {
  XiaohongshuWebViewGateway({this.accountCacheTtl = const Duration(minutes: 5)});

  final Duration accountCacheTtl;
  final Map<String, _CachedAccount> _accountCache = <String, _CachedAccount>{};
  Future<void> _tail = Future<void>.value();

  Future<T> _locked<T>(Future<T> Function() action) async {
    final Future<void> previous = _tail;
    final Completer<void> gate = Completer<void>();
    _tail = gate.future;
    await previous;
    try {
      return await action();
    } finally {
      if (!gate.isCompleted) gate.complete();
    }
  }

  @override
  Future<XiaohongshuWebAccount> inspect(String cookie) async {
    final _CachedAccount? cached = _accountCache[cookie];
    if (cached != null &&
        DateTime.now().difference(cached.at) < accountCacheTtl) {
      return cached.account;
    }
    return _locked(() async {
      final _CachedAccount? again = _accountCache[cookie];
      if (again != null &&
          DateTime.now().difference(again.at) < accountCacheTtl) {
        return again.account;
      }
      final XiaohongshuWebAccount account = await _inspectUncached(cookie);
      if (account.isOk) {
        _accountCache[cookie] = _CachedAccount(account, DateTime.now());
      }
      return account;
    });
  }

  @override
  Future<XiaohongshuWebFavorites> fetchFavorites({
    required String cookie,
    required String userId,
    String folderId = xiaohongshuFavFolderId,
    int maxItems = 1000,
  }) {
    return _locked(() => _fetchFavoritesUncached(
      cookie: cookie,
      userId: userId,
      maxItems: maxItems,
    ));
  }

  @override
  Future<XiaohongshuWebNoteResult> fetchNote({
    required String cookie,
    required String noteId,
    required String url,
  }) {
    return _locked(() => _fetchNoteUncached(
      cookie: cookie,
      noteId: noteId,
      url: url,
    ));
  }

  Future<XiaohongshuWebAccount> _inspectUncached(String cookie) async {
    return _withHeadless<XiaohongshuWebAccount>(
      cookie: cookie,
      url: 'https://www.xiaohongshu.com/explore',
      scripts: const <UserScript>[],
      run: (InAppWebViewController controller) async {
        Map<String, dynamic>? last;
        int attempts = 0;
        final DateTime deadline = DateTime.now().add(const Duration(seconds: 12));
        while (DateTime.now().isBefore(deadline)) {
          attempts++;
          final Map<String, dynamic>? data = await _evalJson(
            controller,
            _inspectScript,
          );
          if (data != null) {
            last = data;
            final String state = _text(data['state']);
            if (state == 'risk') {
              return const XiaohongshuWebAccount.failed(
                XiaohongshuWebState.riskControl,
              );
            }
            if (state == 'ok') {
              final String? userId = _nullIfEmpty(_text(data['userId']));
              if (userId != null) {
                return XiaohongshuWebAccount(
                  state: XiaohongshuWebState.ok,
                  userId: userId,
                  displayName: _nullIfEmpty(_text(data['nickname'])),
                  avatarUrl: _normalizeImageUrl(_text(data['avatar'])),
                );
              }
            }
            if (state == 'notLoggedIn' && attempts >= 3) {
              return const XiaohongshuWebAccount.failed(
                XiaohongshuWebState.notLoggedIn,
              );
            }
          }
          await Future<void>.delayed(const Duration(milliseconds: 450));
        }
        // 超时仍未读到登录态：页面能打开但状态未知，按网络失败处理，避免误判登录过期。
        if (last != null && _text(last['state']) == 'notLoggedIn') {
          return const XiaohongshuWebAccount.failed(
            XiaohongshuWebState.notLoggedIn,
          );
        }
        return const XiaohongshuWebAccount.failed(
          XiaohongshuWebState.networkError,
        );
      },
    );
  }

  Future<XiaohongshuWebFavorites> _fetchFavoritesUncached({
    required String cookie,
    required String userId,
    required int maxItems,
  }) async {
    final String url =
        'https://www.xiaohongshu.com/user/profile/$userId?tab=fav&subTab=note';
    return _withHeadless<XiaohongshuWebFavorites>(
      cookie: cookie,
      url: url,
      scripts: <UserScript>[
        UserScript(
          source: _favoriteCollectorScript,
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        ),
      ],
      run: (InAppWebViewController controller) async {
        final Map<String, XiaohongshuWebNote> merged =
            <String, XiaohongshuWebNote>{};
        int stableRounds = 0;
        int lastCount = 0;
        const int maxRounds = 30;
        for (int round = 0; round < maxRounds; round++) {
          final Map<String, dynamic>? payload = await _evalJson(
            controller,
            _favoriteExtractScript,
          );
          if (payload != null) {
            final String state = _text(payload['state']);
            if (state == 'risk') {
              return const XiaohongshuWebFavorites(
                state: XiaohongshuWebState.riskControl,
              );
            }
            if (state == 'notLoggedIn') {
              return const XiaohongshuWebFavorites(
                state: XiaohongshuWebState.notLoggedIn,
              );
            }
            final Object? rawNotes = payload['notes'];
            if (rawNotes is List) {
              for (final Object? raw in rawNotes) {
                if (raw is! Map) continue;
                final XiaohongshuWebNote? note = _parseNote(
                  Map<String, dynamic>.from(raw),
                );
                if (note == null) continue;
                merged.putIfAbsent(note.noteId, () => note);
                if (merged.length >= maxItems) break;
              }
            }
          }
          if (merged.length >= maxItems) {
            return XiaohongshuWebFavorites(
              state: XiaohongshuWebState.ok,
              notes: merged.values.toList(growable: false),
              truncated: true,
            );
          }
          if (merged.length == lastCount) {
            stableRounds++;
          } else {
            stableRounds = 0;
          }
          lastCount = merged.length;
          await _evalJson(controller, _scrollScript);
          await Future<void>.delayed(const Duration(milliseconds: 1500));
          if (merged.isEmpty && round >= 4) break;
          if (merged.isNotEmpty && stableRounds >= 2) break;
        }
        return XiaohongshuWebFavorites(
          state: XiaohongshuWebState.ok,
          notes: merged.values.toList(growable: false),
        );
      },
    );
  }

  Future<XiaohongshuWebNoteResult> _fetchNoteUncached({
    required String cookie,
    required String noteId,
    required String url,
  }) async {
    final String target = url.trim().isNotEmpty
        ? url.trim()
        : 'https://www.xiaohongshu.com/explore/$noteId';
    return _withHeadless<XiaohongshuWebNoteResult>(
      cookie: cookie,
      url: target,
      scripts: <UserScript>[
        UserScript(
          source: _favoriteCollectorScript,
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        ),
      ],
      run: (InAppWebViewController controller) async {
        final DateTime deadline = DateTime.now().add(const Duration(seconds: 14));
        while (DateTime.now().isBefore(deadline)) {
          final Map<String, dynamic>? data = await _evalJson(
            controller,
            _noteDetailScript,
          );
          if (data != null) {
            final String state = _text(data['state']);
            if (state == 'risk') {
              return const XiaohongshuWebNoteResult(
                state: XiaohongshuWebState.riskControl,
              );
            }
            if (state == 'notLoggedIn') {
              return const XiaohongshuWebNoteResult(
                state: XiaohongshuWebState.notLoggedIn,
              );
            }
            final XiaohongshuWebNoteDetail? detail = _parseDetail(data, noteId, target);
            if (detail != null) {
              return XiaohongshuWebNoteResult(
                state: XiaohongshuWebState.ok,
                detail: detail,
              );
            }
          }
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
        return const XiaohongshuWebNoteResult(
          state: XiaohongshuWebState.ok,
        );
      },
    );
  }

  XiaohongshuWebNote? _parseNote(Map<String, dynamic> raw) {
    final String noteId = _text(raw['noteId']).trim();
    if (noteId.isEmpty) return null;
    final int? ms = _asInt(raw['collectedAtMs']);
    return XiaohongshuWebNote(
      noteId: noteId,
      title: _text(raw['title']).trim(),
      coverUrl: _nullIfEmpty(_normalizeImageUrl(_text(raw['coverUrl']))),
      authorName: _nullIfEmpty(_text(raw['authorName'])),
      authorId: _nullIfEmpty(_text(raw['authorId'])),
      summary: _nullIfEmpty(_text(raw['summary'])),
      collectedAtMs: ms != null && ms > 0 ? ms : null,
      xsecToken: _nullIfEmpty(_text(raw['xsecToken'])),
    );
  }

  XiaohongshuWebNoteDetail? _parseDetail(
    Map<String, dynamic> data,
    String noteId,
    String fallbackUrl,
  ) {
    final String title = _text(data['title']).trim();
    final String desc = _text(data['desc']).trim();
    final List<String> images = <String>[];
    final Object? rawImages = data['images'];
    if (rawImages is List) {
      for (final Object? raw in rawImages) {
        final String url = _normalizeImageUrl(_text(raw));
        if (url.isNotEmpty && !images.contains(url)) images.add(url);
      }
    }
    if (title.isEmpty && desc.isEmpty && images.isEmpty) return null;
    return XiaohongshuWebNoteDetail(
      noteId: noteId,
      title: title,
      authorName: _nullIfEmpty(_text(data['authorName'])),
      authorAvatarUrl: _nullIfEmpty(
        _normalizeImageUrl(_text(data['authorAvatar'])),
      ),
      desc: desc,
      images: images,
      likes: _nullIfEmpty(_text(data['likes'])),
      collects: _nullIfEmpty(_text(data['collects'])),
      comments: _nullIfEmpty(_text(data['comments'])),
      publishedAt: _nullIfEmpty(_text(data['publishedAt'])),
      sourceUrl: _text(data['href']).isNotEmpty
          ? _text(data['href'])
          : fallbackUrl,
    );
  }

  Future<T> _withHeadless<T>({
    required String cookie,
    required String url,
    required List<UserScript> scripts,
    required Future<T> Function(InAppWebViewController controller) run,
  }) async {
    await _injectCookies(cookie);
    final Completer<void> loadCompleter = Completer<void>();
    InAppWebViewController? controller;
    HeadlessInAppWebView? headless;
    try {
      headless = HeadlessInAppWebView(
        initialUrlRequest: URLRequest(url: WebUri(url)),
        initialSettings: InAppWebViewSettings(
          javaScriptEnabled: true,
          transparentBackground: true,
          supportZoom: false,
          disableContextMenu: true,
          mediaPlaybackRequiresUserGesture: false,
        ),
        initialUserScripts: scripts.isEmpty
            ? null
            : UnmodifiableListView<UserScript>(scripts),
        onWebViewCreated: (InAppWebViewController value) {
          controller = value;
        },
        onLoadStop: (InAppWebViewController _, WebUri? __) {
          if (!loadCompleter.isCompleted) loadCompleter.complete();
        },
        onReceivedError:
            (
              InAppWebViewController _,
              WebResourceRequest request,
              WebResourceError error,
            ) {
              if (request.isForMainFrame == true &&
                  !loadCompleter.isCompleted) {
                loadCompleter.completeError(error);
              }
            },
      );
      await headless.run();
      await loadCompleter.future.timeout(const Duration(seconds: 20));
      final InAppWebViewController? active =
          controller ?? headless.webViewController;
      if (active == null) {
        throw StateError('小红书无头 WebView 未能创建');
      }
      await Future<void>.delayed(const Duration(milliseconds: 900));
      return await run(active);
    } finally {
      try {
        await headless?.dispose();
      } catch (_) {}
      await _clearCookies();
    }
  }

  Future<void> _injectCookies(String cookie) async {
    await _clearCookies();
    final CookieManager manager = CookieManager.instance();
    for (final String part in cookie.split(';')) {
      final String trimmed = part.trim();
      if (trimmed.isEmpty) continue;
      final int eq = trimmed.indexOf('=');
      if (eq <= 0) continue;
      final String name = trimmed.substring(0, eq).trim();
      final String value = trimmed.substring(eq + 1).trim();
      if (name.isEmpty || value.isEmpty) continue;
      try {
        await manager.setCookie(
          url: WebUri('https://www.xiaohongshu.com'),
          name: name,
          value: value,
          domain: '.xiaohongshu.com',
          path: '/',
        );
      } catch (_) {
        // 单个 Cookie 设置失败不阻断其余字段。
      }
    }
  }

  Future<void> _clearCookies() async {
    try {
      final CookieManager manager = CookieManager.instance();
      for (final String host in const <String>[
        'https://www.xiaohongshu.com',
        'https://edith.xiaohongshu.com',
      ]) {
        try {
          await manager.deleteCookies(
            url: WebUri(host),
            domain: '.xiaohongshu.com',
            path: '/',
          );
        } catch (_) {}
      }
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> _evalJson(
    InAppWebViewController controller,
    String source,
  ) async {
    try {
      final Object? result = await controller.evaluateJavascript(source: source);
      if (result is Map) return Map<String, dynamic>.from(result);
      if (result is String && result.trim().isNotEmpty) {
        final Object? decoded = jsonDecode(result);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}
    return null;
  }

  static String _text(Object? value) => value == null ? '' : '$value';

  static String? _nullIfEmpty(String? value) {
    final String text = (value ?? '').trim();
    return text.isEmpty ? null : text;
  }

  static int? _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  static String _normalizeImageUrl(String raw) {
    String url = raw.trim();
    if (url.isEmpty || url.startsWith('data:')) return '';
    if (url.startsWith('//')) url = 'https:$url';
    if (!url.startsWith('http')) return '';
    return url;
  }

  static const String _inspectScript = r'''
(function () {
  try {
    var href = String(location.href || '');
    var title = String(document.title || '');
    if (/\/404\/sec_|\/captcha|web-login\/captcha/i.test(href) || /安全验证|验证码/.test(title)) {
      return JSON.stringify({ state: 'risk' });
    }
    var s = window.__INITIAL_STATE__ || {};
    var u = s.user || {};
    var info = u.userInfo || u.user_info || {};
    var userId = String(info.userId || info.user_id || info.id || '');
    var nickname = String(info.nickname || info.nickName || info.nick_name || info.name || '');
    var avatar = info.avatar || info.image || info.images || '';
    if (Array.isArray(avatar)) avatar = avatar[0] || '';
    if (avatar && typeof avatar === 'object') avatar = avatar.url || avatar.urlDefault || '';
    // 只认页面自身的登录态、左侧栏本人入口；不能从正文里的任意用户链接兜底，
    // 否则未登录时会拿到推荐笔记作者的 userId，误判成已登录的陌生人。
    if (/\/login/i.test(href) || u.loggedIn === false || !userId) {
      var sideLink = document.querySelector('.side-bar a[href*="/user/profile/"]');
      var ownId = '';
      if (sideLink) {
        var ownMatch = String(sideLink.getAttribute('href') || '').match(/\/user\/profile\/([0-9a-zA-Z]+)/);
        if (ownMatch) ownId = ownMatch[1];
      }
      if (!ownId || /\/login/i.test(href)) {
        return JSON.stringify({ state: 'notLoggedIn', href: href });
      }
      userId = ownId;
      if (!avatar) {
        var sideImg = sideLink.querySelector('img');
        if (sideImg) avatar = sideImg.getAttribute('src') || '';
      }
      if (!nickname) {
        var sideName = sideLink.querySelector('.username, .user-name, .nickname, .name');
        if (sideName) nickname = String(sideName.textContent || '').trim();
      }
    }
    return JSON.stringify({ state: 'ok', userId: userId, nickname: nickname, avatar: avatar, href: href });
  } catch (e) {
    return JSON.stringify({ state: 'error', error: String(e) });
  }
})()
''';

  static const String _scrollScript = r'''
(function () {
  try {
    var doc = document.documentElement;
    var body = document.body;
    var h = Math.max(doc ? doc.scrollHeight : 0, body ? body.scrollHeight : 0, 0);
    window.scrollTo(0, h);
    var nodes = document.querySelectorAll('#userPostedFeeds, .feeds-container, .feeds-page, .note-scroller, .scroll-container, [class*="feeds"]');
    for (var i = 0; i < nodes.length; i++) {
      var el = nodes[i];
      if (el && el.scrollHeight > el.clientHeight + 40) el.scrollTop = el.scrollHeight;
    }
    window.dispatchEvent(new Event('scroll'));
    document.dispatchEvent(new Event('scroll'));
    return JSON.stringify({ ok: true, h: h });
  } catch (e) { return JSON.stringify({ ok: false }); }
})()
''';

  static const String _favoriteCollectorScript = r'''
(function () {
  if (window.__BH_XHS__) return;
  var API_PREFIX = '/api/sns/web/';
  var notesById = {};
  var order = [];
  var lastMeta = { hasMore: true };

  function text(v) { return v == null ? '' : String(v).trim(); }

  function addNote(raw) {
    try {
      if (!raw || typeof raw !== 'object') return;
      var n = raw.note_card || raw.noteCard || raw.note || raw;
      var id = text(raw.note_id || raw.noteId || raw.id || n.note_id || n.noteId || n.id);
      if (!id) return;
      var title = text(n.display_title || n.displayTitle || n.title || n.desc || raw.title || raw.desc);
      var summary = text(n.desc || n.description || raw.desc || raw.description || '');
      var cover = '';
      var c = n.cover || raw.cover;
      if (typeof c === 'string') cover = c;
      else if (c && typeof c === 'object') cover = text(c.urlDefault || c.url_default || c.url || c.urlPre || c.url_pre);
      if (!cover && Array.isArray(n.image_list) && n.image_list[0]) {
        cover = text(n.image_list[0].urlDefault || n.image_list[0].url_default || n.image_list[0].url);
      }
      if (!cover) cover = text(n.cover_url || raw.cover_url || raw.image || '');
      var u = n.user || raw.user || raw.author || {};
      if (typeof u !== 'object') u = {};
      var author = text(u.nickname || u.nickName || u.nick_name || u.name || raw.author_name || raw.authorName || (typeof raw.author === 'string' ? raw.author : ''));
      var authorId = text(u.userId || u.user_id || u.id || raw.author_id || raw.authorId || '');
      var ms = n.time || raw.time || n.timestamp || raw.timestamp || null;
      if (typeof ms === 'string') {
        var parsed = parseInt(ms, 10);
        ms = isNaN(parsed) ? null : parsed;
      }
      var xsecToken = text(raw.xsec_token || raw.xsecToken || n.xsec_token || n.xsecToken);
      var note = {
        noteId: id,
        title: title,
        summary: summary,
        coverUrl: cover,
        authorName: author,
        authorId: authorId,
        collectedAtMs: typeof ms === 'number' ? ms : null,
        xsecToken: xsecToken
      };
      if (!notesById[id]) order.push(id);
      notesById[id] = note;
    } catch (e) {}
  }

  function absorbJson(json) {
    try {
      if (!json || typeof json !== 'object') return;
      var d = json.data || json;
      if (json.success === false || (typeof json.code === 'number' && json.code !== 0 && json.code !== -100)) {
        return;
      }
      if (d && typeof d === 'object' && d.data && typeof d.data === 'object' && !d.notes && !d.items && !d.note_list && !d.noteList && !d.list) {
        d = d.data;
      }
      if (d && typeof d === 'object') {
        if (typeof d.has_more === 'boolean') lastMeta.hasMore = d.has_more;
        else if (typeof d.hasMore === 'boolean') lastMeta.hasMore = d.hasMore;
      }
      var arr = d && (d.items || d.notes || d.note_list || d.noteList || d.list) || [];
      if (!Array.isArray(arr)) arr = [];
      for (var i = 0; i < arr.length; i++) {
        var it = arr[i];
        if (it && typeof it === 'object' && (it.note_card || it.noteCard || it.type === 'note' || it.note_id || it.noteId)) {
          addNote(it);
        }
      }
    } catch (e) {}
  }

  function record(url, status, bodyText) {
    try {
      var path = String(url || '').split('?')[0];
      if (path.indexOf(API_PREFIX) === -1) return;
      if (status && status >= 400) return;
      absorbJson(JSON.parse(bodyText));
    } catch (e) {}
  }

  var XHR = window.XMLHttpRequest;
  if (XHR && XHR.prototype) {
    var rawOpen = XHR.prototype.open;
    var rawSend = XHR.prototype.send;
    XHR.prototype.open = function (method, url) {
      this.__bh = { method: method, url: String(url) };
      return rawOpen.apply(this, arguments);
    };
    XHR.prototype.send = function () {
      var self = this;
      var info = this.__bh;
      if (info) {
        this.addEventListener('loadend', function () {
          var body = '';
          try { body = self.responseText || ''; } catch (e) {}
          record(self.responseURL || info.url, self.status, body);
        });
      }
      return rawSend.apply(this, arguments);
    };
  }

  var rawFetch = window.fetch;
  if (typeof rawFetch === 'function') {
    window.fetch = function (input, init) {
      var url = typeof input === 'string' ? input : (input && input.url) || '';
      var method = (init && init.method) || (input && input.method) || 'GET';
      var p = rawFetch.apply(this, arguments);
      try {
        p.then(function (res) {
          res.clone().text().then(function (text) {
            record(res.url || url, res.status, text);
          }).catch(function () {});
        }).catch(function () {});
      } catch (e) {}
      return p;
    };
  }

  function clearText(v) {
    return String(v == null ? '' : v).replace(/\s+/g, ' ').trim();
  }

  function addFromDom() {
    var nodes = document.querySelectorAll('#userPostedFeeds section.note-item, .feeds-container section.note-item, section.note-item, .note-item');
    if (!nodes.length) nodes = document.querySelectorAll('a[href*="/explore/"]');
    for (var i = 0; i < nodes.length; i++) {
      var node = nodes[i];
      var a = node.matches && node.matches('a[href*="/explore/"]') ? node : node.querySelector('a[href*="/explore/"]');
      if (!a) a = node;
      var href = a.getAttribute ? (a.getAttribute('href') || '') : '';
      var m = href.match(/\/explore\/([0-9a-zA-Z]+)/) || href.match(/\/discovery\/item\/([0-9a-zA-Z]+)/) || href.match(/\/([0-9a-f]{24})(?:[\/?#]|$)/);
      if (!m) continue;
      var id = m[1];
      if (notesById[id]) continue;
      var tokenMatch = href.match(/[?&]xsec_token=([^&#]+)/);
      var xsecToken = tokenMatch ? decodeURIComponent(tokenMatch[1]) : '';
      var root = (node.closest && node.closest('section.note-item, .note-item')) || node;
      var titleEl = root.querySelector('.footer .title span, .footer .title, .title span, .title');
      var title = clearText(titleEl && titleEl.textContent);
      if (!title) {
        var img0 = root.querySelector('img');
        if (img0) title = clearText(img0.getAttribute('alt'));
      }
      var img = root.querySelector('img');
      var cover = '';
      if (img) cover = img.currentSrc || img.src || img.getAttribute('data-src') || '';
      var authorEl = root.querySelector('.author .name, .author-wrapper .name, .author, .username, .name');
      var author = clearText(authorEl && authorEl.textContent);
      author = author.replace(/^作者\s*[:：]?\s*/, '');
      if (author.length > 40) author = author.slice(0, 40);
      addNote({
        note_id: id,
        xsec_token: xsecToken,
        note_card: {
          display_title: title,
          cover: cover,
          desc: title,
          user: { nickname: author }
        }
      });
    }
  }

  function addFromState() {
    try {
      var s = window.__INITIAL_STATE__;
      if (!s || typeof s !== 'object') return;
      function walk(obj, depth) {
        if (!obj || typeof obj !== 'object' || depth > 7) return;
        if (Array.isArray(obj)) {
          for (var i = 0; i < obj.length; i++) {
            var it = obj[i];
            if (it && typeof it === 'object' && (it.note_card || it.noteCard || it.note_id || it.noteId)) addNote(it);
            else walk(it, depth + 1);
          }
          return;
        }
        for (var k in obj) {
          if (k === 'comments' || k === 'images' || k === 'imageList' || k === 'interactInfo') continue;
          var v = obj[k];
          if (v && typeof v === 'object') walk(v, depth + 1);
        }
      }
      walk(s.user, 0);
      walk(s.note, 0);
      walk(s.userPageData, 0);
    } catch (e) {}
  }

  function pageState() {
    var href = String(location.href || '');
    var title = String(document.title || '');
    if (/\/404\/sec_|\/captcha|web-login\/captcha/i.test(href) || /安全验证|验证码/.test(title)) return 'risk';
    if (/\/login/i.test(href) && !document.querySelector('#userPostedFeeds, section.note-item')) return 'notLoggedIn';
    return 'ok';
  }

  function addFromNotesRef() {
    try {
      var notes = window.__INITIAL_STATE__ && window.__INITIAL_STATE__.user && window.__INITIAL_STATE__.user.notes;
      if (!notes) return;
      function feedValue(v, depth) {
        if (!v || depth > 4) return;
        if (Array.isArray(v)) {
          for (var i = 0; i < v.length; i++) {
            var it = v[i];
            if (it && typeof it === 'object' && (it.note_card || it.noteCard || it.note_id || it.noteId)) addNote(it);
            else feedValue(it, depth + 1);
          }
          return;
        }
        if (typeof v === 'object') {
          if (v._rawValue) feedValue(v._rawValue, depth + 1);
          if (v.value && v.value !== v) feedValue(v.value, depth + 1);
        }
      }
      feedValue(notes, 0);
    } catch (e) {}
  }

  window.__BH_XHS__ = {
    extract: function () {
      addFromNotesRef();
      addFromState();
      addFromDom();
      var notes = [];
      for (var i = 0; i < order.length; i++) {
        var n = notesById[order[i]];
        if (n) notes.push(n);
      }
      return { state: pageState(), notes: notes, href: String(location.href || ''), hasMore: lastMeta.hasMore };
    }
  };
})()
''';

  static const String _favoriteExtractScript = r'''
(function () {
  try {
    if (!window.__BH_XHS__) return JSON.stringify({ state: 'ok', notes: [] });
    return JSON.stringify(window.__BH_XHS__.extract());
  } catch (e) {
    return JSON.stringify({ state: 'error', notes: [] });
  }
})()
''';

  static const String _noteDetailScript = r'''
(function () {
  try {
    var href = String(location.href || '');
    var titleTag = String(document.title || '');
    function clean(v) {
      return String(v == null ? '' : v).replace(/\s+/g, ' ').trim();
    }
    function unwrap(v) {
      if (!v || typeof v !== 'object') return v;
      if (v._rawValue !== undefined) return unwrap(v._rawValue);
      if (v.value !== undefined && v.value !== v) return unwrap(v.value);
      return v;
    }
    function pick(selectors) {
      for (var i = 0; i < selectors.length; i++) {
        var el = document.querySelector(selectors[i]);
        if (el) {
          var t = clean(el.textContent);
          if (t) return t;
        }
      }
      return '';
    }
    function meta(prop) {
      var el = document.querySelector('meta[property="' + prop + '"], meta[name="' + prop + '"]');
      return el ? clean(el.getAttribute('content')) : '';
    }
    function imageUrl(img) {
      if (!img) return '';
      var value = typeof img === 'string' ? img : (img.urlDefault || img.url_default || img.urlPre || img.url_pre || img.url || img.src || '');
      var url = clean(value);
      if (!url || url.indexOf('data:') === 0) return '';
      if (url.indexOf('//') === 0) url = 'https:' + url;
      if (url.indexOf('http') !== 0) return '';
      return url;
    }
    function addImage(list, url) {
      if (!url) return;
      if (list.indexOf(url) === -1) list.push(url);
    }
    function fromState() {
      try {
        var s = window.__INITIAL_STATE__;
        if (!s || typeof s !== 'object') return null;
        var noteState = unwrap(s.note) || {};
        var map = unwrap(noteState.noteDetailMap || noteState.note_detail_map || {}) || {};
        var pathMatch = href.match(/(?:\/explore\/|\/discovery\/item\/)([0-9a-zA-Z]+)/);
        var noteId = pathMatch ? pathMatch[1] : '';
        var entry = null;
        if (map && typeof map === 'object') {
          if (noteId && map[noteId]) entry = map[noteId];
          if (!entry) {
            for (var k in map) {
              if (map[k] && typeof map[k] === 'object') { entry = map[k]; break; }
            }
          }
        }
        if (!entry) entry = noteState.noteDetail || noteState.note_detail || noteState.currentNote || null;
        entry = unwrap(entry);
        if (!entry || typeof entry !== 'object') return null;
        var n = unwrap(entry.note || entry.noteCard || entry.note_card || entry);
        if (!n || typeof n !== 'object') return null;
        var title = clean(n.title || n.displayTitle || n.display_title);
        var desc = clean(n.desc || n.description || n.content);
        var images = [];
        var arr = unwrap(n.imageList || n.image_list || n.images || []);
        if (Array.isArray(arr)) {
          for (var i = 0; i < arr.length; i++) addImage(images, imageUrl(unwrap(arr[i])));
        } else if (arr) {
          addImage(images, imageUrl(arr));
        }
        var user = unwrap(n.user || n.author || {}) || {};
        var author = clean(user.nickname || user.nickName || user.nick_name || user.name);
        var avatar = imageUrl(unwrap(user.avatar || user.images || user.image || ''));
        var info = unwrap(n.interactInfo || n.interact_info || n) || {};
        var likes = clean(info.likedCount || info.liked_count || info.likeCount || info.like_count);
        var collects = clean(info.collectedCount || info.collected_count || info.collectCount || info.collect_count);
        var comments = clean(info.commentCount || info.comment_count);
        var t = n.time || n.publishTime || n.publish_time || '';
        var published = '';
        if (typeof t === 'number' && t > 0) {
          var d = new Date(t);
          var mm = d.getMonth() + 1;
          var dd = d.getDate();
          published = d.getFullYear() + '-' + (mm < 10 ? '0' + mm : mm) + '-' + (dd < 10 ? '0' + dd : dd);
        } else {
          published = clean(t);
        }
        if (!title && !desc && !images.length) return null;
        return {
          title: title,
          desc: desc,
          images: images,
          authorName: author,
          authorAvatar: avatar,
          likes: likes,
          collects: collects,
          comments: comments,
          publishedAt: published
        };
      } catch (e) {
        return null;
      }
    }
    function countText(v) {
      return clean(v).replace(/[^\d.万亿wWkK+]/g, '');
    }
    var stateData = fromState();
    var title = stateData ? stateData.title : '';
    var desc = stateData ? stateData.desc : '';
    var images = stateData ? stateData.images.slice() : [];
    var author = stateData ? stateData.authorName : '';
    var avatar = stateData ? stateData.authorAvatar : '';
    var likes = stateData ? stateData.likes : '';
    var collects = stateData ? stateData.collects : '';
    var comments = stateData ? stateData.comments : '';
    var published = stateData ? stateData.publishedAt : '';
    if (!title) {
      title = pick(['#detail-title', '.note-content .title', '.note-content #detail-title', '.note-header .title', 'h1']);
    }
    if (!title) {
      title = meta('og:title').replace(/\s*[-–—]\s*小红书.*$/, '');
    }
    if (!desc) {
      desc = pick(['#detail-desc .note-text', '#detail-desc', '.note-text', '.note-content .desc', '.desc', '.note-detail .content']);
    }
    if (!desc) desc = meta('og:description');
    if (!images.length) {
      var imageSelectors = [
        '.swiper-slide img',
        '.note-slider img',
        '.swiper-wrapper img',
        '.image-container img',
        '.note-content img',
        '.media-container img'
      ];
      for (var si = 0; si < imageSelectors.length; si++) {
        var imgs = document.querySelectorAll(imageSelectors[si]);
        for (var i = 0; i < imgs.length; i++) {
          var im = imgs[i];
          var src = imageUrl(String(im.currentSrc || im.src || im.getAttribute('data-src') || ''));
          addImage(images, src);
        }
        if (images.length) break;
      }
      if (!images.length) addImage(images, meta('og:image'));
    }
    if (!author) {
      author = pick(['.author-container .name', '.author-wrapper .name', '.author-container .username', '.author-wrapper .username', '.author .name', '.username']);
    }
    if (!avatar) {
      var avatarEl = document.querySelector('.author-container img, .author-wrapper img, .author-info img, .avatar img');
      if (avatarEl) avatar = imageUrl(String(avatarEl.currentSrc || avatarEl.src || ''));
    }
    if (!likes) likes = countText(pick(['.like-wrapper .count', '.engage-bar .like .count', '.interact-container .like .count', '[class*="like"] [class*="count"]']));
    if (!collects) collects = countText(pick(['.collect-wrapper .count', '.engage-bar .collect .count', '.interact-container .collect .count', '[class*="collect"] [class*="count"]']));
    if (!comments) comments = countText(pick(['.chat-wrapper .count', '.engage-bar .chat .count', '.interact-container .chat .count', '[class*="comment"] [class*="count"]']));
    if (!published) published = pick(['.date', '.bottom-container .date', '.note-date', '.publish-time']);
    if (title || desc || images.length) {
      return JSON.stringify({
        state: 'ok',
        title: title,
        desc: desc,
        images: images,
        authorName: author,
        authorAvatar: avatar,
        likes: countText(likes),
        collects: countText(collects),
        comments: countText(comments),
        publishedAt: published,
        href: href
      });
    }
    var hasCaptcha = !!document.querySelector('.captcha, .captcha-widget, #captcha, .sec-captcha, iframe[src*="captcha"], [class*="captcha"]');
    if (/\/404\/sec_|\/captcha|web-login\/captcha|website-login\/captcha/i.test(href) || hasCaptcha) {
      return JSON.stringify({ state: 'risk' });
    }
    if (/^(安全验证|请完成安全验证|访问频繁|网络环境存在风险)/.test(titleTag.trim()) && /安全验证|验证码|访问频繁/.test(titleTag)) {
      return JSON.stringify({ state: 'risk' });
    }
    if (/\/login/i.test(href)) {
      return JSON.stringify({ state: 'notLoggedIn' });
    }
    return JSON.stringify({ state: 'ok' });
  } catch (e) {
    return JSON.stringify({ state: 'error' });
  }
})()
''';
}

class _CachedAccount {
  const _CachedAccount(this.account, this.at);

  final XiaohongshuWebAccount account;
  final DateTime at;
}
