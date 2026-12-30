import 'dart:convert';

import 'adapters.dart';
import 'http_transport.dart';

/// 凭证来源：应用**自己的**凭证存储（登录页粘贴的 Cookie）。
///
/// 同步管线只从这里读凭证。人工验收时临时放在工作区外的凭证目录不是生产路径，
/// 管线不碰它（`lib` 目录里不出现任何这类路径）。
abstract class CredentialStore {
  /// 读某平台的 Cookie；该平台没登录过返回 null。
  Future<String?> loadCookie(String platform);
}

/// 平台适配器工厂：给 Cookie，返回一个适配器。
typedef AdapterFactory = PlatformAdapter Function(String cookie);

/// 批次终态（#179 §3.2）。
///
/// `aborted` = 凭证失效或用户中断；`failed` = 平台/网络错误。
enum BatchStatus { succeeded, partial, failed, aborted }

/// 一批同步的统计（#179 §3.2；字段照模型 ImportBatch）。
class SyncBatch {
  const SyncBatch({
    required this.id,
    required this.kind,
    required this.accountId,
    required this.startedAt,
    required this.finishedAt,
    required this.status,
    required this.fetched,
    required this.added,
    required this.updated,
    required this.skipped,
    required this.failed,
    required this.truncated,
    this.errorCode,
    this.errorMessage,
    this.skippedIncomplete = 0,
    this.skippedDuplicate = 0,
  });

  final String id;

  /// 批次类型：同步管线写 `sync`（导入备份写 `import`）。
  final String kind;

  /// 归属账号：无账号体系时写平台标识，**不含凭证**（#179 §3.2）。
  final String accountId;

  final DateTime startedAt;
  final DateTime finishedAt;
  final BatchStatus status;

  /// 从平台读到的原始条数（含后面被跳过的）。
  final int fetched;
  final int added;
  final int updated;
  final int skipped;
  final int failed;
  final bool truncated;
  final String? errorCode;
  final String? errorMessage;

  /// `skipped` 的拆分：空壳/缺链接 vs 重复。
  final int skippedIncomplete;
  final int skippedDuplicate;

  /// #179 §3.2 的恒等式：四者之和必须等于 fetched。
  bool get countsBalanced => added + updated + skipped + failed == fetched;

  Map<String, Object?> toRow() => <String, Object?>{
        'id': id,
        'kind': kind,
        'account_id': accountId,
        'started_at': startedAt.toIso8601String(),
        'finished_at': finishedAt.toIso8601String(),
        'status': status.name,
        'fetched': fetched,
        'added': added,
        'updated': updated,
        'skipped': skipped,
        'failed': failed,
        'truncated': truncated ? 1 : 0,
        'error_code': errorCode,
        'error_message': errorMessage,
        'skipped_incomplete': skippedIncomplete,
        'skipped_duplicate': skippedDuplicate,
      };
}

/// 平台提供的字段：写入快照表，逐字段比对新旧。
const List<String> platformProvidedFields = <String>[
  'title',
  'summary',
  'coverUrl',
  'authorName',
  'authorUrl',
  'collectedAt',
  'timeConfidence',
  'status',
  'favoriteState',
  'likeState',
  'url',
  'jumpUrl',
  'sourceFolderId',
  'sourceFolderName',
  'extra',
];

/// 用户可以在详情页编辑的字段：改过就不同步覆盖（#179 §4.2 + §4.3 B 方案）。
const List<String> userEditableFields = <String>['title', 'summary'];

/// 用户所有字段：同步永不覆盖（#179 §4.1 / §4.2）。
const List<String> userOwnedFields = <String>['note', 'tags'];

/// 已存在条目的当前值与平台值快照。
///
/// `snapshot` 记的是「上次从平台写进来的值」（#179 §4.3 的 B 方案）：
/// 本地值 ≠ 快照值 ⇒ 用户改过 ⇒ 同步不覆盖该字段。
class ExistingItem {
  const ExistingItem({required this.values, required this.snapshot});

  final Map<String, Object?> values;
  final Map<String, Object?> snapshot;
}

/// 一次写入：落库的字段 + 写完后要记进快照表的平台值。
class SyncWrite {
  const SyncWrite({
    required this.id,
    required this.contentKey,
    required this.sourceType,
    required this.platform,
    required this.nativeId,
    required this.fields,
    required this.snapshot,
    required this.importedAt,
    required this.lastSeenAt,
    required this.importBatchId,
    required this.isNew,
  });

  final String id;
  final String contentKey;
  final String sourceType;
  final String platform;
  final String nativeId;

  /// 落库字段；**不含** `tags` / `note`（用户所有，由库保留或置默认）。
  final Map<String, Object?> fields;

  /// 写完后记进快照表的平台值。
  final Map<String, Object?> snapshot;

  final String importedAt;
  final String lastSeenAt;
  final String importBatchId;
  final bool isNew;
}

/// 写入存储：管线与库之间的接口。
abstract class SyncItemStore {
  /// 取已存在条目（含快照）；不存在返回 null。
  Future<ExistingItem?> find(String id);

  /// 写入一条（新增或更新）。
  Future<void> upsert(SyncWrite write);

  /// 记录一批。
  Future<void> saveBatch(SyncBatch batch);

  /// 该平台的这个收藏夹此前是否已经同步过（用于区分首次全量与后续增量）。
  Future<bool> hasSyncedFolder(String platform, String folderId);
}

/// 一次同步里的一个来源：某平台的某个收藏夹。
class SyncSource {
  const SyncSource({required this.adapter, required this.folder})
      : allFolders = false;

  /// 平台全部收藏夹（先列夹再逐夹拉）。
  const SyncSource.allFolders(this.adapter)
      : folder = null,
        allFolders = true;

  final PlatformAdapter adapter;
  final RemoteFolder? folder;
  final bool allFolders;
}

/// 一条条目的处置结果。
enum DecisionOutcome { insert, update, skip, fail }

/// 处置结果 + 原因（原因进批次失败明细，不进批次表）。
class ItemDecision {
  const ItemDecision({
    required this.outcome,
    this.write,
    this.reason = '',
  });

  final DecisionOutcome outcome;
  final SyncWrite? write;
  final String reason;
}

/// 同步管线：登录态校验 → 拉取 → 按 #179 决定写什么 → 落库 → 记批次。
class SyncPipeline {
  SyncPipeline({
    required this.store,
    this.now,
    this.batchIdFactory,
    this.incrementalStopPages = 2,
  });

  final SyncItemStore store;
  final DateTime Function()? now;

  /// 批次 ID 生成器；默认按开始时间生成。
  final String Function()? batchIdFactory;

  /// #159 §4.1：连续几页没有新增也没有更新就停。
  final int incrementalStopPages;

  DateTime _now() => now?.call() ?? DateTime.now();

  /// 跑一批同步。
  ///
  /// 一个任务对应一批（#179 §3.1）；一批可跨多个收藏夹与平台。
  Future<SyncBatch> run({
    required List<SyncSource> sources,
    String accountId = 'local',
  }) async {
    final DateTime startedAt = _now();
    final String batchId =
        batchIdFactory?.call() ?? 'batch-${startedAt.microsecondsSinceEpoch}';

    int fetched = 0;
    int added = 0;
    int updated = 0;
    int skipped = 0;
    int failed = 0;
    int skippedIncomplete = 0;
    int skippedDuplicate = 0;
    bool truncated = false;
    String? errorCode;
    String? errorMessage;
    BatchStatus? fatalStatus;

    // #159 §5.2：跨平台也串行，一次只同步一个来源。
    for (final SyncSource source in sources) {
      final PlatformAdapter adapter = source.adapter;

      // 登录态校验（#138 §3.1 的第一层信号）。
      final LoginStatus login = await adapter.checkLogin();
      if (login != LoginStatus.valid) {
        errorCode = 'login_${login.name}';
        errorMessage = failLoginCheckFailed
            .replaceAll('{label}', adapter.label)
            .replaceAll('{name}', login.name);
        fatalStatus = login == LoginStatus.notLoggedIn
            ? BatchStatus.aborted
            : BatchStatus.failed;
        break;
      }

      final List<RemoteFolder> folders = <RemoteFolder>[];
      if (source.allFolders) {
        folders.addAll(await adapter.listFolders());
      } else if (source.folder != null) {
        folders.add(source.folder!);
      }

      for (final RemoteFolder folder in folders) {
        // 首次同步拉全部；之后走增量（#159 §2.1 / §2.2）。
        final bool incremental =
            await store.hasSyncedFolder(adapter.platform, folder.id);
        int quietPages = 0;
        int page = 1;
        while (page <= adapter.maxPagesPerSync) {
          final FetchPage result = await adapter.fetchPage(folder, page);
          if (result.items.isEmpty) break;
          int changedOnPage = 0;
          for (final PlatformItem item in result.items) {
            fetched++;
            final ItemDecision decision = await _decide(item, batchId);
            switch (decision.outcome) {
              case DecisionOutcome.insert:
                added++;
                changedOnPage++;
                await store.upsert(decision.write!);
                break;
              case DecisionOutcome.update:
                updated++;
                changedOnPage++;
                await store.upsert(decision.write!);
                break;
              case DecisionOutcome.skip:
                skipped++;
                if (decision.reason == skipReasonDuplicate) {
                  skippedDuplicate++;
                } else {
                  skippedIncomplete++;
                }
                if (decision.write != null) {
                  // 重复条目也要刷新 lastSeenAt（#179 §4.2）。
                  await store.upsert(decision.write!);
                }
                break;
              case DecisionOutcome.fail:
                failed++;
                break;
            }
          }
          if (!result.hasMore) break;
          if (incremental) {
            quietPages = changedOnPage == 0 ? quietPages + 1 : 0;
            if (quietPages >= incrementalStopPages) break;
          }
          page++;
        }
        if (fetched >= adapter.maxItemsPerSync) truncated = true;
      }
    }

    final DateTime finishedAt = _now();
    final BatchStatus status = fatalStatus ??
        (failed > 0 ? BatchStatus.partial : BatchStatus.succeeded);

    final SyncBatch batch = SyncBatch(
      id: batchId,
      kind: 'sync',
      accountId: accountId,
      startedAt: startedAt,
      finishedAt: finishedAt,
      status: status,
      fetched: fetched,
      added: added,
      updated: updated,
      skipped: skipped,
      failed: failed,
      truncated: truncated,
      errorCode: errorCode,
      errorMessage: errorMessage,
      skippedIncomplete: skippedIncomplete,
      skippedDuplicate: skippedDuplicate,
    );
    await store.saveBatch(batch);
    return batch;
  }

  /// 决定一条条目怎么写（#179 §4 与 §6）。
  Future<ItemDecision> _decide(PlatformItem item, String batchId) async {
    // #179 §5.1：必填字段校验不过，整条不落库（计入 failed）。
    final String? invalid = validateItem(item);
    if (invalid != null) {
      return ItemDecision(outcome: DecisionOutcome.fail, reason: invalid);
    }

    final bool titleMissing = item.title.trim().isEmpty;
    final bool urlMissing = item.url.trim().isEmpty;
    // #179 §6.1：title 与 url 都为空 → 空壳，不写库，计入 skipped。
    if (titleMissing && urlMissing) {
      return const ItemDecision(
        outcome: DecisionOutcome.skip,
        reason: '数据不完整',
      );
    }
    // #179 §6.1：url 为空但 title 非空 → 不写库（点不开），计入 skipped。
    if (urlMissing) {
      return const ItemDecision(
        outcome: DecisionOutcome.skip,
        reason: '缺少链接',
      );
    }

    final Map<String, Object?> platformValues = platformValuesOf(
      item,
      titleMissing: titleMissing,
    );
    final ExistingItem? existing = await store.find(item.id);
    final bool isNew = existing == null;
    final Map<String, Object?> snapshot =
        existing?.snapshot ?? const <String, Object?>{};
    final Map<String, Object?> current =
        existing?.values ?? const <String, Object?>{};

    bool platformChanged = false;
    final Map<String, Object?> fields = <String, Object?>{};
    for (final String field in platformProvidedFields) {
      final Object? next = platformValues[field];
      if (_sameValue(next, snapshot[field])) {
        // 平台侧这一轮没变：不写（也就不会覆盖用户改过的值）。
        continue;
      }
      platformChanged = true;
      if (!isNew && _userEdited(field, current[field], snapshot)) {
        // #179 §4.2 + §4.3：用户改过 → 保留本地值，不覆盖。
        continue;
      }
      fields[field] = next;
    }

    final String nowIso = _now().toIso8601String();
    final SyncWrite write = SyncWrite(
      id: item.id,
      contentKey: item.contentKey,
      sourceType: item.sourceType,
      platform: item.platform,
      nativeId: item.nativeId,
      fields: fields,
      snapshot: platformValues,
      importedAt: isNew ? nowIso : (current['importedAt'] as String? ?? nowIso),
      lastSeenAt: nowIso,
      importBatchId: batchId,
      isNew: isNew,
    );

    if (isNew) {
      return ItemDecision(outcome: DecisionOutcome.insert, write: write);
    }
    if (platformChanged) {
      return ItemDecision(outcome: DecisionOutcome.update, write: write);
    }
    // 平台侧什么都没变：重复条目，刷新 lastSeenAt 后计入「跳过重复」。
    return ItemDecision(
      outcome: DecisionOutcome.skip,
      reason: skipReasonDuplicate,
      write: write,
    );
  }
}

/// 跳过原因：重复条目（平台侧没变化）。
const String skipReasonDuplicate = '重复条目';

/// `fail.login_check_failed`：登录态校验未通过。
const String failLoginCheckFailed = '{label} 登录态校验未通过（{name}）';

/// 必填字段与格式校验（#179 §5.1）。
///
/// 返回 null 表示校验通过；返回非 null 是给失败明细看的一句话原因。
String? validateItem(PlatformItem item) {
  if (item.platform.trim().isEmpty) return '平台标识为空';
  if (item.nativeId.trim().isEmpty) return '平台内 ID 为空';
  if (item.nativeId.contains(':')) return '平台内 ID 含非法字符';
  if (item.sourceType != 'favorite') return '来源类型不合法';
  if (!item.id.startsWith('${item.platform}:') ||
      !item.id.endsWith(':${item.sourceType}')) {
    return '条目 ID 格式不合法';
  }
  if (!item.contentKey.startsWith('${item.platform}:')) {
    return '内容去重键格式不合法';
  }
  if (item.url.isNotEmpty &&
      !item.url.startsWith('http://') &&
      !item.url.startsWith('https://')) {
    return '链接格式不合法';
  }
  return null;
}

/// 一条平台条目换算成的平台字段值（写入前的最后一次换算）。
///
/// `titleMissing` 为真时用占位标题（#179 §6.1），并在 `extra` 打标记，
/// 界面据此区分「平台真名」与「我们补的」（#142 §6 的 `extra.titleMissing`）。
Map<String, Object?> platformValuesOf(
  PlatformItem item, {
  required bool titleMissing,
}) {
  final Map<String, Object?> extra = <String, Object?>{
    for (final MapEntry<String, Object?> entry in item.extra.entries)
      entry.key: entry.value,
  };
  if (titleMissing) extra['titleMissing'] = true;
  return <String, Object?>{
    'title': titleMissing ? placeholderTitle : item.title,
    'summary': item.summary,
    'coverUrl': item.coverUrl,
    'authorName': item.authorName,
    'authorUrl': item.authorUrl,
    'collectedAt': item.collectedAt,
    'timeConfidence': item.timeConfidence,
    'status': item.status,
    'favoriteState': item.favoriteState,
    'likeState': item.likeState,
    'url': item.url,
    'jumpUrl': item.jumpUrl,
    'sourceFolderId': item.sourceFolderId,
    'sourceFolderName': item.sourceFolderName,
    'extra': encodeExtra(extra),
  };
}

/// `extra` 编码成 JSON：键按字典序，保证同一份数据每次编码结果一致
/// （快照表靠字符串比较判断「平台侧有没有变」）。
String encodeExtra(Map<String, Object?> extra) {
  final List<String> keys = extra.keys.toList()..sort();
  final Map<String, Object?> ordered = <String, Object?>{
    for (final String key in keys) key: extra[key],
  };
  return jsonEncode(ordered);
}

/// 「用户改过」判定（#179 §4.3 的 B 方案）。
///
/// 只有本地值与快照值不同才算改过；没有快照就判不了（按 B 方案口径，
/// 不采用 C 方案「本地与平台不同就算改过」）。
bool _userEdited(
  String field,
  Object? localValue,
  Map<String, Object?> snapshot,
) {
  if (!userEditableFields.contains(field)) return false;
  if (!snapshot.containsKey(field)) return false;
  return !_sameValue(localValue, snapshot[field]);
}

bool _sameValue(Object? a, Object? b) {
  if (a == null && b == null) return true;
  if (a == null || b == null) return false;
  return '$a' == '$b';
}

// ── 协调器 ──────────────────────────────────────────────────────────

/// 同步协调器：按已登录的平台组装适配器，跑一次写入管线。
///
/// 凭证只从应用自己的凭证存储取（[CredentialStore]），
/// 拿不到 Cookie 的平台不参与本轮同步，也不发任何请求。
class SyncCoordinator {
  SyncCoordinator({
    required this.credentials,
    required this.store,
    required this.transport,
    Map<String, AdapterFactory>? adapterFactories,
    this.pipelineFactory,
  }) : _factories = adapterFactories ?? defaultAdapterFactories(transport);

  final CredentialStore credentials;
  final SyncItemStore store;
  final HttpTransport transport;
  final Map<String, AdapterFactory> _factories;

  /// 测试可注入自定义管线。
  final SyncPipeline Function(SyncItemStore store)? pipelineFactory;

  /// 本轮支持的平台与顺序（固定顺序 → 请求串行且可复现）。
  static const List<String> supportedPlatforms = <String>[
    platformBilibili,
    platformZhihu,
    platformXiaoheihe,
  ];

  /// 默认适配器工厂：B站、知乎与小黑盒各一个。
  static Map<String, AdapterFactory> defaultAdapterFactories(
    HttpTransport transport,
  ) =>
      <String, AdapterFactory>{
        platformBilibili: (String cookie) =>
            BilibiliAdapter(transport: transport, cookie: cookie),
        platformZhihu: (String cookie) =>
            ZhihuAdapter(transport: transport, cookie: cookie),
        platformXiaoheihe: (String cookie) =>
            XiaoheiheAdapter(transport: transport, cookie: cookie),
      };

  /// 已登录（有 Cookie）的平台的适配器；没登录的平台直接跳过，不发请求。
  Future<List<PlatformAdapter>> loggedInAdapters() async {
    final List<PlatformAdapter> adapters = <PlatformAdapter>[];
    for (final String platform in supportedPlatforms) {
      final String? cookie = await credentials.loadCookie(platform);
      if (cookie == null || cookie.isEmpty) continue;
      final AdapterFactory? factory = _factories[platform];
      if (factory == null) continue;
      adapters.add(factory(cookie));
    }
    return adapters;
  }

  /// 跑一次同步：每个已登录平台的全部收藏夹都拉一遍，落进真实库。
  ///
  /// 一个任务对应一批（#179 §3.1）。没有任何平台登录过时返回 null。
  Future<SyncBatch?> runAll() async {
    final List<PlatformAdapter> adapters = await loggedInAdapters();
    if (adapters.isEmpty) return null;
    final SyncPipeline pipeline =
        pipelineFactory?.call(store) ?? SyncPipeline(store: store);
    return pipeline.run(
      sources: adapters
          .map((PlatformAdapter adapter) => SyncSource.allFolders(adapter))
          .toList(),
    );
  }
}
