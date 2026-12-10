/// 写操作记录与同步游标的实体。
library;

import 'item.dart';

/// 写操作动作：收藏开/关、点赞开/关。
enum WriteAction {
  favoriteOn('favorite_on'),
  favoriteOff('favorite_off'),
  likeOn('like_on'),
  likeOff('like_off');

  const WriteAction(this.wire);

  /// 落库用的字符串值。
  final String wire;

  /// 从字符串解析，未知值抛 [ArgumentError]。
  static WriteAction fromWire(String value) {
    for (final WriteAction a in WriteAction.values) {
      if (a.wire == value) {
        return a;
      }
    }
    throw ArgumentError.value(value, 'action', '未知写操作动作');
  }
}

/// 写操作状态：pending → succeeded / failed / unknown。
enum WriteJobStatus {
  pending('pending'),
  succeeded('succeeded'),
  failed('failed'),
  unknown('unknown');

  const WriteJobStatus(this.wire);

  /// 落库用的字符串值。
  final String wire;

  /// 从字符串解析，未知值抛 [ArgumentError]。
  static WriteJobStatus fromWire(String value) {
    for (final WriteJobStatus s in WriteJobStatus.values) {
      if (s.wire == value) {
        return s;
      }
    }
    throw ArgumentError.value(value, 'status', '未知写操作状态');
  }
}

/// 单条写操作的运行状态与结果。
class WriteJob {
  /// 创建写操作记录。
  const WriteJob({
    required this.id,
    required this.itemId,
    required this.contentKey,
    required this.action,
    required this.platform,
    required this.status,
    required this.startedAt,
    this.errorCode,
    this.attempt = 1,
    this.finishedAt,
    this.readbackAt,
  });

  /// 主键。
  final String id;

  /// 关联条目主键。
  final String itemId;

  /// 内容去重键。
  final String contentKey;

  /// 动作。
  final WriteAction action;

  /// 平台。
  final Platform platform;

  /// 状态。
  final WriteJobStatus status;

  /// 错误码（失败或未知时）。
  final String? errorCode;

  /// 第几次尝试。
  final int attempt;

  /// 开始时间。
  final DateTime startedAt;

  /// 结束时间。
  final DateTime? finishedAt;

  /// 回读时间（unknown 只能回读，不自动重试）。
  final DateTime? readbackAt;
}

/// 同步游标：按账号 + 范围 + 游标键读写。
class SyncCursor {
  /// 创建游标。
  const SyncCursor({
    required this.accountId,
    required this.scope,
    required this.cursorKey,
    required this.updatedAt,
    this.cursorValue,
  });

  /// 账号 ID。
  final String accountId;

  /// 同步范围（favorite / like）。
  final String scope;

  /// 游标键（pn、offset、lastval 等）。
  final String cursorKey;

  /// 游标值；null 表示从头。
  final String? cursorValue;

  /// 更新时间。
  final DateTime updatedAt;
}
