/// 收藏箱域文案快照与页面取词的一致性（防漂移）。
///
/// 三件事：
/// - 快照（copy_bundle.dart）里的每个 key 必须存在于 copy/ui-strings.json，且
///   文本逐条相等——文案改了快照没跟上，测试就红；
/// - 三个页面代码里出现的 key 必须都在快照里——页面取了快照没有的词，测试就红；
/// - 快照里的占位符只能是 listed 的那几种，拼错 `{n}`/`{count}` 能提前发现。
library;

import 'dart:convert';
import 'dart:io';

import 'package:bookmark_hub/pages/collect/collect.dart';
import 'package:flutter_test/flutter_test.dart';

/// 本域文案表（与页面同一份快照）。
const CollectCopy copy = CollectCopy.standard();

/// 允许出现在文案里的占位符（与 copy/ui-strings.json 的 meta.placeholders 对齐）。
const Set<String> _allowedPlaceholders = <String>{
  'n',
  'count',
  'time',
  'q',
  'platform',
  'item',
  'title',
  'label',
  'i',
  'itemId',
  'reason',
  'action',
  'name',
  'm',
};

/// 读取仓库根目录的文案源文件；测试从 app/ 目录运行。
File _copySource() {
  final File direct = File('../copy/ui-strings.json');
  if (direct.existsSync()) {
    return direct;
  }
  return File('copy/ui-strings.json');
}

/// 源文件里的 key → 文本。
Map<String, String> _sourceTexts() {
  final File file = _copySource();
  expect(file.existsSync(), isTrue, reason: '找不到文案源文件：${file.path}');
  final Object? decoded = jsonDecode(file.readAsStringSync());
  expect(decoded, isA<Map<String, Object?>>(), reason: '文案源文件顶层应是对象');
  final Object? strings = (decoded! as Map<String, Object?>)['strings'];
  expect(strings, isA<List<Object?>>(), reason: '文案源文件应有 strings 数组');
  final Map<String, String> texts = <String, String>{};
  for (final Object? entry in strings! as List<Object?>) {
    if (entry is Map<String, Object?>) {
      final Object? key = entry['key'];
      final Object? text = entry['text'];
      if (key is String && text is String) {
        texts[key] = text;
      }
    }
  }
  return texts;
}

void main() {
  group('文案快照与源文件一致', () {
    test('每个 key 都存在于 copy/ui-strings.json', () {
      final Map<String, String> source = _sourceTexts();
      final List<String> missing =
          copy.keys.where((String key) => !source.containsKey(key)).toList()
            ..sort();
      expect(missing, isEmpty, reason: '快照有、源文件没有的 key：${missing.join('、')}');
    });

    test('每条文本与源文件逐字相同', () {
      final Map<String, String> source = _sourceTexts();
      final List<String> drifted = <String>[];
      for (final String key in copy.keys) {
        final String? expected = source[key];
        if (expected != null && expected != copy.text(key)) {
          drifted.add('$key 源文件=[$expected] 快照=[${copy.text(key)}]');
        }
      }
      expect(drifted, isEmpty, reason: '文案漂移：\n${drifted.join('\n')}');
    });

    test('快照内占位符都在允许清单里', () {
      final RegExp placeholder = RegExp(r'\{([A-Za-z0-9_]+)\}');
      final List<String> bad = <String>[];
      for (final String key in copy.keys) {
        for (final RegExpMatch match in placeholder.allMatches(
          copy.text(key),
        )) {
          final String name = match.group(1)!;
          if (!_allowedPlaceholders.contains(name)) {
            bad.add('$key 用了 {$name}');
          }
        }
      }
      expect(bad, isEmpty, reason: '未知占位符：${bad.join('、')}');
    });
  });

  group('页面只从快照取词', () {
    test('页面代码里出现的 key 都在快照里', () {
      final Directory pages = Directory('lib/pages/collect');
      expect(pages.existsSync(), isTrue, reason: '找不到页面目录：${pages.path}');
      final RegExp textCall = RegExp(r"\.text\('([^']+)'");
      final Map<String, String> usedWhere = <String, String>{};
      for (final File page in _pageFiles()) {
        final String source = page.readAsStringSync();
        for (final RegExpMatch match in textCall.allMatches(source)) {
          usedWhere.putIfAbsent(match.group(1)!, () => page.path);
        }
      }
      expect(usedWhere.length, greaterThan(20), reason: '页面取词数量异常，检查正则是否失效');
      final List<String> missing =
          usedWhere.keys.where((String key) => !copy.has(key)).toList()..sort();
      expect(
        missing,
        isEmpty,
        reason:
            '页面用了快照里没有的 key：'
            '${missing.map((String k) => '$k（${usedWhere[k]}）').join('、')}',
      );
    });

    test('copy 取词的 key 必须是字面量（变量 key 会绕过上面那条核对）', () {
      final List<String> offenders = <String>[];
      for (final File page in _pageFiles()) {
        for (final String hit in _variableKeyCalls(page.readAsStringSync())) {
          offenders.add('${page.path} → $hit');
        }
      }
      expect(
        offenders,
        isEmpty,
        reason:
            'copy.text/has/format 的 key 必须是字面量（不要用常量或变量传入）：'
            '${offenders.join('；')}',
      );
    });

    test('变量 key 的检查能抓到负例（自检）', () {
      // 页面里曾经用 `copy.text(_viewCardKey)` 这种常量传参，静态核对整条绕过；
      // 这条负例保证上面的检查真的会红。
      expect(
        _variableKeyCalls('label: copy.text(_viewCardKey, {}),'),
        isNotEmpty,
      );
      expect(_variableKeyCalls('copy.has(_syncingKey)'), isNotEmpty);
      // 字面量、三元表达式（分支都是字面量）不算违规。
      expect(_variableKeyCalls("copy.text('btn.view_card')"), isEmpty);
      expect(
        _variableKeyCalls("copy.text(_expanded ? 'toast.a' : 'toast.b')"),
        isEmpty,
      );
    });
  });
}

/// 页面目录里参与「取词必须字面量」核对的源文件。
List<File> _pageFiles() {
  final Directory pages = Directory('lib/pages/collect');
  return pages
      .listSync()
      .whereType<File>()
      .where(
        (File file) =>
            file.path.endsWith('.dart') &&
            !file.path.endsWith('copy_bundle.dart') &&
            !file.path.endsWith('collect_copy.dart'),
      )
      .toList(growable: false);
}

/// 扫出 `copy.text/has/format(变量)` 这类把变量当 key 的调用（返回调用片段）。
///
/// 只认「第一个参数是裸标识符、紧跟着逗号或右括号」的情况：字面量、三元表达式、
/// 带成员访问的表达式不算——它们要么已经能被 `\.text\('...'` 扫到，要么分支里
/// 的 key 也是字面量。
List<String> _variableKeyCalls(String source) {
  final RegExp variableKey = RegExp(
    r'copy\.(?:text|has|format)\(\s*([A-Za-z_][A-Za-z0-9_]*)\s*[,)]',
  );
  return variableKey
      .allMatches(source)
      .map((RegExpMatch match) => match.group(0)!.trim())
      .toList(growable: false);
}
