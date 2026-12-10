/// 小红书页面内拦截的报文解析：纯 Dart 逻辑，与 UI 解耦、可夹具测试。
///
/// 输入是注入脚本（`xiaohongshu_interceptor_script.dart`）经原生桥上报或
/// `dump()` 读回的记录数组：每条 `{kind, method, path, status, at, body}`。
/// 解析逻辑与 `poc/xiaohongshu-webview/interceptor.js` 的 `pickNotes` 逐字段对齐
/// （#1 离线夹具实测：截到 XHR+fetch、解析出 2 条笔记）。
///
/// 解析永远不抛异常：坏记录跳过、坏 body 跳过，宁可少一条不冒进。
library;

import 'dart:convert';

import 'xiaohongshu_models.dart';

/// 单条截获报文。
class CapturedRecord {
  /// 创建一条报文。
  const CapturedRecord({
    required this.kind,
    required this.method,
    required this.path,
    required this.status,
    required this.body,
    this.at,
  });

  /// 来源（xhr / fetch）。
  final String kind;

  /// 请求方法。
  final String method;

  /// 请求路径（去 query 后）。
  final String path;

  /// HTTP 状态码。
  final int status;

  /// 响应体原文（截获时可能被截断到 200000 字符）。
  final String body;

  /// 截获时间（页面时钟，毫秒）。
  final int? at;
}

/// 登录态解析结果（页面 `window.__INITIAL_STATE__` 的读取输出）。
class LoginStateParse {
  /// 创建解析结果。
  const LoginStateParse({
    required this.loggedIn,
    required this.userId,
    required this.inAntiSpamChecking,
    this.error,
  });

  /// 页面是否已登录。
  final bool loggedIn;

  /// 用户 ID（原文，脱敏由适配器负责）。
  final String userId;

  /// 是否处于反作弊检查中（风控信号）。
  final bool inAntiSpamChecking;

  /// 页面读取时的 JS 异常（非空表示状态不可信）。
  final String? error;
}

/// 拦截报文解析器（纯静态，无可变状态）。
class XhsInterceptor {
  const XhsInterceptor._();

  /// 只截取这个前缀下的请求（与注入脚本 API_PREFIX 一致）。
  static const String apiPrefix = '/api/sns/web/v1/';

  /// 含笔记条目的接口路径特征（与 poc 拦截器 notes() 的过滤一致）。
  static const List<String> noteSourcePaths = <String>[
    'user_posted',
    'user_faved',
    '/feed',
  ];

  /// 把 dump/桥上报的 JSON 字符串解析成记录列表。
  ///
  /// 非法 JSON、非数组都返回空列表；单条结构不对的记录被丢弃。
  static List<CapturedRecord> parseDump(String dumpJson) {
    final Object? decoded;
    try {
      decoded = jsonDecode(dumpJson);
    } on FormatException {
      return const <CapturedRecord>[];
    }
    if (decoded is! List) {
      return const <CapturedRecord>[];
    }
    final List<CapturedRecord> out = <CapturedRecord>[];
    for (final Object? raw in decoded) {
      final CapturedRecord? record = parseRecord(raw);
      if (record != null) {
        out.add(record);
      }
    }
    return out;
  }

  /// 解析单条记录；路径不在 [apiPrefix] 下或字段缺失时返回 null。
  static CapturedRecord? parseRecord(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final String path = _stringOrEmpty(raw['path']);
    if (!path.contains(apiPrefix)) {
      return null;
    }
    return CapturedRecord(
      kind: _stringOrEmpty(raw['kind']),
      method: _stringOrEmpty(raw['method'], fallback: 'GET'),
      path: path,
      status: _intOrZero(raw['status']),
      body: raw['body'] is String ? raw['body'] as String : '',
      at: raw['at'] is int ? raw['at'] as int : null,
    );
  }

  /// 从记录里抽取笔记条目，按 noteId（缺则 title）去重。
  ///
  /// 只处理 [noteSourcePaths] 命中的记录；body 不是合法 JSON 的记录跳过。
  static List<XhsNote> extractNotes(Iterable<CapturedRecord> records) {
    final List<XhsNote> out = <XhsNote>[];
    final Set<String> seen = <String>{};
    for (final CapturedRecord record in records) {
      final bool isNoteSource = noteSourcePaths.any(
        (String p) => record.path.contains(p),
      );
      if (!isNoteSource || record.body.isEmpty) {
        continue;
      }
      final Object? json;
      try {
        json = jsonDecode(record.body);
      } on FormatException {
        continue;
      }
      for (final Map<String, Object?> picked in _pickNotes(json)) {
        final String key = (picked['note_id'] as String?)?.isNotEmpty == true
            ? picked['note_id'] as String
            : picked['title'] as String? ?? '';
        if (key.isEmpty || seen.contains(key)) {
          continue;
        }
        seen.add(key);
        out.add(
          XhsNote(
            noteId: picked['note_id'] as String? ?? '',
            title: picked['title'] as String? ?? '',
            coverUrl: picked['cover'] as String? ?? '',
            authorName: picked['author'] as String? ?? '',
            collectedAtMs: picked['collected_at'] is int
                ? picked['collected_at'] as int
                : null,
            sourcePath: record.path,
          ),
        );
      }
    }
    return out;
  }

  /// 解析注入脚本 `loginState()` 的返回。
  ///
  /// 非法 JSON 或非对象返回 null（调用方按 parse 分类），不抛异常。
  static LoginStateParse? parseLoginStateJson(String raw) {
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return null;
    }
    if (decoded is! Map) {
      return null;
    }
    return LoginStateParse(
      loggedIn: decoded['loggedIn'] == true,
      userId: _stringOrEmpty(decoded['userId']),
      inAntiSpamChecking: decoded['inAntiSpamChecking'] == true,
      error: decoded['error'] is String ? decoded['error'] as String : null,
    );
  }

  /// 与 poc 拦截器 pickNotes 逐字段对齐的条目抽取。
  ///
  /// 输出统一键：note_id / title / cover / author / collected_at。
  static List<Map<String, Object?>> _pickNotes(Object? json) {
    if (json is! Map) {
      return const <Map<String, Object?>>[];
    }
    final Object? data = json['data'] ?? json;
    Object? list;
    if (data is Map) {
      list =
          data['items'] ?? data['notes'] ?? data['note_list'] ?? data['list'];
    }
    if (list is! List) {
      return const <Map<String, Object?>>[];
    }
    final List<Map<String, Object?>> out = <Map<String, Object?>>[];
    for (final Object? entry in list) {
      if (entry is! Map) {
        continue;
      }
      final Object? card =
          entry['note_card'] ?? entry['noteCard'] ?? entry['note'] ?? entry;
      if (card is! Map) {
        continue;
      }
      final String noteId = _firstNonEmpty(<String?>[
        _stringOrNull(entry['note_id']),
        _stringOrNull(entry['id']),
        _stringOrNull(card['note_id']),
        _stringOrNull(card['noteId']),
        _stringOrNull(card['id']),
      ]);
      final String title = _firstNonEmpty(<String?>[
        _stringOrNull(card['display_title']),
        _stringOrNull(card['displayTitle']),
        _stringOrNull(card['title']),
        _stringOrNull(card['desc']),
      ]);
      String cover = '';
      final Object? coverObj = card['cover'];
      if (coverObj is Map) {
        cover = _stringOrEmpty(coverObj['url_default'] ?? coverObj['url']);
      }
      if (cover.isEmpty) {
        cover = _stringOrEmpty(card['cover_url']);
      }
      if (cover.isEmpty) {
        final Object? imageList = card['image_list'];
        if (imageList is List &&
            imageList.isNotEmpty &&
            imageList.first is Map) {
          cover = _stringOrEmpty((imageList.first as Map)['url']);
        }
      }
      String author = '';
      final Object? user = card['user'];
      if (user is Map) {
        author = _firstNonEmpty(<String?>[
          _stringOrNull(user['nickname']),
          _stringOrNull(user['nickName']),
          _stringOrNull(user['nick_name']),
        ]);
      }
      if (author.isEmpty) {
        author = _stringOrEmpty(card['author']);
      }
      final Object? time = card['time'] ?? entry['time'] ?? card['timestamp'];
      out.add(<String, Object?>{
        'note_id': noteId,
        'title': title,
        'cover': cover,
        'author': author,
        'collected_at': time is int ? time : null,
      });
    }
    return out;
  }

  static String _stringOrEmpty(Object? value, {String fallback = ''}) {
    if (value == null) {
      return fallback;
    }
    return value is String ? value : '$value';
  }

  static String? _stringOrNull(Object? value) {
    if (value == null) {
      return null;
    }
    final String s = value is String ? value : '$value';
    return s.isEmpty ? null : s;
  }

  static String _firstNonEmpty(List<String?> values) {
    for (final String? v in values) {
      if (v != null && v.isNotEmpty) {
        return v;
      }
    }
    return '';
  }

  static int _intOrZero(Object? value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    return int.tryParse('$value') ?? 0;
  }
}
