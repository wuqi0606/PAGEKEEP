/// 同步引擎测试用的假端口与假凭证：按脚本回放，不发真实网络。
library;

import 'package:bookmark_hub/sync/sync_models.dart';
import 'package:bookmark_hub/sync/sync_ports.dart';

/// 回放式假端口：[script] 依次返回每次 fetchPage 的结果；超出手数回放最后一条。
class FakeSyncSourcePort implements SyncSourcePort {
  /// 创建假端口。[onFetch] 在每次 fetchPage 内调用（参数为 0 起的拉取序号），
  /// 用于在页间注入取消等测试控制。
  FakeSyncSourcePort({
    required this.script,
    this.platform = 'bilibili',
    this.scope = SyncScope.favorite,
    this.batchSize = 200,
    this.intervalMs = 2000,
    this.maxRetries = 2,
    this.rateLimitSource = 'research/平台可行性与风险对照表-v0.1.md 第 8 节 D4 建议值（未实测）',
    this.rateLimitVerified = false,
    this.onFetch,
  });

  /// 每页回放脚本。
  final List<SyncPageResult> script;

  /// 每次拉取前的回调（0 起序号；页内容回放之前触发）。
  final void Function(int fetchIndex)? onFetch;

  @override
  final String platform;

  @override
  final SyncScope scope;

  @override
  final int batchSize;

  @override
  final int intervalMs;

  @override
  final int maxRetries;

  @override
  final String rateLimitSource;

  @override
  final bool rateLimitVerified;

  /// 记录每次拉取的游标参数。
  final List<String?> cursorRequests = <String?>[];

  int _index = 0;

  @override
  Future<SyncPageResult> fetchPage(String? cursor) async {
    cursorRequests.add(cursor);
    final int index = _index;
    onFetch?.call(index);
    if (index >= script.length) {
      return script.last;
    }
    _index = index + 1;
    return script[index];
  }
}

/// 固定凭证端口：始终返回注入值；null 模拟无凭证。
class FixedCredentialPort implements CredentialPort {
  /// 创建凭证端口。
  FixedCredentialPort(this.cookie);

  /// 固定返回的 cookie（null = 无凭证）。
  final String? cookie;

  /// 记录被请求过的平台。
  final List<String> asked = <String>[];

  @override
  Future<String?> credentialFor(String platform) async {
    asked.add(platform);
    return cookie;
  }
}

/// 立即返回的 Sleeper，并记录每次等待时长（断言退避序列与页间隔用）。
class RecordingSleeper implements Sleeper {
  /// 记录的等待时长序列。
  final List<Duration> waits = <Duration>[];

  @override
  Future<void> wait(Duration duration) async {
    waits.add(duration);
  }
}
