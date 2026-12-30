import 'fake_transport.dart';

/// B 站一条夹内条目（字段名照 #142 §3.3 与契约）。
Map<String, Object?> biliMedia({
  String bvid = 'BV1WUyjzSEeU',
  String title = '【4K】城市夜景延时',
  String cover = 'https://i0.hdslb.com/cover.jpg',
  String upperName = '城市影像',
  int upperMid = 12345,
  String intro = '简介内容',
  int favTime = 1795650210,
  int attr = 0,
}) {
  return <String, Object?>{
    'bvid': bvid,
    'title': title,
    'cover': cover,
    'upper': <String, Object?>{'name': upperName, 'mid': upperMid},
    'intro': intro,
    'fav_time': favTime,
    'attr': attr,
    'duration': 120,
    'cnt_info': <String, Object?>{'view': 100},
  };
}

/// B 站登录态（nav）响应。
///
/// `mid` 是登录用户的 id：收藏夹列表端点要 `up_mid={mid}`，
/// 传 0 会被平台拒（实测 code=-400），所以这个字段必须有。
FakeResponse biliNav({int mid = 30870698, int code = 0}) =>
    FakeResponse.json(<String, Object?>{
      'code': code,
      'message': '0',
      'data': <String, Object?>{'isLogin': true, 'mid': mid},
    });

/// B 站收藏夹列表响应。
FakeResponse biliFolders(List<Map<String, Object?>> folders) =>
    FakeResponse.json(<String, Object?>{
      'code': 0,
      'message': '0',
      'data': <String, Object?>{'list': folders},
    });

/// B 站夹内分页响应。
FakeResponse biliPage(
  List<Map<String, Object?>> medias, {
  bool hasMore = false,
}) =>
    FakeResponse.json(<String, Object?>{
      'code': 0,
      'message': '0',
      'data': <String, Object?>{
        'medias': medias,
        'has_more': hasMore,
        'info': <String, Object?>{'media_count': medias.length},
      },
    });

/// 知乎一条夹内条目。
///
/// 字段布局照真实响应：顶层只有 `content` 与 `created`，条目的字段都在
/// `content` 里（`content.id` / `content.created_time` 是秒级时间戳 /
/// `content.question.id` / `content.author.name` / `content.excerpt`）。
/// answer 类没有顶层 title，标题取 `content.question.title`。
Map<String, Object?> zhihuAnswer({
  int id = 1987230940272013480,
  int? questionId = 1986615844910932809,
  int createdTime = 1766572777,
  String authorName = '17岁亚当',
  String excerpt = '因为e分之1就是所谓的倒霉常数。',
  String thumbnail = '',
  String? title,
  String? questionTitle = '如何看待「e分之1」这种说法？',
}) {
  return <String, Object?>{
    'content': <String, Object?>{
      'type': 'answer',
      'id': id,
      if (title != null) 'title': title,
      'url': questionId == null
          ? 'https://www.zhihu.com/answer/$id'
          : 'https://www.zhihu.com/question/$questionId/answer/$id',
      'created_time': createdTime,
      'updated_time': createdTime,
      'author': <String, Object?>{
        'id': 'f034f09905866246eb6c1df8875a4b70',
        'url_token': '17sui-ya-dang',
        'name': authorName,
        'url': 'https://www.zhihu.com/people/f034f09905866246eb6c1df8875a4b70',
      },
      'thumbnail': thumbnail,
      'voteup_count': 16663,
      'comment_count': 828,
      'excerpt': excerpt,
      if (questionId != null)
        'question': <String, Object?>{
          'id': questionId,
          if (questionTitle != null) 'title': questionTitle,
        },
    },
    'created': '2025-12-24T10:39:37Z',
  };
}
