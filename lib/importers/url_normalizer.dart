/// URL 规范化与去重键。
///
/// 规范化目标：同一个页面经由不同导出方式（Chromium JSON / Netscape HTML）或带
/// 不同跟踪参数时，能算出一个稳定的去重键。规则逐条可测，见
/// `test/importers/url_normalizer_test.dart`。
///
/// 规则（v0.1）：
/// 1. 去掉首尾空白；scheme 与 host 转小写。
/// 2. 只接受 http / https；其余 scheme（`chrome://`、`javascript:`、`file:` 等）由
///    调用方记为跳过项，不生成条目。
/// 3. 去掉默认端口（http:80、https:443）。
/// 4. 去掉常见跟踪参数（`utm_*`、`fbclid`、`gclid`、`spm` 等），按名单匹配，参数名
///    不区分大小写。
/// 5. 剩余查询参数按「参数名、参数值」排序，便于跨导出方式对齐。
/// 6. 路径只有单个 `/` 时视为空路径，`https://a.com/` 与 `https://a.com` 同键。
/// 7. 存库的 URL 保留 `#fragment`；**去重键丢弃 fragment**（同一页面的不同锚点
///    视为同一条）。
library;

import 'sha1.dart';

/// 会被剥离的查询参数名（小写比较）。
///
/// 只放业界通用的投放/统计参数，不放业务参数，避免误伤真实区分页面的查询串。
const Set<String> trackingQueryParams = <String>{
  'utm_source',
  'utm_medium',
  'utm_campaign',
  'utm_term',
  'utm_content',
  'utm_id',
  'utm_source_platform',
  'utm_creative_format',
  'utm_marketing_tactic',
  'fbclid',
  'gclid',
  'gbraid',
  'wbraid',
  'msclkid',
  'dclid',
  'yclid',
  'mc_eid',
  'mc_cid',
  'igshid',
  'spm',
  'spm_id_from',
  'vd_source',
  'share_source',
  'share_medium',
  'from_source',
  '_hsenc',
  '_hsmi',
  'ref_src',
  'ref_url',
};

/// 判断一个原始链接是否可用于书签条目（http / https 且带主机名）。
bool isSupportedUrl(String raw) {
  final Uri? uri = Uri.tryParse(raw.trim());
  if (uri == null) {
    return false;
  }
  if (uri.scheme != 'http' && uri.scheme != 'https') {
    return false;
  }
  return uri.host.isNotEmpty;
}

/// 规范化 URL。不支持的 scheme 会抛 [FormatException]。
///
/// 返回值保留 fragment；去重时请用 [dedupeKey]。
String normalizeUrl(String raw) {
  final Uri uri = _parse(raw);
  return _build(uri, keepFragment: true);
}

/// 去重键：在 [normalizeUrl] 的基础上丢弃 fragment。
String dedupeKey(String raw) {
  final Uri uri = _parse(raw);
  return _build(uri, keepFragment: false);
}

/// 书签的平台内 ID：去重键的 SHA-1 前 16 位（`docs/item.schema.json` 约定）。
String nativeIdForUrl(String raw) {
  return sha1Hex(dedupeKey(raw)).substring(0, 16);
}

Uri _parse(String raw) {
  final String trimmed = raw.trim();
  if (trimmed.isEmpty) {
    throw const FormatException('空 URL');
  }
  final Uri? uri = Uri.tryParse(trimmed);
  if (uri == null) {
    throw FormatException('无法解析的 URL: $raw');
  }
  if (uri.scheme != 'http' && uri.scheme != 'https') {
    throw FormatException('不支持的 URL scheme: ${uri.scheme}');
  }
  if (uri.host.isEmpty) {
    throw FormatException('URL 缺少主机名: $raw');
  }
  return uri;
}

String _build(Uri uri, {required bool keepFragment}) {
  final String scheme = uri.scheme.toLowerCase();
  final String host = uri.host.toLowerCase();

  final StringBuffer out = StringBuffer()
    ..write(scheme)
    ..write('://');
  if (uri.userInfo.isNotEmpty) {
    out
      ..write(uri.userInfo)
      ..write('@');
  }
  out.write(host);

  if (uri.hasPort) {
    final bool isDefaultPort =
        (scheme == 'http' && uri.port == 80) ||
        (scheme == 'https' && uri.port == 443);
    if (!isDefaultPort) {
      out
        ..write(':')
        ..write(uri.port);
    }
  }

  final String path = uri.path == '/' ? '' : uri.path;
  out.write(path);

  final List<List<String>> pairs = _queryPairs(uri.query);
  if (pairs.isNotEmpty) {
    out
      ..write('?')
      ..write(
        pairs
            .map((List<String> p) => p[0] + (p[1].isEmpty ? '' : '=${p[1]}'))
            .join('&'),
      );
  }

  if (keepFragment && uri.fragment.isNotEmpty) {
    out
      ..write('#')
      ..write(uri.fragment);
  }
  return out.toString();
}

List<List<String>> _queryPairs(String query) {
  if (query.isEmpty) {
    return const <List<String>>[];
  }
  final List<List<String>> pairs = <List<String>>[];
  for (final String part in query.split('&')) {
    if (part.isEmpty) {
      continue;
    }
    final int eq = part.indexOf('=');
    final String name = eq < 0 ? part : part.substring(0, eq);
    final String value = eq < 0 ? '' : part.substring(eq + 1);
    if (trackingQueryParams.contains(name.toLowerCase())) {
      continue;
    }
    pairs.add(<String>[name, value]);
  }
  pairs.sort((List<String> a, List<String> b) {
    final int byName = a[0].compareTo(b[0]);
    return byName != 0 ? byName : a[1].compareTo(b[1]);
  });
  return pairs;
}
