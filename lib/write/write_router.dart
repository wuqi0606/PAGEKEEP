/// 写操作路由 v0.1：乐观更新 → WriteJob(pending) → 单次请求 → 三分类 → 回读。
///
/// 依据 `arch/技术架构方案-v0.1.md` 第 6 节逐条实现：
/// 1. UI 点击 → 乐观更新（同 content_key 全行更新目标态，docs 4.7）；
/// 2. 创建 `write_jobs(pending)`，按平台执行器发**一次**请求；
/// 3. 结果三分类：succeeded（同 content_key 全行更新）/ failed（回滚 UI）/
///    unknown（不允许自动重试，必须回读）；
/// 4. unknown 回读：回读接口确认则置 succeeded 并盖 readbackAt，
///    确认不了保持 unknown 盖 readbackAt（UI 标「待确认」，P-24 由 unknown 记录驱动）；
/// 5. 所有结果写入 `write_jobs`。
///
/// 其他 arch 约束：
/// - 3 秒内同 item+action 重复点击合并为一次（6.3 防抖）；
/// - unknown 不自动重试（6.1 / 6.3），重新检查只能人工触发（[rerouteUnknown]）；
/// - 开关关闭（D9）时不发请求、不建 job，直接返回被禁用结果；
/// - 未注册执行器的平台返回 unsupported（不伪装能力）。
///
/// 本卡不含任何平台真实执行器与设置页 UI；净零验证步骤见 README。
library;

import '../core/models/item.dart';
import '../core/models/write_job.dart';
import '../core/repositories/repositories.dart';
import 'write_executor.dart';
import 'write_policy_gate.dart';

/// 写路由处理结果（给 UI 的最终口径）。
enum WriteRouteStatus {
  /// 写成功（平台确认）。
  succeeded,

  /// 写失败（平台明确拒绝），乐观态已回滚。
  failed,

  /// 结果未知：乐观态已回滚、job 标 unknown，等回读或人工「重新检查」。
  unknown,

  /// 平台不支持该动作（未注册执行器或执行器报 unsupported），不发请求。
  unsupported,

  /// 被平台开关禁用（D9），不发请求、不建 job。
  disabled,

  /// 防抖命中：3 秒内同 item+action 已有待处理任务，本次合并为一次。
  debounced,
}

/// 写路由处理结果。
class WriteRouteResult {
  /// 创建结果。
  const WriteRouteResult({
    required this.status,
    this.jobId,
    this.errorCode,
    this.message,
  });

  /// 最终状态。
  final WriteRouteStatus status;

  /// write_jobs 记录 ID（disabled / unsupported-unregistered / debounced 可能为 null）。
  final String? jobId;

  /// 错误码（failed / unknown 时可能带）。
  final String? errorCode;

  /// 可读说明（不含凭证）。
  final String? message;

  /// 是否成功。
  bool get isSucceeded => status == WriteRouteStatus.succeeded;
}

/// 写操作路由。
class WriteRouter {
  /// 创建写路由。
  ///
  /// [executors] 按平台注册的执行器；未注册平台返回 unsupported。
  /// [readback] unknown 结果的回读接口（回读实现由后续同步/回读卡提供，
  /// 测试注入假实现）；返回平台侧确认的目标状态（on/off），null 表示读不到。
  /// [idFactory] 与 [clock] 便于测试固定 job ID 与时间。
  /// [debounceWindow] 防抖窗口，默认 3 秒（arch 6.3）。
  factory WriteRouter({
    required ItemRepository items,
    required WriteJobRepository jobs,
    required WritePolicyGate policyGate,
    required Map<Platform, WriteExecutor> executors,
    Future<StateValue?> Function(Item item, WriteAction action)? readback,
    String Function(Platform platform)? idFactory,
    DateTime Function()? clock,
    Duration debounceWindow = const Duration(seconds: 3),
  }) {
    return WriteRouter._(
      items,
      jobs,
      policyGate,
      executors,
      readback,
      idFactory ?? _defaultIdFactory,
      clock ?? DateTime.now,
      debounceWindow,
    );
  }

  WriteRouter._(
    this._items,
    this._jobs,
    this._policyGate,
    this._executors,
    this._readback,
    this._idFactory,
    this._clock,
    this._debounceWindow,
  );

  final ItemRepository _items;
  final WriteJobRepository _jobs;
  final WritePolicyGate _policyGate;
  final Map<Platform, WriteExecutor> _executors;
  final Future<StateValue?> Function(Item item, WriteAction action)? _readback;
  final String Function(Platform platform) _idFactory;
  final DateTime Function() _clock;
  final Duration _debounceWindow;

  /// 防抖记录：item+action → 最近一次路由时间。
  final Map<String, DateTime> _lastRouteAt = <String, DateTime>{};

  /// 路由一次写操作（UI 点击入口）。
  Future<WriteRouteResult> route(WriteAction action, Item item) async {
    // D9 开关：关闭时不发请求、不建 job。
    final bool enabled = await _policyGate.isWriteEnabled(item.platform);
    if (!enabled) {
      return WriteRouteResult(
        status: WriteRouteStatus.disabled,
        message: '该平台的「允许写操作到平台」开关已关闭（D9）',
      );
    }

    // 防抖：同 item+action 在窗口内合并为一次。
    final String debounceKey = '${item.id}:${action.wire}';
    final DateTime now = _clock();
    final DateTime? lastAt = _lastRouteAt[debounceKey];
    if (lastAt != null && now.difference(lastAt) < _debounceWindow) {
      final WriteJob? existing = await _jobs.latestForItem(item.id);
      if (existing != null && existing.action == action) {
        return WriteRouteResult(
          status: WriteRouteStatus.debounced,
          jobId: existing.id,
          message: '3 秒内重复点击已合并为一次（job=${existing.id}）',
        );
      }
    }
    _lastRouteAt[debounceKey] = now;

    // 平台执行器：未注册直接 unsupported，不发请求、不建 job、不动本地状态。
    final WriteExecutor? executor = _executors[item.platform];
    if (executor == null) {
      return WriteRouteResult(
        status: WriteRouteStatus.unsupported,
        message: '平台 ${item.platform.wire} 未注册写执行器，v0.1 不伪装写能力',
      );
    }

    // 原状态快照：必须在乐观更新覆盖之前捕获（回滚依据）。
    final StateValue original = await _readStateDimension(action, item);

    // 乐观更新：同 content_key 全行更新目标态（docs 4.7 / arch 6.1 第 1 步）。
    final StateValue optimistic = _targetOf(action);
    await _updateStateDimension(action, item, optimistic);

    // write_jobs(pending)。
    final WriteJob job = WriteJob(
      id: _idFactory(item.platform),
      itemId: item.id,
      contentKey: item.contentKey,
      action: action,
      platform: item.platform,
      status: WriteJobStatus.pending,
      startedAt: now,
    );
    await _jobs.create(job);

    // 单次请求。
    final WriteExecutionResult execution = await executor.execute(action, item);
    switch (execution.kind) {
      case WriteOutcomeKind.succeeded:
        return _finishSucceeded(job, action, item);
      case WriteOutcomeKind.failed:
        return _finishFailed(job, action, item, execution, original);
      case WriteOutcomeKind.unsupported:
        // 执行器报不支持：属「明确不可写」而非未知——回滚乐观态、
        // job 记 failed（错误码 unsupported），路由结果标 unsupported 透传。
        final WriteRouteResult result = await _finishFailed(
          job,
          action,
          item,
          WriteExecutionResult.failed(
            errorCode: 'unsupported',
            message: execution.message ?? '平台不支持该写动作',
          ),
          original,
        );
        return WriteRouteResult(
          status: WriteRouteStatus.unsupported,
          jobId: result.jobId,
          errorCode: 'unsupported',
          message: execution.message ?? '平台不支持该写动作',
        );
      case WriteOutcomeKind.unknown:
        return _finishUnknown(job, action, item, execution, original);
    }
  }

  /// unknown 的人工「重新检查」路径（arch 6.1 第 4 步回读；不自动重试）。
  ///
  /// 回读确认则置 succeeded 并回填状态；确认不了保持 unknown 盖 readbackAt。
  Future<WriteRouteResult> rerouteUnknown(Item item, WriteAction action) async {
    final WriteJob? job = await _jobs.latestForItem(item.id);
    if (job == null ||
        job.action != action ||
        job.status != WriteJobStatus.unknown) {
      return WriteRouteResult(
        status: WriteRouteStatus.unknown,
        message: '没有可重新检查的 unknown 任务',
      );
    }
    final StateValue? confirmed = await _doReadback(item, action);
    if (confirmed != null) {
      await _jobs.finish(
        job.id,
        WriteJobStatus.succeeded,
        readbackAt: _clock(),
      );
      await _updateStateDimension(action, item, confirmed);
      return WriteRouteResult(
        status: WriteRouteStatus.succeeded,
        jobId: job.id,
      );
    }
    await _jobs.finish(job.id, WriteJobStatus.unknown, readbackAt: _clock());
    return WriteRouteResult(
      status: WriteRouteStatus.unknown,
      jobId: job.id,
      message: '回读仍读不到平台状态，保持「待确认」，等下一次同步',
    );
  }

  Future<WriteRouteResult> _finishSucceeded(
    WriteJob job,
    WriteAction action,
    Item item,
  ) async {
    await _jobs.finish(job.id, WriteJobStatus.succeeded);
    await _updateStateDimension(action, item, _targetOf(action));
    return WriteRouteResult(status: WriteRouteStatus.succeeded, jobId: job.id);
  }

  Future<WriteRouteResult> _finishFailed(
    WriteJob job,
    WriteAction action,
    Item item,
    WriteExecutionResult execution,
    StateValue original,
  ) async {
    await _jobs.finish(
      job.id,
      WriteJobStatus.failed,
      errorCode: execution.errorCode,
    );
    // 回滚乐观态：恢复为路由前捕获的原状态快照（乐观更新已覆盖库内原值，
    // 事后读库只能读到乐观值，所以必须用快照）。
    await _updateStateDimension(action, item, original);
    return WriteRouteResult(
      status: WriteRouteStatus.failed,
      jobId: job.id,
      errorCode: execution.errorCode,
      message: execution.message,
    );
  }

  Future<WriteRouteResult> _finishUnknown(
    WriteJob job,
    WriteAction action,
    Item item,
    WriteExecutionResult execution,
    StateValue original,
  ) async {
    // unknown：乐观态先回滚（本地不能假装成功）。
    await _updateStateDimension(action, item, original);
    // 回读：确认则 succeeded，读不到保持 unknown（不自动重试）。
    final StateValue? confirmed = await _doReadback(item, action);
    if (confirmed != null) {
      await _jobs.finish(
        job.id,
        WriteJobStatus.succeeded,
        readbackAt: _clock(),
      );
      await _updateStateDimension(action, item, confirmed);
      return WriteRouteResult(
        status: WriteRouteStatus.succeeded,
        jobId: job.id,
      );
    }
    await _jobs.finish(
      job.id,
      WriteJobStatus.unknown,
      errorCode: execution.errorCode,
      readbackAt: _clock(),
    );
    return WriteRouteResult(
      status: WriteRouteStatus.unknown,
      jobId: job.id,
      errorCode: execution.errorCode,
      message: execution.message ?? '结果未知，已标「待确认」，不自动重试',
    );
  }

  /// 回读接口；未注入时返回 null（保持 unknown）。回读异常等同于读不到。
  Future<StateValue?> _doReadback(Item item, WriteAction action) async {
    final Future<StateValue?> Function(Item, WriteAction)? readback = _readback;
    if (readback == null) {
      return null;
    }
    try {
      return await readback(item, action);
    } on Object {
      return null;
    }
  }

  /// 按动作维度更新同 content_key 的全部行（状态是内容级事实）。
  Future<void> _updateStateDimension(
    WriteAction action,
    Item item,
    StateValue target,
  ) async {
    if (action == WriteAction.favoriteOn || action == WriteAction.favoriteOff) {
      await _items.updateStates(item.contentKey, favoriteState: target);
    } else {
      await _items.updateStates(item.contentKey, likeState: target);
    }
  }

  /// 读取该动作维度的当前值（同 content_key 内容级事实；全 unknown 时取 unknown）。
  Future<StateValue> _readStateDimension(WriteAction action, Item item) async {
    final List<Item> siblings = await _items.getByContentKeyAll(
      item.contentKey,
    );
    final bool isFavorite =
        action == WriteAction.favoriteOn || action == WriteAction.favoriteOff;
    for (final Item row in siblings) {
      final StateValue candidate = isFavorite
          ? row.favoriteState
          : row.likeState;
      if (candidate != StateValue.unknown) {
        return candidate;
      }
    }
    return StateValue.unknown;
  }

  /// 动作 → 目标态。
  StateValue _targetOf(WriteAction action) {
    switch (action) {
      case WriteAction.favoriteOn:
      case WriteAction.likeOn:
        return StateValue.on;
      case WriteAction.favoriteOff:
      case WriteAction.likeOff:
        return StateValue.off;
    }
  }

  static String _defaultIdFactory(Platform platform) =>
      'wj-${platform.wire}-${DateTime.now().microsecondsSinceEpoch}';
}
