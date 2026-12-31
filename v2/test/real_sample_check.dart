// 人工验收工具：拿真实平台的真实数据，跑一遍真实写入管线，把「平台原始字段 →
// 映射后的字段 → 库里读回的字段」逐条对照打出来。
//
// **这不是自动化测试**：它会打真实平台、用真人账号的凭证，跑一次就是一次请求。
// 所以文件名不带 `_test.dart`（`flutter test` 默认不收它），要跑得显式指定：
//
//     flutter test test/real_sample_check.dart
//
// 这个工具的输出就是给人看的报告，所以直接用 print（不走日志框架）。
// ignore_for_file: avoid_print
//
// 凭证只在运行时从人工验收目录读进内存，**不打印、不落盘**；本文件不是生产路径
// （`lib/` 里没有任何地方引用那个目录，见 `sync_pipeline_test.dart` 的断言）。

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'drift_test_compat.dart';

import 'package:bookmarkhub_android/data/platform/adapters.dart';
import 'package:bookmarkhub_android/data/db/database.dart';
import 'package:bookmarkhub_android/data/db/sync_item_store.dart';
import 'package:bookmarkhub_android/core/http_transport.dart';
import 'package:bookmarkhub_android/domain/sync/sync_pipeline.dart';

/// 人工验收用的凭证目录（只在运行时读，不进生产代码）。
const String secretsDir = r'C:\Users\Lolit\chuchuang-secrets';

/// 读某个平台的 Cookie（值只进内存）。
String readCookie(String site) {
  final File file = File(p.join(secretsDir, '$site.txt'));
  if (!file.existsSync()) {
    throw StateError('缺少验收凭证文件：$site.txt');
  }
  String raw = file.readAsStringSync();
  raw = raw.replaceAll(
    RegExp(r'^\s*cookie\s*:\s*', multiLine: true, caseSensitive: false),
    '',
  );
  final List<String> parts = raw
      .split(RegExp(r'\r?\n'))
      .map((String line) => line.trim())
      .where((String line) => line.isNotEmpty)
      .toList();
  final Map<String, String> pairs = <String, String>{};
  for (final String part in parts) {
    final int eq = part.indexOf('=');
    if (eq <= 0) continue;
    pairs[part.substring(0, eq).trim()] = part.substring(eq + 1).trim();
  }
  if (pairs.isEmpty) throw StateError('$site.txt 里没解析出 cookie');
  return pairs.entries
      .map((MapEntry<String, String> e) => '${e.key}=${e.value}')
      .join('; ');
}

/// 录制型取数：真实发请求，并把每次的响应体留在内存里。
class RecordingTransport implements HttpTransport {
  RecordingTransport(this.inner);

  final HttpTransport inner;

  /// URL → 响应体。
  final Map<String, String> captured = <String, String>{};

  /// 真实请求次数（凭证值不进这里）。
  int requestCount = 0;

  @override
  Future<HttpTextResponse> get(
    Uri url, {
    Map<String, String> headers = const <String, String>{},
  }) async {
    requestCount++;
    final HttpTextResponse response = await inner.get(url, headers: headers);
    captured[url.toString()] = response.body;
    return response;
  }
}

/// 回放型取数：只发已经被录制下来的那些 URL，不再打真实平台。
class ReplayTransport implements HttpTransport {
  ReplayTransport(this.captured);

  final Map<String, String> captured;

  @override
  Future<HttpTextResponse> get(
    Uri url, {
    Map<String, String> headers = const <String, String>{},
  }) async {
    final String target = url.toString();
    String? best;
    for (final String key in captured.keys) {
      if (!target.contains(key)) continue;
      if (best == null || key.length > best.length) best = key;
    }
    if (best != null) {
      return HttpTextResponse(statusCode: 200, body: captured[best]!);
    }
    // 没录到的（比如第 2 页）当作空页，让管线停下来。
    return const HttpTextResponse(statusCode: 200, body: '{}');
  }
}

Future<AppDatabase> _openTempDb() async {
  sqfliteFfiInit();
  final Directory dir = await Directory.systemTemp.createTemp('bh_real_sample');
  return openLibraryWithBackup(
    p.join(dir.path, 'library.db'),
    factory: databaseFactoryFfi,
  );
}

/// 从平台原始报文里取抽样用的三个字段。
Map<String, Object?> _rawFields(Map<String, dynamic> raw, bool isBilibili) {
  if (isBilibili) {
    final Map<String, dynamic> upper =
        (raw['upper'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    return <String, Object?>{
      'title': raw['title'],
      'author': upper['name'],
      'collectedAt': raw['fav_time'],
    };
  }
  // 知乎真实响应里条目的字段都在 `content` 里。
  final Map<String, dynamic> content =
      (raw['content'] as Map<String, dynamic>?) ?? raw;
  final Map<String, dynamic> author =
      (content['author'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
  return <String, Object?>{
    'title': content['title'],
    'author': author['name'],
    'collectedAt': content['created_time'],
  };
}

/// 标题这一栏怎么算「对得上」。
///
/// 平台没给标题时，写入层按 #179 §6 补占位标题，所以库里是占位值而不是空串——
/// 这条要单独说明，不能混进「标题不一致」里。
String _titleVerdict(Object? rawTitle, Object? mappedTitle, Object? dbTitle) {
  final String raw = '${rawTitle ?? ''}';
  if (raw.isEmpty) {
    return dbTitle == placeholderTitle
        ? 'placeholder(#179 §6 空标题补占位)'
        : 'MISMATCH';
  }
  return raw == '$mappedTitle' && mappedTitle == '$dbTitle'
      ? 'true'
      : 'MISMATCH';
}

void main() {
  test('真实凭证抽样核对：B站 + 知乎（平台原始 → 映射 → 库里读回）', () async {
    // ── B 站 ────────────────────────────────────────────────────────
    final String biliCookie = readCookie('bilibili');
    final RecordingTransport biliRecord = RecordingTransport(
      const RealHttpTransport(),
    );
    final BilibiliAdapter biliAdapter = BilibiliAdapter(
      transport: biliRecord,
      cookie: biliCookie,
    );

    final LoginStatus biliLogin = await biliAdapter.checkLogin();
    print('=== B站 ===');
    print('LOGIN_STATUS   $biliLogin');
    if (biliLogin != LoginStatus.valid) {
      print('SKIP           登录态没通过，本轮不继续打平台');
      return;
    }

    final List<RemoteFolder> folders = await biliAdapter.listFolders();
    print('FOLDERS_COUNT  ${folders.length}');
    for (final RemoteFolder folder in folders) {
      print(
        '  FOLDER id=${folder.id} name=${folder.name} count=${folder.count}',
      );
    }
    final RemoteFolder picked = folders.firstWhere(
      (RemoteFolder f) => f.name == '默认收藏夹',
      orElse: () => folders.first,
    );
    print(
      'PICK_FOLDER    id=${picked.id} name=${picked.name} count=${picked.count}',
    );

    final FetchPage page1 = await biliAdapter.fetchPage(picked, 1);
    print('PAGE1_ITEMS    ${page1.items.length}');

    // 从录到的原始报文里取三条做对照。
    final List<String> biliBodies = biliRecord.captured.entries
        .where(
          (MapEntry<String, String> e) =>
              e.key.contains('/x/v3/fav/resource/list'),
        )
        .map((MapEntry<String, String> e) => e.value)
        .toList();
    final Map<String, dynamic> biliRawBody =
        jsonDecode(biliBodies.first) as Map<String, dynamic>;
    final List<Map<String, dynamic>> rawMedias =
        ((biliRawBody['data'] as Map<String, dynamic>)['medias']
                as List<dynamic>)
            .cast<Map<String, dynamic>>();

    // ── 跑真实写入管线（回放已录到的报文，不再打平台）────────────────
    final AppDatabase db = await _openTempDb();
    final SqliteSyncItemStore store = SqliteSyncItemStore(db);
    final ReplayTransport biliReplay = ReplayTransport(biliRecord.captured);

    final SyncBatch batch1 = await SyncPipeline(store: store).run(
      sources: <SyncSource>[
        SyncSource(
          adapter: BilibiliAdapter(transport: biliReplay, cookie: biliCookie),
          folder: picked,
        ),
      ],
    );
    print(
      'BATCH1         fetched=${batch1.fetched} added=${batch1.added} '
      'updated=${batch1.updated} skipped=${batch1.skipped} failed=${batch1.failed} '
      'status=${batch1.status.name}',
    );

    final SyncBatch batch2 =
        await SyncPipeline(store: store, incrementalStopPages: 999).run(
          sources: <SyncSource>[
            SyncSource(
              adapter: BilibiliAdapter(
                transport: biliReplay,
                cookie: biliCookie,
              ),
              folder: picked,
            ),
          ],
        );
    print(
      'BATCH2         fetched=${batch2.fetched} added=${batch2.added} '
      'updated=${batch2.updated} skipped=${batch2.skipped} failed=${batch2.failed}',
    );

    final List<Map<String, Object?>> dbRows = await db.query(
      'items',
      where: 'platform = ?',
      whereArgs: <Object?>[platformBilibili],
    );
    print('DB_ITEMS       ${dbRows.length}');

    print('--- 抽样三条（平台原始 → 映射 → 库里读回）---');
    for (int i = 0; i < 3 && i < rawMedias.length; i++) {
      final Map<String, dynamic> raw = rawMedias[i];
      final Map<String, Object?> rawFields = _rawFields(raw, true);
      final PlatformItem mapped = page1.items[i];
      final Map<String, Object?>? row = dbRows
          .where((Map<String, Object?> r) => r['nativeId'] == mapped.nativeId)
          .firstOrNull;
      final String rawTitle = '${rawFields['title']}';
      final String rawAuthor = '${rawFields['author']}';
      print('SAMPLE ${i + 1}  bvid=${mapped.nativeId}');
      print('  RAW_TITLE      $rawTitle');
      print('  RAW_AUTHOR     $rawAuthor');
      print('  RAW_FAV_TIME   ${rawFields['collectedAt']}');
      print('  MAP_TITLE      ${mapped.title}');
      print('  MAP_AUTHOR     ${mapped.authorName}');
      print('  MAP_COLLECTED  ${mapped.collectedAt}');
      print('  DB_TITLE       ${row?['title']}');
      print('  DB_AUTHOR      ${row?['authorName']}');
      print('  DB_COLLECTED   ${row?['collectedAt']}');
      print(
        '  MATCH title=${_titleVerdict(rawFields['title'], mapped.title, row?['title'])} '
        'author=${row?['authorName'] == mapped.authorName} '
        'collectedAt=${row?['collectedAt'] == mapped.collectedAt}',
      );
    }
    await db.close();

    // ── 知乎 ────────────────────────────────────────────────────────
    final String zhihuCookie = readCookie('zhihu');
    final RecordingTransport zhihuRecord = RecordingTransport(
      const RealHttpTransport(),
    );
    final ZhihuAdapter zhihuAdapter = ZhihuAdapter(
      transport: zhihuRecord,
      cookie: zhihuCookie,
    );
    final LoginStatus zhihuLogin = await zhihuAdapter.checkLogin();
    print('=== 知乎 ===');
    print('LOGIN_STATUS   $zhihuLogin');
    if (zhihuLogin != LoginStatus.valid) {
      print('SKIP           登录态没通过，本轮不继续打平台');
      return;
    }
    final List<RemoteFolder> zhihuFolders = await zhihuAdapter.listFolders();
    print('FOLDERS_COUNT  ${zhihuFolders.length}');
    for (final RemoteFolder folder in zhihuFolders) {
      print(
        '  FOLDER id=${folder.id} name=${folder.name} count=${folder.count}',
      );
    }
    final RemoteFolder zhihuPicked = zhihuFolders.first;
    final FetchPage zhihuPage = await zhihuAdapter.fetchPage(zhihuPicked, 1);
    print('PAGE1_ITEMS    ${zhihuPage.items.length}');

    final List<String> zhihuBodies = zhihuRecord.captured.entries
        .where(
          (MapEntry<String, String> e) =>
              e.key.contains('/api/v4/collections/') &&
              e.key.contains('/items'),
        )
        .map((MapEntry<String, String> e) => e.value)
        .toList();
    final List<Map<String, dynamic>> zhihuRawItems = zhihuBodies.isEmpty
        ? <Map<String, dynamic>>[]
        : ((jsonDecode(zhihuBodies.first) as Map<String, dynamic>)['data']
                  as List<dynamic>)
              .cast<Map<String, dynamic>>();

    final AppDatabase zhihuDb = await _openTempDb();
    final SqliteSyncItemStore zhihuStore = SqliteSyncItemStore(zhihuDb);
    final ReplayTransport zhihuReplay = ReplayTransport(zhihuRecord.captured);
    final SyncBatch zhihuBatch = await SyncPipeline(store: zhihuStore).run(
      sources: <SyncSource>[
        SyncSource(
          adapter: ZhihuAdapter(transport: zhihuReplay, cookie: zhihuCookie),
          folder: zhihuPicked,
        ),
      ],
    );
    print(
      'BATCH1         fetched=${zhihuBatch.fetched} added=${zhihuBatch.added} '
      'updated=${zhihuBatch.updated} skipped=${zhihuBatch.skipped} '
      'failed=${zhihuBatch.failed} status=${zhihuBatch.status.name}',
    );

    final List<Map<String, Object?>> zhihuRows = await zhihuDb.query(
      'items',
      where: 'platform = ?',
      whereArgs: <Object?>[platformZhihu],
    );
    print('DB_ITEMS       ${zhihuRows.length}');

    print('--- 抽样三条（平台原始 → 映射 → 库里读回）---');
    for (int i = 0; i < 3 && i < zhihuRawItems.length; i++) {
      final Map<String, dynamic> raw = zhihuRawItems[i];
      final Map<String, Object?> rawFields = _rawFields(raw, false);
      final PlatformItem mapped = zhihuPage.items[i];
      final Map<String, Object?>? row = zhihuRows
          .where((Map<String, Object?> r) => r['nativeId'] == mapped.nativeId)
          .firstOrNull;
      print('SAMPLE ${i + 1}  nativeId=${mapped.nativeId}');
      print('  RAW_TITLE      ${rawFields['title']}');
      print('  RAW_AUTHOR     ${rawFields['author']}');
      print('  RAW_CREATED    ${rawFields['collectedAt']}');
      print('  MAP_TITLE      ${mapped.title}');
      print('  MAP_AUTHOR     ${mapped.authorName}');
      print('  MAP_COLLECTED  ${mapped.collectedAt}');
      print('  DB_TITLE       ${row?['title']}');
      print('  DB_AUTHOR      ${row?['authorName']}');
      print('  DB_COLLECTED   ${row?['collectedAt']}');
      print(
        '  MATCH title=${_titleVerdict(rawFields['title'], mapped.title, row?['title'])} '
        'author=${row?['authorName'] == mapped.authorName} '
        'collectedAt=${row?['collectedAt'] == mapped.collectedAt}',
      );
    }
    await zhihuDb.close();

    print('--- 真实请求次数 ---');
    print('BILIBILI_REQUESTS   ${biliRecord.requestCount}');
    print('ZHIHU_REQUESTS      ${zhihuRecord.requestCount}');
    print('NOTE 凭证值没有出现在本输出里');
  });
}
