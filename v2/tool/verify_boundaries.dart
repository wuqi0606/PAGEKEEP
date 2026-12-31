/// V2 分层依赖边界检查（可接入 CI / 本地提交前）。
///
/// 用法：`dart tool/verify_boundaries.dart`（退出码 0 表示通过）。
library;

import 'dart:io';

const List<String> _domainForbidden = <String>[
  'package:flutter/',
  'package:material_ui/',
  'package:fluent_ui/',
  'dart:ui',
  'package:http/',
  'package:sqflite/',
  'package:drift/',
  'package:flutter_secure_storage/',
  'package:bookmarkhub_android/data/',
  'package:bookmarkhub_android/features/',
  'package:bookmarkhub_android/app/',
];

const List<String> _dataForbidden = <String>[
  'package:bookmarkhub_android/features/',
  'package:bookmarkhub_android/app/',
  'package:material_ui/',
  'package:fluent_ui/',
  'package:flutter/',
];

const List<String> _featuresForbidden = <String>[
  'package:bookmarkhub_android/data/',
  'package:bookmarkhub_android/app/',
];

const List<String> _coreForbidden = <String>[
  'package:bookmarkhub_android/data/',
  'package:bookmarkhub_android/features/',
  'package:bookmarkhub_android/app/',
  'package:flutter/',
  'package:material_ui/',
  'package:fluent_ui/',
];

Future<void> main() async {
  final List<String> problems = <String>[];
  final List<String> warnings = <String>[];
  final Directory libDir = Directory('lib');
  if (!libDir.existsSync()) {
    stderr.writeln('lib/ not found; run from v2/');
    exit(1);
  }

  for (final FileSystemEntity entity in libDir.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    final String rel = entity.path.replaceAll(r'\', '/');
    if (rel.endsWith('.g.dart')) continue;
    final String content = entity.readAsStringSync();

    // 根目录只允许 main.dart，禁止桶文件回潮。
    final String rootName = rel.substring('lib/'.length);
    if (!rootName.contains('/') && rootName != 'main.dart') {
      problems.add('根目录遗留文件: $rel');
    }

    final List<String> imports = RegExp(
      r"^import\s+'([^']+)';",
      multiLine: true,
    ).allMatches(content).map((RegExpMatch m) => m.group(1)!).toList();
    void check(String layer, List<String> forbidden) {
      for (final String imp in imports) {
        for (final String bad in forbidden) {
          if (imp == bad || imp.startsWith(bad)) {
            problems.add('$rel ($layer) 越界依赖 $imp');
          }
        }
      }
    }

    if (imports.any((String imp) => imp.startsWith('package:material_ui/'))) {
      problems.add('$rel 仍依赖 Material（应改用 Fluent UI）');
    }
    if (rel.startsWith('lib/domain/')) check('domain', _domainForbidden);
    if (rel.startsWith('lib/data/')) check('data', _dataForbidden);
    if (rel.startsWith('lib/features/')) check('features', _featuresForbidden);
    if (rel.startsWith('lib/core/')) check('core', _coreForbidden);

    if (!rel.startsWith('lib/data/') &&
        RegExp(r'\bAppDatabase\b').hasMatch(content)) {
      problems.add('$rel 在 data 层之外直接使用 AppDatabase');
    }
    if (RegExp(r'class\s+InMemory\w+').hasMatch(content)) {
      problems.add('$rel 含生产 InMemory 实现');
    }
  }

  for (final String warning in warnings) {
    stdout.writeln('WARN: $warning');
  }
  if (problems.isEmpty) {
    stdout.writeln(
      'verify-boundaries: OK (${warnings.length} known warning(s))',
    );
    exit(0);
  }
  for (final String problem in problems) {
    stderr.writeln('ERROR: $problem');
  }
  stderr.writeln('verify-boundaries: FAILED (${problems.length} problem(s))');
  exit(1);
}
