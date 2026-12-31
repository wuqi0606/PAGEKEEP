import 'package:flutter_test/flutter_test.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_common.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';

import 'package:bookmarkhub_android/features/tags/tag_strings.dart';
import 'package:bookmarkhub_android/features/tags/tag_models.dart';
import 'support/in_memory_tag_repository.dart';
import 'package:bookmarkhub_android/features/tags/tag_management_page.dart';

class _FailsThenWorksRepo extends InMemoryTagRepository {
  _FailsThenWorksRepo({super.tags, super.links});

  bool failOnce = true;

  @override
  Future<List<Tag>> loadTags() async {
    if (failOnce) {
      failOnce = false;
      throw StateError('load failed');
    }
    return super.loadTags();
  }
}

Future<void> _pump(
  WidgetTester tester,
  TagRepository repository, {
  bool offline = false,
}) async {
  tester.view.physicalSize = const Size(900, 700);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    FluentApp(
      key: UniqueKey(),
      theme: buildFluentLightTheme(),
      home: TagManagementPage(repository: repository, offline: offline),
    ),
  );
  await tester.pumpAndSettle();
}

InMemoryTagRepository _repoWithTwoTags() {
  return InMemoryTagRepository(
    tags: <Tag>[
      const Tag(id: 't1', name: 'B', colorValue: 0xFF2196F3),
      const Tag(id: 't2', name: 'A', colorValue: 0xFF4CAF50),
    ],
    links: <String, Set<String>>{
      't1': <String>{'i1', 'i2'},
      't2': <String>{'i2', 'i3'},
    },
    itemIds: <String>{'i1', 'i2', 'i3'},
  );
}

void main() {
  testWidgets('列表：计数行、行内引用数、按名称升序（大小写不敏感）', (WidgetTester tester) async {
    await _pump(tester, _repoWithTwoTags());

    expect(find.text(tagHeader(2)), findsOneWidget);
    expect(find.text('2 条'), findsNWidgets(2));

    final List<String> names = tester
        .widgetList<ListTile>(find.byType(ListTile))
        .map((ListTile tile) => (tile.title! as Text).data!)
        .toList();
    expect(names, <String>['A', 'B']);
  });

  testWidgets('新建：空名禁用创建；成功出 toast 并更新计数', (WidgetTester tester) async {
    final InMemoryTagRepository repo = InMemoryTagRepository();
    await _pump(tester, repo);

    await tester.tap(find.text(btnNewTag));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, btnCreate))
          .onPressed,
      isNull,
    );

    await tester.enterText(find.byType(TextBox).first, '新标签');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, btnCreate));
    await tester.pumpAndSettle();

    expect(find.text(toastTagCreated('新标签')), findsOneWidget);
    expect(find.text(tagHeader(1)), findsOneWidget);
    expect(find.text('新标签'), findsOneWidget);
  });

  testWidgets('新建重名：显示 fail.tag_dup，不自动合并', (WidgetTester tester) async {
    final InMemoryTagRepository repo = InMemoryTagRepository(
      tags: <Tag>[const Tag(id: 't1', name: '重复', colorValue: 0xFF2196F3)],
      links: <String, Set<String>>{'t1': <String>{}},
    );
    await _pump(tester, repo);

    await tester.tap(find.text(btnNewTag));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextBox).first, '重复');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, btnCreate));
    await tester.pumpAndSettle();

    expect(find.text(failTagDup('重复')), findsOneWidget);
    expect(find.text(tagHeader(1)), findsOneWidget);
  });

  testWidgets('重命名：预填原名，成功后出 toast 并按新名重排', (WidgetTester tester) async {
    await _pump(tester, _repoWithTwoTags());

    await tester.tap(find.byType(V2MenuButton<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('重命名').last);
    await tester.pumpAndSettle();

    expect(find.text(dialogTagRenameTitle), findsOneWidget);
    expect(
      tester.widget<TextBox>(find.byType(TextBox).first).controller?.text,
      'A',
    );

    await tester.enterText(find.byType(TextBox).first, 'Z');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();

    expect(find.text(toastTagRenamed), findsOneWidget);
    final List<String> names = tester
        .widgetList<ListTile>(find.byType(ListTile))
        .map((ListTile tile) => (tile.title! as Text).data!)
        .toList();
    expect(names, <String>['B', 'Z']);
  });

  testWidgets('合并：确认文案含不可撤销；A 并入 B 后条目归属正确、条目不删', (WidgetTester tester) async {
    final InMemoryTagRepository repo = _repoWithTwoTags();
    await _pump(tester, repo);

    // 第一行是 A（升序）。
    await tester.tap(find.byType(V2MenuButton<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('合并').last);
    await tester.pumpAndSettle();

    expect(find.text(dialogTagMergeTitle), findsOneWidget);
    expect(find.text(dialogTagMergeBody('A', 'B')), findsOneWidget);
    expect(find.text(tagIrreversible), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, btnMergeConfirm));
    await tester.pumpAndSettle();

    expect(find.text(toastTagMerged('A', 'B', 3)), findsOneWidget);
    expect(find.text('A'), findsNothing);
    expect(find.text('B'), findsOneWidget);
    expect(find.text('3 条'), findsOneWidget);
    // 条目没有被删除。
    expect(repo.itemCount, 3);
  });

  testWidgets('删除：有引用照删只解引用；正文含条数与不可撤销；条目不删', (WidgetTester tester) async {
    final Set<String> items = <String>{for (int i = 0; i < 50; i++) 'item$i'};
    final InMemoryTagRepository repo = InMemoryTagRepository(
      tags: <Tag>[const Tag(id: 't1', name: '挂了50条', colorValue: 0xFF2196F3)],
      links: <String, Set<String>>{'t1': Set<String>.of(items)},
      itemIds: items,
    );
    await _pump(tester, repo);

    await tester.tap(find.byType(V2MenuButton<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除').last);
    await tester.pumpAndSettle();

    expect(find.text(dialogTagDeleteTitle), findsOneWidget);
    expect(find.text(dialogTagDeleteBody('挂了50条', 50)), findsOneWidget);
    expect(find.text(tagIrreversible), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, btnDeleteConfirm));
    await tester.pumpAndSettle();

    expect(find.text(toastTagDeleted('挂了50条')), findsOneWidget);
    expect(find.text('挂了50条'), findsNothing);
    expect(repo.itemCount, 50);
    expect(find.text('删除失败：标签仍关联 50 条条目'), findsNothing);
  });

  testWidgets('空态：标题、说明与去收藏箱按钮', (WidgetTester tester) async {
    await _pump(tester, InMemoryTagRepository());
    expect(find.text(emptyTagsTitle), findsOneWidget);
    expect(find.text(emptyTagsDesc), findsOneWidget);
    expect(find.text(btnGoTagInbox), findsOneWidget);
  });

  testWidgets('标签 >50 出现搜索框；搜索过滤与无结果态', (WidgetTester tester) async {
    final List<Tag> tags = List<Tag>.generate(
      60,
      (int i) => Tag(
        id: 't$i',
        name: 'tag${i.toString().padLeft(2, '0')}',
        colorValue: 0xFF2196F3,
      ),
    );
    final InMemoryTagRepository repo = InMemoryTagRepository(tags: tags);
    await _pump(tester, repo);

    expect(find.text(tagSearchPlaceholder), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextBox, tagSearchPlaceholder).first,
      'tag60',
    );
    await tester.pumpAndSettle();
    // tag60 不存在（编号 00-59），无结果态。
    expect(find.text(emptySearchQuery('tag60')), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextBox, tagSearchPlaceholder).first,
      'tag59',
    );
    await tester.pumpAndSettle();
    expect(find.text(tagHeader(1)), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'tag59'), findsOneWidget);
  });

  testWidgets('标签 >100：滚动到底加载下一批，到底显示没有更多了', (WidgetTester tester) async {
    final List<Tag> tags = List<Tag>.generate(
      120,
      (int i) => Tag(
        id: 't$i',
        name: 'tag${i.toString().padLeft(3, '0')}',
        colorValue: 0xFF2196F3,
      ),
    );
    await _pump(tester, InMemoryTagRepository(tags: tags));

    expect(find.text('没有更多了'), findsNothing);
    await tester.drag(find.byType(ListView).first, const Offset(0, -8000));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, -8000));
    await tester.pumpAndSettle();

    expect(find.text('tag119'), findsOneWidget);
    expect(find.text('没有更多了'), findsOneWidget);
  });

  testWidgets('加载失败：页顶横幅 + 重试，重试成功后显示列表', (WidgetTester tester) async {
    final _FailsThenWorksRepo repo = _FailsThenWorksRepo(
      tags: <Tag>[const Tag(id: 't1', name: '条目A', colorValue: 0xFF2196F3)],
      links: <String, Set<String>>{'t1': <String>{}},
    );
    await _pump(tester, repo);

    expect(find.text(failLoadRetry), findsOneWidget);
    await tester.tap(find.text(btnRetry));
    await tester.pumpAndSettle();
    expect(find.text('条目A'), findsOneWidget);
  });

  testWidgets('离线态：显示离线横幅', (WidgetTester tester) async {
    await _pump(tester, InMemoryTagRepository(), offline: true);
    expect(find.text(offlineTags), findsOneWidget);
  });
}
