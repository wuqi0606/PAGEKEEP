/// 同步引擎 v0.1：调度、增量判重、限流退避与失败分类。
///
/// 依据 `arch/技术架构方案-v0.1.md` 第 5 节同步策略：
/// - 状态机 `queued → running(fetching → normalizing → upserting) → succeeded /
///   partial / failed / cancelled`；
/// - 增量判重：按 `content_key + source_type`（#9 upsert 的既有语义，不自造）；
/// - 游标：每页成功入库即写 `sync_cursors`（account+scope+cursorKey），崩溃后续跑；
/// - 限流：页间隔按端口（契约参数）；退避 30s→2min→10min 最多 2 次，仅 network；
///   限流/验证码不自动重试；截断 >1000 条或 >50 页；
/// - 状态一致性：同 content_key 的状态是内容级事实，经 #9 `updateStates` 一次更新
///   全部记录（docs 2.5 硬约束：不允许一条 on 一条 off）；
/// - 凭证经 [CredentialPort] 注入，不落盘；取消在页边界生效。
///
/// 本卡为只读同步，不含写操作路由（另行开卡）。
library;

import '../core/core.dart';
import 'sync_models.dart';
import 'sync_ports.dart';
import 'sync_throttle.dart';

/// 同步引擎。
///
/// [items] / [cursors] 用 #9 的 SQLite 实现（生产）或同一接口的内存假实现（测试）；
/// [clock] 便于测试固定时间；[sleeper] 生产用 [WallClockSleeper]，测试注入立即返回。
class SyncEngine {
  /// 创建引擎。
  ///
  /// [items] / [cursors] 生产用 #9 SQLite 实现，测试可用同一接口的假实现；
  /// [sleeper] 生产用 [WallClockSleeper]，测试注入立即返回；[clock] 便于固定时间。
  factory SyncEngine({
    required ItemRepository items,
    required SyncCursorRepository cursors,
    required CredentialPort credentials,
    Sleeper? sleeper,
    DateTime Function()? clock,
  }) {
    return SyncEngine._(
      items,
      cursors,
      credentials,
      sleeper ?? WallClockSleeper(),
      clock ?? (() => DateTime.now().toUtc()),
    );
  }

  SyncEngine._(
    this._items,
    this._cursors,
    this._credentials,
    this._sleeper,
    this._clock,
  );
  final ItemRepository _items;
  final SyncCursorRepository _cursors;
  final CredentialPort _credentials;
  final Sleeper _sleeper;
  final DateTime Function() _clock;

  /// 执行一次同步批次。
  ///
  /// [accountId] 游标归属账号；[cursorKey] 游标键（如 pn/offset/lastval 的字段名，
  /// 建议形如 `fav:p1`，由装配层定）；[source] 为单来源端口。
  Future<SyncRunResult> run({
    required String accountId,
    required String cursorKey,
    required SyncSourcePort source,
    SyncCancellation? cancellation,
  }) async {
    final DateTime startedAt = _clock();
    final List<SyncPageFailure> failures = <SyncPageFailure>[];
    int pagesFetched = 0;
    int inserted = 0;
    int updated = 0;
    bool truncated = false;
    String? stopReason;
    String? lastGoodCursor = await _cursors.read(
      accountId,
      _scopeWire(source),
      cursorKey,
    );

    // 凭证前置检查：无凭证直接 authExpired 整批失败（不进入页循环）。
    final String? credential = await _credentials.credentialFor(
      source.platform,
    );
    if (credential == null || credential.isEmpty) {
      return _finish(
        startedAt: startedAt,
        status: SyncJobStatus.failed,
        failures: <SyncPageFailure>[
          SyncPageFailure(
            page: 0,
            category: SyncErrorCategory.authExpired,
            code: 'missing_credential',
            message: '缺少 ${source.platform} 凭证；请先在「导入与同步」里完成登录',
            retried: false,
          ),
        ],
        pagesFetched: 0,
        inserted: 0,
        updated: 0,
        truncated: false,
        finalCursor: lastGoodCursor,
        stopReason: 'not_logged_in',
      );
    }

    int attempt = 0;
    String? pageCursor = lastGoodCursor;
    SyncJobStatus terminalStatus = SyncJobStatus.succeeded;

    while (true) {
      // 页边界取消：已入库数据保留，批次记 cancelled。
      if (cancellation?.isCancelled ?? false) {
        terminalStatus = SyncJobStatus.cancelled;
        stopReason = 'cancel';
        break;
      }

      final SyncPageResult page = await source.fetchPage(pageCursor);
      pagesFetched++;

      if (page.isOk) {
        attempt = 0;
        // 之前的失败页随本页成功视为已恢复（重试路径走通）；恢复的失败
        // 保留在明细里但不拉低终态（arch 5.6：network 退避重试是恢复路径）。
        for (int i = 0; i < failures.length; i++) {
          if (!failures[i].recovered) {
            failures[i] = failures[i].withRecovered(true);
          }
        }
        final (int ins, int upd) = await _upsertAll(page.items);
        inserted += ins;
        updated += upd;
        if (page.cursorValue != null) {
          lastGoodCursor = page.cursorValue;
          await _cursors.write(
            accountId,
            _scopeWire(source),
            cursorKey,
            page.cursorValue,
          );
        }
        if (!page.hasMore) {
          break;
        }
        // 截断检查（arch 5.4）。
        if (inserted + updated >= kSyncMaxItemsPerRun ||
            pagesFetched >= kSyncMaxPagesPerRun) {
          truncated = true;
          stopReason = 'truncated';
          break;
        }
        await _sleeper.wait(pageIntervalFor(source.intervalMs));
        pageCursor = lastGoodCursor;
        continue;
      }

      // —— 页失败 ——
      final SyncErrorCategory category = page.errorCategory!;
      final bool retryable = page.retryable ?? isRetryableCategory(category);
      if (!shouldRetry(attempt, isRetryableCategory(category) && retryable)) {
        // 不重试：按分类决定批次走向。
        failures.add(
          SyncPageFailure(
            page: pagesFetched,
            category: category,
            code: page.errorCode ?? '',
            message: page.errorMessage ?? '',
            retried: attempt > 0,
          ),
        );
        switch (category) {
          case SyncErrorCategory.authExpired:
          case SyncErrorCategory.rateLimited:
            // 整批止损：登录失效/限流停止该来源，不继续拉后续页。
            terminalStatus = inserted + updated > 0
                ? SyncJobStatus.partial
                : SyncJobStatus.failed;
            stopReason = category == SyncErrorCategory.authExpired
                ? 'not_logged_in'
                : 'rate_limited';
            break;
          case SyncErrorCategory.permission:
            // 跳过该范围：已入库数据保留，批次记 partial（有产出）或 failed。
            terminalStatus = inserted + updated > 0
                ? SyncJobStatus.partial
                : SyncJobStatus.failed;
            stopReason = 'permission_skipped';
            break;
          case SyncErrorCategory.parse:
          case SyncErrorCategory.unknown:
            // 结构不符/未知码：整批失败。
            terminalStatus = SyncJobStatus.failed;
            stopReason = 'unrecoverable_page_error';
            break;
          case SyncErrorCategory.network:
            // 理论不可达（network 且超上限才到这里）：记 failed。
            terminalStatus = SyncJobStatus.failed;
            stopReason = 'retry_exhausted';
            break;
        }
        break;
      }

      // 可重试：退避后重试同一游标。
      attempt++;
      failures.add(
        SyncPageFailure(
          page: pagesFetched,
          category: category,
          code: page.errorCode ?? '',
          message: page.errorMessage ?? '',
          retried: true,
        ),
      );
      await _sleeper.wait(backoffDelayFor(attempt - 1));
    }

    return _finish(
      startedAt: startedAt,
      status: terminalStatus,
      failures: failures,
      pagesFetched: pagesFetched,
      inserted: inserted,
      updated: updated,
      truncated: truncated,
      finalCursor: lastGoodCursor,
      stopReason: stopReason,
    );
  }

  /// 幂等入库：upsert 按 (content_key, source_type) 判重（#9 既有语义）。
  ///
  /// 同 content_key 的收藏/点赞状态一致性：upsert 落下条目自身的状态；
  /// 双来源条目（同内容既有 favorite 又有 like）以「后到的平台事实」为准，
  /// 用 #9 的 updateStates 一次更新同 content_key 全部记录，保证不出现
  /// 一条 on 一条 off。
  Future<(int, int)> _upsertAll(List<Item> pageItems) async {
    int inserted = 0;
    int updated = 0;
    for (final Item item in pageItems) {
      final Item merged = await _mergeKnownStates(item);
      final UpsertResult result = await _items.upsert(merged);
      if (result.inserted) {
        inserted++;
      } else {
        updated++;
      }
      // 状态一致性（arch 5.5）：状态是内容级事实。同 content_key 的其他来源行
      // 跟随本行状态（unknown 不跟随，unknown 表示平台没给，不能覆盖已知值）。
      if (merged.favoriteState != StateValue.unknown ||
          merged.likeState != StateValue.unknown) {
        await _items.updateStates(
          merged.contentKey,
          favoriteState: merged.favoriteState == StateValue.unknown
              ? null
              : merged.favoriteState,
          likeState: merged.likeState == StateValue.unknown
              ? null
              : merged.likeState,
        );
      }
    }
    return (inserted, updated);
  }

  /// unknown 状态与库内已知值合并。
  ///
  /// arch 5.5「拿不到的保持 unknown」不等于「unknown 覆盖已知值」：
  /// 平台没给的状态维度不动库内已知 on/off——不合并的话 #9 upsert 的可变列
  /// 会把库内已知值打回 unknown（同内容另一来源行是已知值时同样命中）。
  Future<Item> _mergeKnownStates(Item item) async {
    if (item.favoriteState != StateValue.unknown &&
        item.likeState != StateValue.unknown) {
      return item;
    }
    final List<Item> existing = await _items.getByContentKeyAll(
      item.contentKey,
    );
    StateValue? knownFavorite;
    StateValue? knownLike;
    for (final Item row in existing) {
      knownFavorite ??= row.favoriteState == StateValue.unknown
          ? null
          : row.favoriteState;
      knownLike ??= row.likeState == StateValue.unknown ? null : row.likeState;
      if (knownFavorite != null && knownLike != null) {
        break;
      }
    }
    return item.copyWith(
      favoriteState: item.favoriteState == StateValue.unknown
          ? knownFavorite
          : null,
      likeState: item.likeState == StateValue.unknown ? knownLike : null,
    );
  }

  String _scopeWire(SyncSourcePort source) =>
      '${source.platform}:${source.scope.name}';

  SyncRunResult _finish({
    required DateTime startedAt,
    required SyncJobStatus status,
    required List<SyncPageFailure> failures,
    required int pagesFetched,
    required int inserted,
    required int updated,
    required bool truncated,
    required String? finalCursor,
    required String? stopReason,
  }) {
    final DateTime endedAt = _clock();
    return SyncRunResult(
      status: failures.isEmpty ? status : _statusWithFailures(status, failures),
      pagesFetched: pagesFetched,
      itemsUpserted: inserted + updated,
      itemsInserted: inserted,
      itemsUpdated: updated,
      failures: failures,
      truncated: truncated,
      elapsed: endedAt.difference(startedAt),
      finalCursor: finalCursor,
      stopReason: stopReason,
    );
  }

  /// 有未恢复失败页时的终态修正：succeeded + 未恢复失败 → partial（不该发生，兜底）；
  /// 被重试恢复的失败不影响终态（arch 5.6）。
  SyncJobStatus _statusWithFailures(
    SyncJobStatus status,
    List<SyncPageFailure> failures,
  ) {
    final bool hasUnrecovered = failures.any(
      (SyncPageFailure f) => !f.recovered,
    );
    if (status == SyncJobStatus.succeeded && hasUnrecovered) {
      return SyncJobStatus.partial;
    }
    return status;
  }
}
