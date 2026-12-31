import 'dart:convert';

import 'package:bookmarkhub_android/domain/content/content_document.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ContentDocument JSON 往返保留全部内容块与可选字段', () {
    const ContentDocument doc = ContentDocument(
      platform: 'zhihu',
      contentType: 'answer',
      title: '完整内容',
      author: ContentAuthor(
        name: '作者',
        headline: '签名',
        avatarUrl: 'https://pic.example.com/avatar.jpg',
        url: 'https://www.zhihu.com/people/author',
      ),
      metrics: ContentMetrics(voteCount: 12, commentCount: 3),
      blocks: <ContentBlock>[
        ParagraphBlock(<ContentSpan>[
          ContentSpan(text: '普通'),
          ContentSpan(text: '加粗', bold: true),
          ContentSpan(text: '斜体', italic: true),
          ContentSpan(text: '代码', code: true),
          ContentSpan(text: '链接', href: 'https://example.com'),
        ]),
        HeadingBlock(text: '小标题', level: 3),
        QuoteBlock(spans: <ContentSpan>[ContentSpan(text: '引用')]),
        ImageBlock(
          url: 'https://pic.example.com/a.jpg',
          width: 640,
          height: 480,
          caption: '图注',
        ),
        CodeBlock(text: 'void main() {}', language: 'dart'),
        ListBlock(items: <String>['一', '二'], ordered: true),
        DividerBlock(),
      ],
      sourceUrl: 'https://www.zhihu.com/question/1/answer/2',
      publishedAt: '2026-12-29T10:00:00Z',
      updatedAt: '2026-12-30T10:00:00Z',
      contentStatus: 'full',
      fetchedAt: '2026-12-30T11:00:00Z',
    );

    final Map<String, dynamic> encoded =
        jsonDecode(jsonEncode(doc.toJson())) as Map<String, dynamic>;
    final ContentDocument restored = ContentDocument.fromJson(encoded);

    expect(restored.toJson(), doc.toJson());
    expect(restored.title, '完整内容');
    expect(restored.author.name, '作者');
    expect(restored.author.avatarUrl, 'https://pic.example.com/avatar.jpg');
    expect(restored.metrics.voteCount, 12);
    expect(restored.metrics.commentCount, 3);
    expect(restored.publishedAt, '2026-12-29T10:00:00Z');
    expect(restored.fetchedAt, '2026-12-30T11:00:00Z');
    expect(restored.blocks, hasLength(7));
    expect(
      restored.blocks.whereType<ParagraphBlock>().single.spans[1].bold,
      isTrue,
    );
    expect(restored.blocks.whereType<HeadingBlock>().single.level, 3);
    expect(restored.blocks.whereType<ImageBlock>().single.width, 640);
    expect(restored.blocks.whereType<CodeBlock>().single.language, 'dart');
    expect(restored.blocks.whereType<ListBlock>().single.ordered, isTrue);
    expect(restored.blocks.whereType<DividerBlock>(), hasLength(1));
  });

  test('旧缓存缺少可选字段时按默认值读取', () {
    final ContentDocument doc = ContentDocument.fromJson(<String, dynamic>{
      'platform': 'zhihu',
      'title': '旧缓存',
      'author': 'bad-author',
      'metrics': <Object?>[],
      'blocks': <Object?>[
        <String, dynamic>{
          'type': 'paragraph',
          'spans': <Object?>[
            <String, dynamic>{'text': '旧段落'},
          ],
        },
        <String, dynamic>{'type': 'heading', 'text': '旧小标题'},
        <String, dynamic>{'type': 'image', 'url': 'https://example.com/a.jpg'},
        <String, dynamic>{
          'type': 'list',
          'items': <Object?>[1, '二'],
        },
        <String, dynamic>{'type': 'divider'},
      ],
    });

    expect(doc.contentType, 'link');
    expect(doc.contentStatus, 'full');
    expect(doc.sourceUrl, '');
    expect(doc.author.isEmpty, isTrue);
    expect(doc.metrics.isEmpty, isTrue);
    expect(doc.publishedAt, isNull);
    expect(doc.fetchedAt, isNull);
    expect(doc.blocks, hasLength(5));
    expect(
      doc.blocks.whereType<ParagraphBlock>().single.spans.single.text,
      '旧段落',
    );
    expect(doc.blocks.whereType<HeadingBlock>().single.level, 2);
    expect(
      doc.blocks.whereType<ImageBlock>().single.url,
      'https://example.com/a.jpg',
    );
    expect(doc.blocks.whereType<ListBlock>().single.items, <String>['1', '二']);
    expect(doc.blocks.whereType<ListBlock>().single.ordered, isFalse);
    expect(doc.blocks.whereType<DividerBlock>(), hasLength(1));
  });

  test('未知块类型回退为段落且忽略非对象块', () {
    final ContentDocument doc = ContentDocument.fromJson(<String, dynamic>{
      'platform': 'zhihu',
      'contentType': 'answer',
      'title': '兼容未知块',
      'blocks': <Object?>[
        <String, dynamic>{
          'type': 'video',
          'spans': <Object?>[
            <String, dynamic>{'text': '未知类型的正文'},
          ],
        },
        'not-a-block',
        42,
      ],
    });

    expect(doc.blocks, hasLength(1));
    final ParagraphBlock paragraph = doc.blocks.single as ParagraphBlock;
    expect(paragraph.spans.single.text, '未知类型的正文');
  });

  test('序列化省略默认样式与空可选字段，保持旧缓存形状', () {
    expect(const ContentSpan(text: '纯文本').toJson(), <String, Object?>{
      'text': '纯文本',
    });
    expect(
      const ContentSpan(text: '加粗', bold: true).toJson(),
      <String, Object?>{'text': '加粗', 'bold': true},
    );
    expect(const ContentSpan(text: '空链接', href: '').toJson(), <String, Object?>{
      'text': '空链接',
    });
    expect(const ContentAuthor(name: '作者').toJson(), <String, Object?>{
      'name': '作者',
      'headline': '',
    });
    expect(
      const ContentAuthor(
        name: '作者',
        headline: '签名',
        avatarUrl: '',
        url: 'https://example.com/u',
      ).toJson(),
      <String, Object?>{
        'name': '作者',
        'headline': '签名',
        'url': 'https://example.com/u',
      },
    );
    expect(const ContentMetrics().toJson(), <String, Object?>{});
    expect(
      const ContentMetrics(voteCount: 0, commentCount: 2).toJson(),
      <String, Object?>{'voteCount': 0, 'commentCount': 2},
    );
    expect(
      const ContentDocument(
        platform: 'zhihu',
        contentType: 'answer',
        title: '空文档',
      ).toJson(),
      <String, Object?>{
        'platform': 'zhihu',
        'contentType': 'answer',
        'title': '空文档',
        'author': <String, Object?>{'name': '', 'headline': ''},
        'metrics': <String, Object?>{},
        'blocks': <Object?>[],
        'sourceUrl': '',
        'contentStatus': 'full',
      },
    );
  });
}
