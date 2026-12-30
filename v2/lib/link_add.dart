import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'adapters.dart';
import 'models.dart';
import 'ui/theme/app_theme.dart';
import 'ui/theme/tokens.dart';
import 'ui/widgets/cmp.dart';

// ── 文案（按 #206 登记在 copy/ 里的 key 名引用，文本与 ui-strings.csv 一致）──

/// `link.add.title`：收藏箱入口按钮。
const String linkAddTitle = '添加链接';

/// `link.add.placeholder`：粘贴输入框占位。
const String linkAddPlaceholder = '粘贴链接，或直接粘贴平台的分享文本';

/// `link.add.no_url`：输入里没有链接。
const String linkAddNoUrl = '没有在这段文字里找到链接';

/// `link.add.not_http`：不是 http(s) 链接。
const String linkAddNotHttp = '只支持 http 或 https 链接';

/// `link.add.recognized`：识别出平台（{平台}）。
const String linkAddRecognized = '已识别为 {平台}';

/// `link.add.unrecognized`：认不出平台。
const String linkAddUnrecognized = '没识别出平台，已按「手动添加」保存';

/// `link.add.duplicate`：已经收藏过。
const String linkAddDuplicate = '这条已经在收藏箱里了';

/// `link.add.go_existing`：跳到已有条目。
const String linkAddGoExisting = '去看看';

/// `link.add.done`：添加完成（{title}）。
const String linkAddDone = '已添加：{title}';

/// `link.add.pending_title`：标题待补。
const String linkAddPendingTitle = '标题待补';

/// `item.placeholder_title`：标题占位。
const String itemPlaceholderTitle = '（无标题）';

/// `btn.cancel`：通用次按钮「取消」。
///
/// 按 #206 登记的 key 引用，不写局部字面量——界面上的字都要能在文案库里找到。
const String btnCancel = '取消';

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

  final List<String> parts =
      uri.query.isEmpty ? <String>[] : uri.query.split('&');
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
      w[i] = (data[offset] << 24) |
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
  return [h0, h1, h2, h3, h4]
      .map((int value) => value.toRadixString(16).padLeft(8, '0'))
      .join();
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

// ── 草稿与结果 ───────────────────────────────────────────────────

/// 一次手动添加的草稿（确认前可改平台）。
class LinkAddDraft {
  LinkAddDraft({
    required this.rawUrl,
    required this.url,
    required this.platform,
    required this.nativeId,
    this.title,
    this.titleIsGuess = false,
  });

  /// 用户粘贴的原文。
  final String rawUrl;

  /// 规范化后的 URL（落库用这个）。
  final String url;

  /// 平台标识。
  String platform;

  /// 平台内 id。
  String nativeId;

  /// 标题候选（可能为空）。
  String? title;

  /// 标题是不是猜的（分享文本里截的）——猜的要打「标题待补」标记。
  bool titleIsGuess;

  /// 内容去重键。
  String get contentKey => '$platform:$nativeId';

  /// 条目主键（schema：平台:平台内ID:bookmark）。
  String get id => '$platform:$nativeId:bookmark';

  /// 是否认出了具体平台（不是 browser）。
  bool get recognized => platform != 'browser';
}

/// 添加结果。
class LinkAddOutcome {
  const LinkAddOutcome.added(this.entry)
      : duplicate = false,
        error = null,
        existing = null;

  const LinkAddOutcome.duplicateEntry(this.existing)
      : duplicate = true,
        error = null,
        entry = null;

  const LinkAddOutcome.failed(this.error)
      : duplicate = false,
        entry = null,
        existing = null;

  final FavEntry? entry;
  final FavEntry? existing;
  final bool duplicate;
  final String? error;
}

/// 手动添加链接的存储（真实库）。
abstract class LinkAddRepository {
  /// 按内容去重键查已有条目（#199 §5.2 的第一重判定）。
  Future<FavEntry?> findByContentKey(String contentKey);

  /// 按规范化 URL 查已有条目（第二重判定）。
  Future<FavEntry?> findByUrl(String url);

  /// 写入一条书签条目，并记一个 `kind=manual` 的批次（#199 §7）。
  Future<FavEntry> insertBookmark(LinkAddDraft draft);
}

/// 手动添加的编排：识别 → 去重 → 入库。
class LinkAddService {
  LinkAddService(this.repository);

  final LinkAddRepository repository;

  /// 从粘贴内容解析出草稿（不写库）。
  ///
  /// 返回 null 表示**提取不到链接**；`LinkAddDraft` 里 `platform` 一定是
  /// 认出的平台或 `browser`（不静默按错平台存）。
  LinkAddDraft? parse(String pasted, {String? platformOverride}) {
    final String? url = extractFirstUrl(pasted);
    if (url == null) return null;
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      return null;
    }
    final String normalized = normalizeUrl(url);
    final LinkPlatformMatch match = detectPlatform(normalized);
    final String platform = platformOverride ?? match.platform;
    // 换了平台就按**那个平台**的 id 规则重算（id 是主键的一部分）。
    final String nativeId = nativeIdForPlatform(normalized, platform);
    final String? title = titleCandidateFromShareText(pasted, url);
    return LinkAddDraft(
      rawUrl: url,
      url: normalized,
      platform: platform,
      nativeId: nativeId,
      title: title,
      titleIsGuess: title != null,
    );
  }

  /// 确认添加：先查重，再写库。
  Future<LinkAddOutcome> add(LinkAddDraft draft) async {
    final FavEntry? sameKey =
        await repository.findByContentKey(draft.contentKey);
    if (sameKey != null) return LinkAddOutcome.duplicateEntry(sameKey);
    final FavEntry? sameUrl = await repository.findByUrl(draft.url);
    if (sameUrl != null) return LinkAddOutcome.duplicateEntry(sameUrl);
    try {
      final FavEntry entry = await repository.insertBookmark(draft);
      return LinkAddOutcome.added(entry);
    } catch (error) {
      return LinkAddOutcome.failed('$error');
    }
  }
}

// ── 添加链接对话框 ────────────────────────────────────────────────

/// 收藏箱的「添加链接」对话框。
class AddLinkDialog extends StatefulWidget {
  const AddLinkDialog({
    super.key,
    required this.service,
    this.onOpenExisting,
  });

  final LinkAddService service;

  /// 去重命中时点「去看看」：跳到那条已有条目（打开它的详情页）。
  final void Function(FavEntry? existing)? onOpenExisting;

  @override
  State<AddLinkDialog> createState() => _AddLinkDialogState();
}

class _AddLinkDialogState extends State<AddLinkDialog> {
  final TextEditingController _controller = TextEditingController();
  LinkAddDraft? _draft;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _recognize() {
    final String pasted = _controller.text.trim();
    if (pasted.isEmpty) {
      setState(() {
        _draft = null;
        _error = linkAddNoUrl;
      });
      return;
    }
    final String? url = extractFirstUrl(pasted);
    if (url == null) {
      setState(() {
        _draft = null;
        _error = linkAddNoUrl;
      });
      return;
    }
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      setState(() {
        _draft = null;
        _error = linkAddNotHttp;
      });
      return;
    }
    final LinkAddDraft? draft = widget.service.parse(pasted);
    if (draft == null) {
      setState(() {
        _draft = null;
        _error = linkAddNotHttp;
      });
      return;
    }
    setState(() {
      _draft = draft;
      _error = null;
    });
  }

  void _changePlatform(String platform) {
    final LinkAddDraft? draft = _draft;
    if (draft == null) return;
    // 换平台 → 按**那个平台**的 id 规则重算 id（id 是主键的一部分）。
    // 不能留着旧平台的 id 配新平台（#228 §2 / #199 §3.1）。
    final LinkAddDraft changed = LinkAddDraft(
      rawUrl: draft.rawUrl,
      url: draft.url,
      platform: platform,
      nativeId: nativeIdForPlatform(draft.url, platform),
      title: draft.title,
      titleIsGuess: draft.titleIsGuess,
    );
    setState(() => _draft = changed);
  }

  Future<void> _confirm() async {
    final LinkAddDraft? draft = _draft;
    if (draft == null || _busy) return;
    setState(() => _busy = true);
    final LinkAddOutcome outcome = await widget.service.add(draft);
    if (!mounted) return;
    setState(() => _busy = false);
    if (outcome.duplicate) {
      // 去重命中：给提示 + **一条可点的出路**（跳到那条已存在的条目）。
      // 只告知不给路，用户会以为系统卡住（#199 §5.2 / #228 §3）。
      final FavEntry? existing = outcome.existing;
      await showDialog<void>(
        context: context,
        builder: (BuildContext context) => AlertDialog(
          title: const Text(linkAddDuplicate),
          content: Text(existing?.title ?? ''),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                // 跳到那条已有条目的详情页。
                widget.onOpenExisting?.call(existing);
              },
              child: const Text(linkAddGoExisting),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(btnCancel),
            ),
          ],
        ),
      );
      return;
    }
    if (outcome.error != null) {
      setState(() => _error = outcome.error);
      return;
    }
    Navigator.of(context).pop(outcome.entry);
  }

  @override
  Widget build(BuildContext context) {
    final LinkAddDraft? draft = _draft;
    final bool hasUrl = draft != null;
    final CmpPalette p = cmpPaletteOf(context);
    return AlertDialog(
      title: Row(
        children: <Widget>[
          Icon(Icons.link_rounded, size: 22, color: p.primary),
          const SizedBox(width: AppSpacing.s2),
          const Expanded(child: Text(linkAddTitle)),
        ],
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TextField(
                controller: _controller,
                maxLines: 4,
                decoration: const InputDecoration(
                  hintText: linkAddPlaceholder,
                ),
                onChanged: (_) => _recognize(),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.s2),
                  child: CmpBanner(message: _error!, tone: CmpTone.danger),
                ),
              if (hasUrl)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.s3),
                  child: CmpSurface(
                    padding: const EdgeInsets.all(AppSpacing.s3),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        CmpStatusChip(
                          label: draft.recognized
                              ? linkAddRecognized.replaceAll(
                                  '{平台}', platformLabel(draft.platform))
                              : linkAddUnrecognized,
                          tone: draft.recognized
                              ? CmpTone.success
                              : CmpTone.neutral,
                        ),
                        const SizedBox(height: AppSpacing.s2),
                        DropdownButton<String>(
                          value: draft.platform,
                          isExpanded: true,
                          items: linkAddPlatforms
                              .map((String platform) =>
                                  DropdownMenuItem<String>(
                                    value: platform,
                                    child: Text(platformLabel(platform)),
                                  ))
                              .toList(),
                          onChanged: (String? value) {
                            if (value != null) _changePlatform(value);
                          },
                        ),
                        const SizedBox(height: AppSpacing.s2),
                        Text(
                          draft.title == null || draft.title!.isEmpty
                              ? '$itemPlaceholderTitle · $linkAddPendingTitle'
                              : '${draft.title} · $linkAddPendingTitle',
                          style: TextStyle(
                            fontSize: AppTextSize.bodySm,
                            color: p.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(btnCancel),
        ),
        FilledButton(
          key: const ValueKey<String>('add-link-confirm'),
          onPressed: hasUrl && !_busy ? _confirm : null,
          child: const Text(linkAddTitle),
        ),
      ],
    );
  }
}
