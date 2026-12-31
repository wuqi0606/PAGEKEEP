import 'dart:convert';
import 'package:bookmarkhub_android/domain/platform/platform.dart';

/// 平台显示名（与 #142 的 platform 枚举对应）。
String platformLabel(String platform) {
  switch (platform) {
    case platformBilibili:
      return 'B站';
    case platformZhihu:
      return '知乎';
    case 'xiaohongshu':
      return '小红书';
    case 'xiaoheihe':
      return '小黑盒';
    case 'tieba':
      return '贴吧';
    case 'browser':
      return '手动添加';
  }
  return '手动添加';
}

/// 可选的平台（#199 §3.1 的五家 + browser）。
const List<String> linkAddPlatforms = <String>[
  platformBilibili,
  platformZhihu,
  'xiaohongshu',
  'xiaoheihe',
  'tieba',
  'browser',
];

// ── 链接提取与规范化（#199 §2 / §5）────────────────────────────────

/// 链接提取正则：中文标点与书名号是最可靠的断点。
final RegExp _urlPattern = RegExp(r'''https?://[^\s，。；、）】"'<>《》]+''');

/// 要整键删掉的追踪参数（#199 §5.1 第 5 步）。
const Set<String> _trackingKeys = <String>{
  'utm_source',
  'utm_medium',
  'utm_campaign',
  'utm_content',
  'utm_term',
  'spm',
  'scm',
  'from',
  'from_source',
  'share_source',
  'share_medium',
  'share_plat',
  'share_token',
  'share_id',
  'vd_source',
  'bsource',
  'fbclid',
  'gclid',
  'msclkid',
  '_t',
  'refer_from',
  'referer',
  'is_story_h5',
  'appuid',
  'xsec_token',
  'xsec_source',
};

/// 从粘贴内容里取出**第一个**链接（#199 §2.2）。
///
/// 取不出返回 null；取到的不是 http(s) 返回空串（调用方据此提示
/// `link.add.not_http`）。
String? extractFirstUrl(String text) {
  final RegExpMatch? match = _urlPattern.firstMatch(text);
  if (match == null) return null;
  String url = match.group(0) ?? '';
  // 末尾的半角标点可能是句子标点，不是链接的一部分。
  while (url.isNotEmpty &&
      (url.endsWith(')') ||
          url.endsWith(']') ||
          url.endsWith('.') ||
          url.endsWith(',') ||
          url.endsWith('。'))) {
    url = url.substring(0, url.length - 1);
  }
  return url;
}

/// URL 规范化八步（#199 §5.1）。
String normalizeUrl(String raw) {
  final Uri uri = Uri.parse(raw.trim());
  final String scheme = uri.scheme.toLowerCase();
  String authority = uri.host.toLowerCase();
  if (uri.hasPort && uri.port != (scheme == 'https' ? 443 : 80)) {
    authority = '$authority:${uri.port}';
  }
  if (authority.startsWith('www.')) authority = authority.substring(4);

  final List<String> parts = uri.query.isEmpty
      ? <String>[]
      : uri.query.split('&');
  final List<String> kept = <String>[];
  for (final String part in parts) {
    if (part.isEmpty) continue;
    final int eq = part.indexOf('=');
    final String name = eq < 0 ? part : part.substring(0, eq);
    if (_trackingKeys.contains(name.toLowerCase())) continue;
    kept.add(part);
  }
  // 剩余参数按参数名升序重排（值不变）——只为了稳定比较。
  kept.sort((String a, String b) => _paramName(a).compareTo(_paramName(b)));

  String path = uri.path;
  if (path.length > 1 && path.endsWith('/')) {
    path = path.substring(0, path.length - 1);
  }
  final StringBuffer buffer = StringBuffer('$scheme://$authority$path');
  if (kept.isNotEmpty) buffer.write('?${kept.join('&')}');
  return buffer.toString();
}

String _paramName(String part) {
  final int eq = part.indexOf('=');
  return eq < 0 ? part : part.substring(0, eq);
}

// ── SHA-1（书签 nativeId 用规范化 URL 的 SHA-1 前 16 位）──────────

/// SHA-1 摘要（十六进制小写）。
///
/// 自带实现而不引 `package:crypto`：那个包当前只是传递依赖、本卡写域不含
/// `pubspec.yaml`，直接 import 一个未声明的依赖不稳。
String sha1Hex(String input) {
  final List<int> bytes = utf8.encode(input);
  final int bitLength = bytes.length * 8;
  final List<int> data = List<int>.of(bytes)..add(0x80);
  while (data.length % 64 != 56) {
    data.add(0);
  }
  for (int i = 7; i >= 0; i--) {
    data.add((bitLength >> (8 * i)) & 0xff);
  }

  int h0 = 0x67452301;
  int h1 = 0xefcdab89;
  int h2 = 0x98badcfe;
  int h3 = 0x10325476;
  int h4 = 0xc3d2e1f0;

  final List<int> w = List<int>.filled(80, 0);
  for (int chunk = 0; chunk < data.length; chunk += 64) {
    for (int i = 0; i < 16; i++) {
      final int offset = chunk + i * 4;
      w[i] =
          (data[offset] << 24) |
          (data[offset + 1] << 16) |
          (data[offset + 2] << 8) |
          data[offset + 3];
    }
    for (int i = 16; i < 80; i++) {
      w[i] = _rotl(w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16], 1);
    }
    int a = h0;
    int b = h1;
    int c = h2;
    int d = h3;
    int e = h4;
    for (int i = 0; i < 80; i++) {
      int f;
      int k;
      if (i < 20) {
        f = (b & c) | (~b & d);
        k = 0x5a827999;
      } else if (i < 40) {
        f = b ^ c ^ d;
        k = 0x6ed9eba1;
      } else if (i < 60) {
        f = (b & c) | (b & d) | (c & d);
        k = 0x8f1bbcdc;
      } else {
        f = b ^ c ^ d;
        k = 0xca62c1d6;
      }
      final int temp = (_rotl(a, 5) + f + e + k + w[i]) & 0xffffffff;
      e = d;
      d = c;
      c = _rotl(b, 30);
      b = a;
      a = temp;
    }
    h0 = (h0 + a) & 0xffffffff;
    h1 = (h1 + b) & 0xffffffff;
    h2 = (h2 + c) & 0xffffffff;
    h3 = (h3 + d) & 0xffffffff;
    h4 = (h4 + e) & 0xffffffff;
  }
  return [
    h0,
    h1,
    h2,
    h3,
    h4,
  ].map((int value) => value.toRadixString(16).padLeft(8, '0')).join();
}

int _rotl(int value, int bits) =>
    ((value << bits) | (value >> (32 - bits))) & 0xffffffff;

// ── 平台识别（#199 §3.1）────────────────────────────────────────

/// 识别结果：平台 + 平台内 id。
class LinkPlatformMatch {
  const LinkPlatformMatch({required this.platform, required this.nativeId});

  final String platform;
  final String nativeId;

  /// 是否认出了具体平台（不是 browser）。
  bool get recognized => platform != 'browser';
}

/// 按**指定平台**的规则从 URL 取平台内 id（#199 §3.1「从 URL 取 nativeId 的规则」列）。
///
/// 关键点：**id 规则按路径形状判，不按域名判。**
/// 所以把一条 B站链接改成知乎时，会去看路径里有没有 `answer/{id}` 或 `p/{id}`；
/// 没有就按 #199 的兜底用 URL 哈希——**不会留下旧平台的 BV 号**。
String nativeIdForPlatform(String normalizedUrl, String platform) {
  final Uri uri = Uri.parse(normalizedUrl);
  final List<String> segments = uri.pathSegments;
  String? fromPath;
  switch (platform) {
    case platformBilibili:
      fromPath = _segmentAfter(segments, 'video');
      break;
    case platformZhihu:
      fromPath =
          _segmentAfter(segments, 'answer') ?? _segmentAfter(segments, 'p');
      break;
    case 'xiaohongshu':
      fromPath =
          _segmentAfter(segments, 'explore') ?? _segmentAfter(segments, 'item');
      break;
    case 'xiaoheihe':
      fromPath = _segmentAfter(segments, 'link');
      break;
    case 'tieba':
      fromPath = _segmentAfter(segments, 'p');
      break;
  }
  if (fromPath != null && fromPath.isNotEmpty) return fromPath;
  // 该平台的路径形状对不上 → 按 #199 §3.1 的兜底用 URL 哈希。
  return sha1Hex(normalizedUrl).substring(0, 16);
}

/// 按域名与路径特征认出平台与平台内 id。
LinkPlatformMatch detectPlatform(String normalizedUrl) {
  final Uri uri = Uri.parse(normalizedUrl);
  final String host = uri.host.toLowerCase();

  String? matched;
  if (host == 'bilibili.com' ||
      host.endsWith('.bilibili.com') ||
      host == 'b23.tv') {
    matched = platformBilibili;
  } else if (host == 'zhihu.com' ||
      host.endsWith('.zhihu.com') ||
      host == 'link.zhihu.com') {
    matched = platformZhihu;
  } else if (host == 'xiaohongshu.com' ||
      host.endsWith('.xiaohongshu.com') ||
      host == 'xhslink.com') {
    matched = 'xiaohongshu';
  } else if (host == 'xiaoheihe.cn' || host.endsWith('.xiaoheihe.cn')) {
    matched = 'xiaoheihe';
  } else if (host == 'tieba.baidu.com') {
    matched = 'tieba';
  }

  if (matched == null) {
    return LinkPlatformMatch(
      platform: 'browser',
      nativeId: nativeIdForPlatform(normalizedUrl, 'browser'),
    );
  }
  return LinkPlatformMatch(
    platform: matched,
    nativeId: nativeIdForPlatform(normalizedUrl, matched),
  );
}

String? _segmentAfter(List<String> segments, String name) {
  final int index = segments.indexOf(name);
  if (index < 0 || index + 1 >= segments.length) return null;
  final String value = segments[index + 1];
  return value.isEmpty ? null : value;
}

// ── 标题候选（#199 §4.1 第 ① 档）───────────────────────────────

/// 分享文本里链接**之前**的文字，作为标题候选。
///
/// 从分享文本里截出来的文字是**猜的**，所以调用方要同时打「标题待补」标记。
String? titleCandidateFromShareText(String text, String url) {
  final int index = text.indexOf(url);
  if (index < 0) return null;
  String candidate = text.substring(0, index).trim();
  if (candidate.isEmpty) return null;
  // 竖线前部分（分享文本常见「标题｜作者」写法）。
  final int bar = candidate.indexOf('｜');
  if (bar >= 0) candidate = candidate.substring(0, bar);
  final int pipe = candidate.indexOf('|');
  if (pipe >= 0) candidate = candidate.substring(0, pipe);
  candidate = candidate.trim();
  if (candidate.isEmpty) return null;
  // 引导语不是标题。
  for (final String prefix in const <String>[
    '复制此链接',
    '点击链接',
    '打开APP',
    '打开App',
    '下载',
    '复制链接',
    '长按复制',
  ]) {
    if (candidate.startsWith(prefix)) return null;
  }
  if (candidate.length > 80) candidate = candidate.substring(0, 80);
  return candidate;
}
