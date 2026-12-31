import 'package:flutter_test/flutter_test.dart';
import 'package:fluent_ui/fluent_ui.dart';

import 'package:bookmarkhub_android/domain/sync/sync_result_models.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_result_page.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_result_strings.dart';

SyncBatchResult _result({
  int added = 0,
  int updated = 0,
  int skipped = 0,
  int failed = 0,
  bool truncated = false,
  int total = 0,
  int synced = 0,
  List<SyncFailure> failures = const <SyncFailure>[],
  List<String> missingFolders = const <String>[],
  bool wholeRunFailed = false,
  SyncFailureKind runFailure = SyncFailureKind.retryLater,
}) {
  return SyncBatchResult(
    batchId: 'b1',
    added: added,
    updated: updated,
    skipped: skipped,
    failed: failed,
    truncated: truncated,
    totalCount: total,
    syncedCount: synced,
    failures: failures,
    missingFolders: missingFolders,
    wholeRunFailed: wholeRunFailed,
    runFailure: runFailure,
  );
}

void main() {
  testWidgets('截断带失败：显示截断横幅 + 未拉收藏夹 + 继续同步，不显示「同步完成」', (
    WidgetTester tester,
  ) async {
    final SyncBatchResult result = _result(
      added: 900,
      failed: 5,
      truncated: true,
      total: 1200,
      synced: 900,
      missingFolders: <String>['夹A', '夹B'],
      failures: const <SyncFailure>[
        SyncFailure(
          platform: 'B站',
          itemId: 'BV1',
          kind: SyncFailureKind.network,
        ),
      ],
    );
    expect(result.tier, SyncOutcomeTier.truncated);
    bool continued = false;
    await tester.pumpWidget(
      FluentApp(
        home: SyncResultPage(
          result: result,
          onContinueSync: () => continued = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(failTruncated(1200, 900)), findsOneWidget);
    expect(
      find.text(resultTruncatedFolders(<String>['夹A', '夹B'])),
      findsOneWidget,
    );
    expect(find.text(resultSyncTitle), findsNothing);

    await tester.tap(find.text(btnContinueSync));
    await tester.pump(const Duration(milliseconds: 200));
    expect(continued, isTrue);
  });

  testWidgets('成功：显示四个数字与「同步完成」', (WidgetTester tester) async {
    await tester.pumpWidget(
      FluentApp(
        home: SyncResultPage(result: _result(added: 3, updated: 2, skipped: 1)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(resultSyncTitle), findsOneWidget);
    expect(find.text('新增'), findsOneWidget);
    expect(find.text('更新'), findsOneWidget);
    expect(find.text('跳过重复'), findsOneWidget);
    expect(find.text('失败'), findsOneWidget);
  });

  testWidgets('部分成功：横幅 + 可展开失败明细，可重试项才给重试按钮', (WidgetTester tester) async {
    final SyncBatchResult result = _result(
      added: 10,
      failed: 2,
      failures: const <SyncFailure>[
        SyncFailure(
          platform: 'B站',
          itemId: 'BV1',
          kind: SyncFailureKind.network,
        ),
        SyncFailure(
          platform: 'B站',
          itemId: 'BV2',
          kind: SyncFailureKind.rateLimit,
        ),
      ],
    );
    await tester.pumpWidget(FluentApp(home: SyncResultPage(result: result)));
    await tester.pumpAndSettle();

    expect(find.text(failPartial(2)), findsOneWidget);
    expect(find.text(failPartialResult(2)), findsOneWidget);
    expect(find.text(resultSyncTitle), findsNothing);

    await tester.tap(find.text(resultDetailsSummary(2)));
    await tester.pumpAndSettle();

    expect(
      find.text(resultFailureRow('B站', 'BV1', failReasonNetwork('B站'))),
      findsOneWidget,
    );
    expect(
      find.text(resultFailureRow('B站', 'BV2', failReasonLimit('B站'))),
      findsOneWidget,
    );
    // 网络类可重试，限流类不给立刻重试。
    expect(find.widgetWithText(Button, '重试'), findsOneWidget);
  });

  testWidgets('复制失败明细：回调收到文本并提示条数', (WidgetTester tester) async {
    final SyncBatchResult result = _result(
      added: 1,
      failed: 1,
      failures: const <SyncFailure>[
        SyncFailure(
          platform: 'B站',
          itemId: 'BV9',
          kind: SyncFailureKind.network,
        ),
      ],
    );
    String? copied;
    await tester.pumpWidget(
      FluentApp(
        home: SyncResultPage(
          result: result,
          onCopyFailures: (String text) async => copied = text,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(resultDetailsSummary(1)));
    await tester.pumpAndSettle();
    await tester.tap(find.text(btnCopyFailures));
    await tester.pumpAndSettle();

    expect(copied, contains('B站 · BV9'));
    expect(find.text(toastFailuresCopied(1)), findsOneWidget);
  });

  testWidgets('失败：登录类给重新登录，限流类不给立刻重试', (WidgetTester tester) async {
    await tester.pumpWidget(
      FluentApp(
        home: SyncResultPage(
          result: _result(
            wholeRunFailed: true,
            runFailure: SyncFailureKind.login,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(failReasonLogin('B站')), findsOneWidget);
    expect(find.text(btnRelogin), findsOneWidget);

    await tester.pumpWidget(
      FluentApp(
        key: UniqueKey(),
        home: SyncResultPage(
          result: _result(
            wholeRunFailed: true,
            runFailure: SyncFailureKind.rateLimit,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(failReasonLimit('B站')), findsOneWidget);
    expect(find.widgetWithText(FilledButton, btnRetryFailed), findsNothing);
  });

  testWidgets('空态是成功的特例：显示「本次没有新增」', (WidgetTester tester) async {
    await tester.pumpWidget(FluentApp(home: SyncResultPage(result: _result())));
    await tester.pumpAndSettle();
    expect(find.text(resultSyncEmpty), findsOneWidget);
    expect(find.text(resultEmptyHint), findsOneWidget);
    expect(find.text(resultSyncTitle), findsNothing);
  });

  testWidgets('失败明细超过 200 条只渲染前 200 条并提示剩余', (WidgetTester tester) async {
    final List<SyncFailure> failures = List<SyncFailure>.generate(
      205,
      (int i) => SyncFailure(
        platform: 'B站',
        itemId: 'BV$i',
        kind: SyncFailureKind.network,
      ),
    );
    await tester.pumpWidget(
      FluentApp(
        home: SyncResultPage(
          result: _result(added: 1, failed: 205, failures: failures),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(resultDetailsSummary(205)));
    await tester.pumpAndSettle();
    expect(find.text(resultFailureMore(5)), findsOneWidget);
  });
}
