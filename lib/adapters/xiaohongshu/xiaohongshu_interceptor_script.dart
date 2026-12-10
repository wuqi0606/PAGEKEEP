/// 小红书 WebView 页面内拦截脚本（注入到页面执行的 JavaScript 源码）。
///
/// 从 `poc/xiaohongshu-webview/interceptor.js`（#1 已实测：离线夹具截到 XHR+fetch、
/// 解析出 2 条笔记、写触发 success=true）移植为 Dart 常量字符串，宿主把它注入
/// WebView 后，页面自己发的 `/api/sns/web/v1/*` 请求会被截下来经 `bridge` 上报。
///
/// 设计约束（poc 第七节维护风险）：
/// - 不实现 x-s/x-t 签名，复用页面自己的签名与登录态；
/// - 所有 hook 包 try/catch，拦截器永远不影响页面运行；
/// - 兼容 Android WebView（addJavascriptInterface 注入 window.XhsCollectorBridge）、
///   ReactNativeWebView 与纯浏览器调试（dump 读取）。
///
/// 本文件是纯常量，不含 Dart 逻辑；报文解析逻辑在 [XhsInterceptor]（纯 Dart，可单测）。
library;

/// 注入脚本的完整源码。
const String kXhsInterceptorScript = '''
(function () {
  if (window.__XHS_COLLECTOR__) return;
  var API_PREFIX = '/api/sns/web/v1/';
  var MAX_RECORDS = 300;
  var records = [];
  var active = true;

  function normalizeUrl(u) {
    try {
      return String(u).split('?')[0];
    } catch (e) {
      return '';
    }
  }

  function push(kind, method, url, status, body) {
    if (!active) return;
    try {
      if (normalizeUrl(url).indexOf(API_PREFIX) === -1) return;
      records.push({
        kind: kind,
        method: method || 'GET',
        path: normalizeUrl(url),
        status: status,
        at: Date.now(),
        body: typeof body === 'string' ? body.slice(0, 200000) : body,
      });
      if (records.length > MAX_RECORDS) records.shift();
      bridge('record', records[records.length - 1]);
    } catch (e) {
      /* 拦截器永远不能影响页面 */
    }
  }

  // 原生桥：Android 用 addJavascriptInterface 注入 window.XhsCollectorBridge
  function bridge(type, payload) {
    try {
      var msg = JSON.stringify({ type: type, payload: payload });
      if (window.XhsCollectorBridge && window.XhsCollectorBridge.postMessage) window.XhsCollectorBridge.postMessage(msg);
      if (window.ReactNativeWebView && window.ReactNativeWebView.postMessage) window.ReactNativeWebView.postMessage(msg);
    } catch (e) {}
  }

  // ---- XHR ----
  var XHR = window.XMLHttpRequest;
  if (XHR && XHR.prototype) {
    var rawOpen = XHR.prototype.open;
    var rawSend = XHR.prototype.send;
    XHR.prototype.open = function (method, url) {
      this.__xhs = { method: method, url: String(url) };
      return rawOpen.apply(this, arguments);
    };
    XHR.prototype.send = function () {
      var self = this;
      var info = this.__xhs;
      if (info) {
        this.addEventListener('loadend', function () {
          var text = '';
          try {
            text = self.responseText || '';
          } catch (e) {}
          push('xhr', info.method, self.responseURL || info.url, self.status, text);
        });
      }
      return rawSend.apply(this, arguments);
    };
  }

  // ---- fetch ----
  var rawFetch = window.fetch;
  if (typeof rawFetch === 'function') {
    window.fetch = function (input, init) {
      var url = typeof input === 'string' ? input : (input && input.url) || '';
      var method = (init && init.method) || (input && input.method) || 'GET';
      var p = rawFetch.apply(this, arguments);
      try {
        p.then(function (res) {
          res
            .clone()
            .text()
            .then(function (text) {
              push('fetch', method, res.url || url, res.status, text);
            })
            .catch(function () {});
        }).catch(function () {});
      } catch (e) {}
      return p;
    };
  }

  // ---- 读页面登录态：user.loggedIn（第八节实测口径）----
  function readLoginState() {
    try {
      var s = window.__INITIAL_STATE__ || {};
      var u = s.user || {};
      var l = s.login || {};
      var id = (u.userInfo && (u.userInfo.user_id || u.userInfo.userId)) || '';
      return JSON.stringify({
        loggedIn: u.loggedIn === true,
        userId: String(id || ''),
        inAntiSpamChecking: l.inAntiSpamChecking === true,
      });
    } catch (e) {
      return JSON.stringify({ loggedIn: false, userId: '', inAntiSpamChecking: false, error: String(e) });
    }
  }

  // ---- 写操作：按可见文字找按钮点（只读适配器 v0.1 不调用，保留与 POC 对齐）----
  function clickByText(words) {
    var nodes = document.querySelectorAll('button, [role="button"], [class*="like"], [class*="collect"], [class*="interact"]');
    for (var i = 0; i < nodes.length; i++) {
      var t = (nodes[i].textContent || '').trim();
      for (var j = 0; j < words.length; j++) {
        if (t === words[j] || t.indexOf(words[j]) !== -1) {
          nodes[i].click();
          return { ok: true, matched: words[j], text: t.slice(0, 32) };
        }
      }
    }
    return { ok: false, matched: null, text: '' };
  }

  window.__XHS_COLLECTOR__ = {
    version: 1,
    start: function () {
      active = true;
    },
    stop: function () {
      active = false;
    },
    dump: function () {
      return JSON.stringify(records.slice());
    },
    clear: function () {
      records.length = 0;
    },
    loginState: function () {
      return readLoginState();
    },
    triggerCollect: function () {
      return JSON.stringify(clickByText(['收藏', '已收藏', '取消收藏']));
    },
    triggerLike: function () {
      return JSON.stringify(clickByText(['点赞', '已赞', '取消点赞', '赞']));
    },
    lastStatus: function () {
      var last = records[records.length - 1];
      if (!last) return JSON.stringify(null);
      var ok = null;
      try {
        ok = JSON.parse(last.body).success === true;
      } catch (e) {}
      return JSON.stringify({ path: last.path, method: last.method, status: last.status, success: ok });
    },
  };
  bridge('ready', { version: 1 });
})();
''';
