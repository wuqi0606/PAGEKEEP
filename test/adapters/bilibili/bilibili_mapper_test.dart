import 'dart:convert';
import 'dart:io' as io;

import 'package:bookmark_hub/adapters/bilibili/bilibili_mapper.dart';
import 'package:bookmark_hub/adapters/bilibili/bilibili_types.dart';
import 'package:bookmark_hub/core/models/item.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _fixture(String name) => jsonDecode(
  io.File('test/adapters/bilibili/fixtures/$name').readAsStringSync(),
) as Map<String, Object?>;

List<Map<String, Object?>> _medias(String name) =>
    ((_fixture(name)['data']! as Map<String, Object?>)['medias']!
            as List<Object?>)
        .cast<Map<String, Object?>>();

List<Map<String, Object?>> _likeList(String name) =>
    ((_fixture(name)['data']! as Map<String, Object?>)['list']!
            as List<Object?>)
        .cast<Map<String, Object?>>();

void main() {
  group('收藏明细 → ItemDraft', () {
    late ItemDraft draft;

    setUpAll(() {
      draft = normalizeBilibiliItem(
        RawItem(
          source: RawItemSource.favorite,
          json: _medias('fav_items_page1.json').first,
        ),
        const SourceContext(
          source: RawItemSource.favorite,
          folderId: '4026748432',
          folderName: '默认收藏夹',
        ),
      );
    });

    test('标题、摘要、作者、BVID 映射正确', () {
      expect(draft.nativeId, 'BV1nB3u6tERu');
      expect(draft.title, '对华为半导体首席科学家廖恒的5小时访谈');
      expect(draft.summary, '一部昇腾史与全球芯片三十年');
      expect(draft.authorName, '张小珺商业访谈录');
    });

    test('封面从 http 升级为 https', () {
      expect(
        draft.coverUrl,
        'https://i2.hdslb.com/bfs/archive/6a30dcc8fb75605c281e7ccdfe5226446f7b5245.jpg',
      );
    });

    test('fav_time 秒级时间戳换算成 UTC，可信度为 exact', () {
      expect(draft.collectedAt, DateTime.utc(2026, 7, 27, 10, 3, 30));
      expect(draft.collectedAt!.isUtc, isTrue);
      expect(draft.timeConfidence, TimeConfidence.exact);
    });

    test('URL 与默认跳转链接都是标准网页地址', () {
      expect(draft.url, 'https://www.bilibili.com/video/BV1nB3u6tERu');
      expect(draft.jumpUrl, draft.url);
    });

    test('收藏夹信息来自上下文', () {
      expect(draft.sourceFolderId, '4026748432');
      expect(draft.sourceFolderName, '默认收藏夹');
    });

    test('attr=0 视为可用', () {
      expect(draft.status, ItemStatus.available);
    });
  });

  test('attr=1 视为失效（gone）', () {
    final ItemDraft draft = normalizeBilibiliItem(
      RawItem(
        source: RawItemSource.favorite,
        json: _medias('fav_items_page1.json')[1],
      ),
      const SourceContext(
        source: RawItemSource.favorite,
        folderId: '4026748432',
      ),
    );
    expect(draft.status, ItemStatus.gone);
    expect(draft.nativeId, 'BV1xx411c7mD');
    expect(draft.coverUrl, isNull);
  });

  group('aid 兜底与跳转规范化', () {
    late ItemDraft draft;

    setUpAll(() {
      draft = normalizeBilibiliItem(
        RawItem(
          source: RawItemSource.favorite,
          json: _medias('fav_items_page2.json').first,
        ),
        const SourceContext(
          source: RawItemSource.favorite,
          folderId: '4026748432',
        ),
      );
    });

    test('缺 bvid 时用 aid 生成 nativeId 与 AV 链接', () {
      expect(draft.nativeId, 'av200939358');
      expect(draft.url, 'https://www.bilibili.com/video/av200939358');
    });

    test('BV 与 AV 的端内跳转规范化', () {
      const ItemDraft bvDraft = ItemDraft(
        source: RawItemSource.favorite,
        nativeId: 'BV1nB3u6tERu',
        title: 't',
        url: 'https://www.bilibili.com/video/BV1nB3u6tERu',
        jumpUrl: 'https://www.bilibili.com/video/BV1nB3u6tERu',
        timeConfidence: TimeConfidence.unknown,
        status: ItemStatus.available,
      );
      expect(
        buildBilibiliJumpUrl(bvDraft, preferAppScheme: true),
        'bilibili://video/BV1nB3u6tERu',
      );
      expect(
        buildBilibiliJumpUrl(bvDraft, preferAppScheme: false),
        'https://www.bilibili.com/video/BV1nB3u6tERu',
      );
      // AV 条目没有 app scheme，回退网页地址。
      expect(
        buildBilibiliJumpUrl(draft, preferAppScheme: true),
        'https://www.bilibili.com/video/av200939358',
      );
    });
  });

  group('点赞列表 → ItemDraft', () {
    late List<ItemDraft> drafts;

    setUpAll(() {
      drafts = _likeList('like_items.json')
          .map(
            (Map<String, Object?> json) => normalizeBilibiliItem(
              RawItem(source: RawItemSource.like, json: json),
              const SourceContext(source: RawItemSource.like),
            ),
          )
          .toList();
    });

    test('点赞列表没有收藏时间，timeConfidence 为 unknown', () {
      expect(drafts.first.collectedAt, isNull);
      expect(drafts.first.timeConfidence, TimeConfidence.unknown);
    });

    test('作者字段被平台抹掉时为空', () {
      expect(drafts.first.authorName, isNull);
      expect(drafts[1].authorName, '某作者');
    });

    test('点赞条目不落收藏夹信息', () {
      expect(drafts.first.sourceFolderId, isNull);
      expect(drafts.first.sourceFolderName, isNull);
    });
  });

  test('缺少 bvid 与 aid 时抛 FormatException', () {
    expect(
      () => normalizeBilibiliItem(
        const RawItem(
          source: RawItemSource.favorite,
          json: <String, Object?>{'title': '坏数据'},
        ),
        const SourceContext(source: RawItemSource.favorite),
      ),
      throwsFormatException,
    );
  });

  test('parseFavoriteSeconds 对缺失/0/非数字返回 null', () {
    expect(parseFavoriteSeconds(null), isNull);
    expect(parseFavoriteSeconds(0), isNull);
    expect(parseFavoriteSeconds('abc'), isNull);
    expect(
      parseFavoriteSeconds(1785146610),
      DateTime.utc(2026, 7, 27, 10, 3, 30),
    );
  });

  group('toItem 字段对齐', () {
    test('收藏草稿转 Item', () {
      final ItemDraft draft = normalizeBilibiliItem(
        RawItem(
          source: RawItemSource.favorite,
          json: _medias('fav_items_page1.json').first,
        ),
        const SourceContext(
          source: RawItemSource.favorite,
          folderId: '4026748432',
          folderName: '默认收藏夹',
        ),
      );
      final DateTime importedAt = DateTime.utc(2026, 12, 7, 6, 0, 0);
      final Item item = draft.toItem(
        importBatchId: 'batch-1',
        importedAt: importedAt,
      );

      expect(item.id, 'bilibili:BV1nB3u6tERu:favorite');
      expect(item.contentKey, 'bilibili:BV1nB3u6tERu');
      expect(item.sourceType, SourceType.favorite);
      expect(item.platform, Platform.bilibili);
      expect(item.title, draft.title);
      expect(item.url, draft.url);
      expect(item.jumpUrl, draft.jumpUrl);
      expect(item.collectedAt, draft.collectedAt);
      expect(item.timeConfidence, TimeConfidence.exact);
      expect(item.status, ItemStatus.available);
      expect(item.favoriteState, StateValue.on);
      expect(item.likeState, StateValue.unknown);
      expect(item.sourceFolderId, '4026748432');
      expect(item.importedAt, importedAt);
      expect(item.importBatchId, 'batch-1');
    });

    test('点赞草稿转 Item 的来源类型与状态不同', () {
      final ItemDraft draft = normalizeBilibiliItem(
        RawItem(
          source: RawItemSource.like,
          json: _likeList('like_items.json').first,
        ),
        const SourceContext(source: RawItemSource.like),
      );
      final Item item = draft.toItem(
        importBatchId: 'batch-2',
        importedAt: DateTime.utc(2026, 12, 7),
      );
      expect(item.id, 'bilibili:BV14z411i76U:like');
      expect(item.sourceType, SourceType.like);
      expect(item.favoriteState, StateValue.unknown);
      expect(item.likeState, StateValue.on);
      expect(item.timeConfidence, TimeConfidence.unknown);
    });
  });
}
