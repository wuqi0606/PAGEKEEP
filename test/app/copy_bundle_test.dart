/// 外壳文案快照与文案真源的一致性测试（#64）。
///
/// 外壳不自己造文案：`appCopyBundle` 必须与 `copy/ui-strings.json` 逐条一致，
/// 页面文案改动只改真源；缺 key 时外壳返回可见的缺口标记，走查一眼能认出来。
library;

import 'dart:convert';
import 'dart:io';

import 'package:bookmark_hub/app/copy_bundle.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Map<String, String> readSource() {
    final File file = File('../copy/ui-strings.json');
    expect(file.existsSync(), isTrue, reason: '仓库 copy/ui-strings.json 应存在');
    final Map<String, Object?> json =
        jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    final List<dynamic> strings = json['strings']! as List<dynamic>;
    return <String, String>{
      for (final dynamic raw in strings)
        (raw! as Map<String, Object?>)['key']! as String:
            raw['text']! as String,
    };
  }

  test('外壳文案快照与 copy/ui-strings.json 逐条一致', () {
    final Map<String, String> source = readSource();
    expect(appCopyBundle, isNotEmpty);
    for (final MapEntry<String, String> entry in appCopyBundle.entries) {
      expect(
        source[entry.key],
        entry.value,
        reason: '文案 key ${entry.key} 与 copy/ui-strings.json 不一致',
      );
    }
  });

  test('外壳导航标签全部有文案（PC 侧栏与安卓底部 tab）', () {
    for (final String key in <String>[
      'nav.inbox',
      'nav.search',
      'nav.import',
      'nav.settings',
      'nav.tab.inbox',
      'nav.tab.search',
      'nav.tab.mine',
    ]) {
      expect(appCopyBundle.containsKey(key), isTrue, reason: '缺导航文案 $key');
      expect(appCopyBundle[key], isNotEmpty);
    }
  });

  test('快照含 account.security_note（P-20 专属 key），文案与 guide.security_note 一致', () {
    expect(appCopyBundle.containsKey('account.security_note'), isTrue);
    expect(appCopyText('account.security_note'), isNotEmpty);
    expect(
      appCopyText('account.security_note'),
      appCopyText('guide.security_note'),
      reason: '两 key 文案相同；P-20 走专属 key 主路径，不再依赖回退',
    );
  });

  test('页面源码用到的 key 都在快照里（防止快照落后于页面）', () {
    // #78 Thread：快照与页面的断层以前靠人肉记（P-20 表头因此缺 guide.field_platform /
    // filter.status），这里做静态核对：onboard/ 与 login/ 源码里出现的字面 key，
    // 必须在 appCopyBundle 里。页面新增文案 key 但忘了重新生成快照时，本用例直接红。
    final RegExp keyRef = RegExp(r"\.(?:text|format|has)\('([^']+)'");
    final List<String> missing = <String>[];
    for (final String dir in <String>['lib/pages/onboard', 'lib/pages/login']) {
      for (final FileSystemEntity entity in Directory(
        dir,
      ).listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) {
          continue;
        }
        final String source = entity.readAsStringSync();
        for (final RegExpMatch match in keyRef.allMatches(source)) {
          final String key = match.group(1)!;
          if (!appCopyBundle.containsKey(key)) {
            missing.add('${entity.path}: $key');
          }
        }
      }
    }
    expect(
      missing,
      isEmpty,
      reason:
          '快照缺页面源码用到的 key（重新生成 copy_bundle.dart）：\n'
          '${missing.join('\n')}',
    );
  });

  test('缺 key 时返回显式缺口标记，不静默吞掉', () {
    expect(
      appCopyText('nav.definitely_not_exists'),
      contains('nav.definitely_not_exists'),
    );
  });
}
