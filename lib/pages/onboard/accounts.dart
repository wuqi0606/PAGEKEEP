/// 账号目录：把页面上声明的账号状态与 AppGraph 的凭证端口合并（只读）。
///
/// 口径：凭证端口只回答「有没有凭证」，不读凭证原文，也不落盘；
/// 已过期/待预研/仅安卓端/登录中这类页面态优先保留（凭证端口不判定它们）。
library;

import '../../bootstrap/bootstrap.dart';
import 'models.dart';

/// 账号目录。
class OnboardAccountDirectory {
  /// 用装配图创建（只用到 [AppGraph.credentials]）。
  const OnboardAccountDirectory(this.graph);

  /// 应用装配图。
  final AppGraph graph;

  /// 解析账号状态：有凭证 → 已接入；无凭证 → 未接入。
  Future<List<OnboardAccount>> resolve(List<OnboardAccount> declared) async {
    final List<OnboardAccount> result = <OnboardAccount>[];
    for (final OnboardAccount account in declared) {
      switch (account.status) {
        case OnboardAccountStatus.expired:
        case OnboardAccountStatus.research:
        case OnboardAccountStatus.androidOnly:
        case OnboardAccountStatus.loginInProgress:
          result.add(account);
        case OnboardAccountStatus.connected:
        case OnboardAccountStatus.disconnected:
          final String? credential = await graph.credentials.credentialFor(
            account.platform.wire,
          );
          result.add(
            account.copyWith(
              status: credential == null
                  ? OnboardAccountStatus.disconnected
                  : OnboardAccountStatus.connected,
            ),
          );
      }
    }
    return List<OnboardAccount>.unmodifiable(result);
  }
}
