/// 同步控制器：把 P-05 勾选的范围接到真实 [SyncEngine] 上，页面只读快照。
///
/// 进度口径：引擎不带进度回调，这里用 [_CountingSource] 包住端口，每拉到一页
/// 就累计已读条数与页数（真实计数），P-06 的进度条一律用不定进度（平台侧
/// 总数常常不可预估，pages.csv 允许 value=null），不假造百分比。
library;

import 'package:flutter/foundation.dart';

import '../../core/core.dart';
import '../../sync/sync.dart';
import 'models.dart';

/// 一个来源（收藏夹或点赞范围）的端口与游标键。
class OnboardSyncSource {
  /// 创建来源。
  const OnboardSyncSource({required this.cursorKey, required this.source});

  /// 游标键（如 bilibili:fav:12345）。
  final String cursorKey;

  /// 页拉取端口。
  final SyncSourcePort source;
}

/// 同步控制器（P-06 的页面态来源，也是 P-02 sync badge 的同源）。
class OnboardSyncController extends ChangeNotifier {
  /// 创建控制器。
  ///
  /// [expectedTotal] 为勾选范围在平台侧报告的条数合计（P-05 的收藏夹条数），
  /// 只用于限流/截断提示里的「剩余/共」口径；未知传 0。
  OnboardSyncController({
    required this.engine,
    required this.accountId,
    required this.platform,
    required List<OnboardSyncSource> sources,
    this.expectedTotal = 0,
  }) : _sources = List<OnboardSyncSource>.unmodifiable(sources),
       _snapshot = OnboardSyncSnapshot(total: sources.length, currentIndex: 0);

  /// 同步引擎（#49 装配层注入）。
  final SyncEngine engine;

  /// 账号标识（游标与凭证归属）。
  final String accountId;

  /// 平台（P-06 进度文案里的平台名）。
  final Platform platform;

  final List<OnboardSyncSource> _sources;
  final SyncCancellation _cancel = SyncCancellation();

  /// 勾选范围在平台侧报告的条数合计。
  final int expectedTotal;

  OnboardSyncSnapshot _snapshot;
  bool _started = false;
  bool _disposed = false;

  /// 当前快照（页面监听）。
  OnboardSyncSnapshot get snapshot => _snapshot;

  /// 是否已启动过（同步中禁止重复触发）。
  bool get started => _started;

  /// 全部来源跑完后的结果（未完成时为 null）。
  OnboardSyncOutcome? get outcome => _snapshot.outcome;

  /// 跑完全部来源（按顺序；限流/登录失效/取消时提前停止）。
  Future<void> start() async {
    if (_started || _disposed) {
      return;
    }
    _started = true;
    _snapshot = _snapshot.copyWith(running: true, currentIndex: 0);
    notifyListeners();
    final List<OnboardJobResult> jobs = <OnboardJobResult>[];
    for (int i = 0; i < _sources.length; i++) {
      if (_cancel.isCancelled) {
        break;
      }
      _snapshot = _snapshot.copyWith(currentIndex: i);
      notifyListeners();
      final OnboardSyncSource job = _sources[i];
      final _CountingSource counting = _CountingSource(
        job.source,
        onPage: (int pageItems) {
          _snapshot = _snapshot.copyWith(
            itemsRead: _snapshot.itemsRead + pageItems,
            pagesFetched: _snapshot.pagesFetched + 1,
          );
          notifyListeners();
        },
      );
      final SyncRunResult result = await engine.run(
        accountId: accountId,
        cursorKey: job.cursorKey,
        source: counting,
        cancellation: _cancel,
      );
      jobs.add(OnboardJobResult(platform: platform, result: result));
      if (result.status == SyncJobStatus.failed ||
          result.status == SyncJobStatus.cancelled ||
          result.stopReason != null) {
        // 限流/登录失效/截断/取消都在此停止后续来源（arch 5.6/5.4）。
        break;
      }
    }
    final OnboardSyncOutcome outcome = OnboardSyncOutcome.fromResults(
      jobs,
      expectedTotal: expectedTotal,
    );
    _snapshot = _snapshot.copyWith(
      running: false,
      outcome: outcome,
      limitHit: outcome.stopReason == 'rate_limited',
      stopReason: outcome.stopReason,
    );
    notifyListeners();
  }

  /// 请求取消（页边界生效，已入库数据保留）。
  void cancel() {
    _cancel.cancel();
  }

  @override
  void dispose() {
    _disposed = true;
    _cancel.cancel();
    super.dispose();
  }
}

/// 端口包装：每拉到一页回调一次本页条数（真实计数，用于 P-06 进度）。
class _CountingSource implements SyncSourcePort {
  _CountingSource(this._inner, {required this.onPage});

  final SyncSourcePort _inner;
  final void Function(int pageItems) onPage;

  @override
  String get platform => _inner.platform;

  @override
  SyncScope get scope => _inner.scope;

  @override
  int get batchSize => _inner.batchSize;

  @override
  int get intervalMs => _inner.intervalMs;

  @override
  int get maxRetries => _inner.maxRetries;

  @override
  String get rateLimitSource => _inner.rateLimitSource;

  @override
  bool get rateLimitVerified => _inner.rateLimitVerified;

  @override
  Future<SyncPageResult> fetchPage(String? cursor) async {
    final SyncPageResult result = await _inner.fetchPage(cursor);
    if (result.isOk) {
      onPage(result.items.length);
    }
    return result;
  }
}
