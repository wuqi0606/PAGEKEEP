/// 导入域文案快照与页面取词一致性（防漂移）。
///
/// - 快照里的每个 key 必须存在于 copy/ui-strings.json，且文本逐条相等；
/// - 页面代码里出现的 key 必须都在快照里，不能凭空取词；
/// - 占位符只能是受支持的那几个，拼错 `{n}`/`{count}` 能提前发现。
library;

import 'dart:convert';
import 'dart:io';

import 'package:bookmark_hub/pages/import/import.dart';
import 'package:flutter_test/flutter_test.dart';

/// 本域文案表（与页面同一份快照）。
const ImportCopy copy = ImportCopy.standard();

/// 允许出现在本域文案里的占位符。
const Set<String> _allowedPlaceholders = <String>{
  'n',
  'count',
  'label',
  'reason',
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
      final Directory pages = Directory('lib/pages/import');
      expect(pages.existsSync(), isTrue, reason: '找不到页面目录：${pages.path}');
      final RegExp textCall = RegExp(r"\.text\('([^']+)'");
      final Map<String, String> usedWhere = <String, String>{};
      for (final FileSystemEntity entity in pages.listSync()) {
        if (entity is! File || !entity.path.endsWith('.dart')) {
          continue;
        }
        if (entity.path.endsWith('copy_bundle.dart')) {
          continue;
        }
        final String source = entity.readAsStringSync();
        for (final RegExpMatch match in textCall.allMatches(source)) {
          usedWhere.putIfAbsent(match.group(1)!, () => entity.path);
        }
      }
      expect(usedWhere.length, greaterThan(10), reason: '页面取词数量异常，检查正则是否失效');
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
  });
}
