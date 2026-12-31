/// 知乎正文 HTML → 统一内容块。
///
/// 知乎 API 返回的是富文本 HTML。这里用 HTML DOM 解析器遍历节点，
/// 只保留阅读所需的结构（段落、标题、图片、引用、代码、列表、分割线），
/// 丢弃脚本、样式、广告与未知容器，避免把任意 HTML 直接塞进 Flutter 渲染树。
library;

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

import 'package:bookmarkhub_android/domain/content/content_document.dart';

class ZhihuHtmlParser {
  const ZhihuHtmlParser._();

  static List<ContentBlock> parse(String html) {
    if (html.trim().isEmpty) return const <ContentBlock>[];
    final dom.DocumentFragment fragment = html_parser.parseFragment(html);
    final _BlockBuilder builder = _BlockBuilder();
    builder.walk(fragment.nodes);
    builder.flush();
    return builder.blocks;
  }
}

class _InlineStyle {
  const _InlineStyle({
    this.bold = false,
    this.italic = false,
    this.code = false,
    this.href,
  });

  final bool bold;
  final bool italic;
  final bool code;
  final String? href;

  _InlineStyle merge({bool? bold, bool? italic, bool? code, String? href}) =>
      _InlineStyle(
        bold: bold ?? this.bold,
        italic: italic ?? this.italic,
        code: code ?? this.code,
        href: href ?? this.href,
      );
}

class _BlockBuilder {
  final List<ContentBlock> blocks = <ContentBlock>[];
  final List<ContentSpan> _inline = <ContentSpan>[];

  void walk(List<dom.Node> nodes) {
    for (final dom.Node node in nodes) {
      _visit(node);
    }
  }

  void _visit(dom.Node node) {
    if (node is dom.Text) {
      _appendText(node.data, const _InlineStyle());
      return;
    }
    if (node is! dom.Element) return;
    final String tag = node.localName ?? '';
    if (_skipTags.contains(tag)) return;

    switch (tag) {
      case 'br':
        _appendSpan(const ContentSpan(text: '\n'));
        return;
      case 'img':
        flush();
        final ImageBlock? image = _imageBlock(node);
        if (image != null) blocks.add(image);
        return;
      case 'hr':
        flush();
        blocks.add(const DividerBlock());
        return;
      case 'h1':
      case 'h2':
      case 'h3':
      case 'h4':
      case 'h5':
      case 'h6':
        flush();
        final String text = _normalizedText(node);
        if (text.isNotEmpty) {
          final int level = int.tryParse(tag.substring(1)) ?? 2;
          blocks.add(HeadingBlock(text: text, level: level.clamp(2, 4)));
        }
        return;
      case 'blockquote':
        flush();
        final String quoteText = _normalizedText(node);
        if (quoteText.isNotEmpty) {
          blocks.add(
            QuoteBlock(spans: <ContentSpan>[ContentSpan(text: quoteText)]),
          );
        }
        return;
      case 'pre':
        flush();
        final String code = node.text.replaceAll('\r\n', '\n').trim();
        if (code.isNotEmpty) {
          blocks.add(CodeBlock(text: code, language: _codeLanguage(node)));
        }
        return;
      case 'ul':
      case 'ol':
        flush();
        final List<String> items = <String>[];
        for (final dom.Element li in node.querySelectorAll('li')) {
          final String item = _normalizedText(li);
          if (item.isNotEmpty) items.add(item);
        }
        if (items.isNotEmpty) {
          blocks.add(ListBlock(items: items, ordered: tag == 'ol'));
        }
        return;
      case 'figure':
        flush();
        _addFigure(node);
        return;
      case 'table':
        flush();
        final String tableText = _normalizedText(node);
        if (tableText.isNotEmpty) {
          blocks.add(
            ParagraphBlock(<ContentSpan>[ContentSpan(text: tableText)]),
          );
        }
        return;
      case 'p':
      case 'div':
      case 'section':
      case 'article':
      case 'main':
      case 'header':
      case 'footer':
      case 'aside':
      case 'body':
        flush();
        walk(node.nodes);
        flush();
        return;
      default:
        if (_inlineTags.contains(tag)) {
          _collectInline(node, const _InlineStyle());
        } else {
          flush();
          walk(node.nodes);
          flush();
        }
        return;
    }
  }

  void _addFigure(dom.Element figure) {
    final dom.Element? img = figure.querySelector('img');
    final dom.Element? captionEl = figure.querySelector('figcaption');
    final String? caption = captionEl == null
        ? null
        : _normalizedText(captionEl);
    if (img != null) {
      final ImageBlock? image = _imageBlock(img, caption: caption);
      if (image != null) blocks.add(image);
    } else {
      final String text = _normalizedText(figure);
      if (text.isNotEmpty) {
        blocks.add(ParagraphBlock(<ContentSpan>[ContentSpan(text: text)]));
      }
    }
  }

  ImageBlock? _imageBlock(dom.Element img, {String? caption}) {
    String? url;
    for (final String key in <String>[
      'data-original',
      'data-actualsrc',
      'data-src',
      'src',
    ]) {
      final String? raw = img.attributes[key]?.trim();
      if (raw == null || raw.isEmpty || raw.startsWith('data:')) continue;
      url = _normalizeUrl(raw);
      if (url != null) break;
    }
    if (url == null) return null;
    return ImageBlock(
      url: url,
      width: _parseDouble(
        img.attributes['data-rawwidth'] ?? img.attributes['width'],
      ),
      height: _parseDouble(
        img.attributes['data-rawheight'] ?? img.attributes['height'],
      ),
      caption: caption == null || caption.isEmpty ? null : caption,
    );
  }

  String? _codeLanguage(dom.Element pre) {
    final dom.Element? code = pre.querySelector('code');
    final String cls =
        (code?.attributes['class'] ?? pre.attributes['class']) ?? '';
    for (final String token in cls.split(' ')) {
      if (token.startsWith('language-')) {
        return token.substring('language-'.length);
      }
    }
    return null;
  }

  void _collectInline(dom.Element el, _InlineStyle style) {
    final String tag = el.localName ?? '';
    if (_skipTags.contains(tag)) return;
    if (tag == 'br') {
      _appendSpan(ContentSpan(text: '\n', bold: style.bold));
      return;
    }
    if (tag == 'img') return;
    _InlineStyle next = style;
    if (tag == 'b' || tag == 'strong') next = next.merge(bold: true);
    if (tag == 'i' || tag == 'em') next = next.merge(italic: true);
    if (tag == 'code') next = next.merge(code: true);
    if (tag == 'a') {
      final String? href = _normalizeUrl(el.attributes['href']?.trim());
      if (href != null && !href.startsWith('javascript:')) {
        next = next.merge(href: href);
      }
    }
    for (final dom.Node child in el.nodes) {
      if (child is dom.Text) {
        _appendText(child.data, next);
      } else if (child is dom.Element) {
        _collectInline(child, next);
      }
    }
  }

  void _appendText(String raw, _InlineStyle style) {
    final String text = raw.replaceAll(RegExp(r'\s+'), ' ');
    if (text.trim().isEmpty) {
      // 多个空白只保留一个空格，且不放在段落开头。
      if (_inline.isNotEmpty &&
          !_inline.last.text.endsWith(' ') &&
          !_inline.last.text.endsWith('\n')) {
        _appendSpan(
          ContentSpan(
            text: ' ',
            bold: style.bold,
            italic: style.italic,
            code: style.code,
            href: style.href,
          ),
        );
      }
      return;
    }
    _appendSpan(
      ContentSpan(
        text: text,
        bold: style.bold,
        italic: style.italic,
        code: style.code,
        href: style.href,
      ),
    );
  }

  void _appendSpan(ContentSpan span) {
    if (span.text.isEmpty) return;
    if (_inline.isNotEmpty) {
      final ContentSpan last = _inline.last;
      if (last.bold == span.bold &&
          last.italic == span.italic &&
          last.code == span.code &&
          last.href == span.href &&
          !last.text.endsWith('\n') &&
          !span.text.startsWith('\n')) {
        _inline[_inline.length - 1] = ContentSpan(
          text: '${last.text}${span.text}',
          bold: last.bold,
          italic: last.italic,
          code: last.code,
          href: last.href,
        );
        return;
      }
    }
    _inline.add(span);
  }

  void flush() {
    if (_inline.isEmpty) return;
    final List<ContentSpan> spans = _trimSpans(_inline);
    _inline.clear();
    if (spans.any((ContentSpan span) => span.text.trim().isNotEmpty)) {
      blocks.add(ParagraphBlock(spans));
    }
  }

  List<ContentSpan> _trimSpans(List<ContentSpan> input) {
    final List<ContentSpan> spans = List<ContentSpan>.from(input);
    if (spans.isEmpty) return spans;
    final ContentSpan first = spans.first;
    final String firstText = first.text.replaceFirst(RegExp(r'^\s+'), '');
    spans[0] = ContentSpan(
      text: firstText,
      bold: first.bold,
      italic: first.italic,
      code: first.code,
      href: first.href,
    );
    final ContentSpan last = spans.last;
    final String lastText = last.text.replaceFirst(RegExp(r'\s+$'), '');
    spans[spans.length - 1] = ContentSpan(
      text: lastText,
      bold: last.bold,
      italic: last.italic,
      code: last.code,
      href: last.href,
    );
    return spans.where((ContentSpan span) => span.text.isNotEmpty).toList();
  }

  String _normalizedText(dom.Element el) =>
      el.text.replaceAll(RegExp(r'\s+'), ' ').trim();

  String? _normalizeUrl(String? raw) {
    if (raw == null) return null;
    final String value = raw.trim();
    if (value.isEmpty) return null;
    if (value.startsWith('//')) return 'https:$value';
    if (value.startsWith('http://') || value.startsWith('https://')) {
      return value;
    }
    if (value.startsWith('/')) return 'https://www.zhihu.com$value';
    return null;
  }

  double? _parseDouble(String? raw) {
    if (raw == null) return null;
    final double? value = double.tryParse(raw.trim());
    return value != null && value > 0 ? value : null;
  }

  static const Set<String> _skipTags = <String>{
    'script',
    'style',
    'noscript',
    'svg',
    'iframe',
    'video',
    'audio',
    'canvas',
  };

  static const Set<String> _inlineTags = <String>{
    'a',
    'b',
    'strong',
    'i',
    'em',
    'code',
    'span',
    'u',
    'del',
    's',
    'sup',
    'sub',
    'mark',
    'small',
    'font',
    'label',
  };
}
