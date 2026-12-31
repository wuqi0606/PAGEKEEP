// #241 验收断言 CL-01…CL-05：界面中文一律按名引用已登记键。
//
// 期望值一律独立算出来，不用被测对象自己的返回值拼：
//  - 文案库的登记值从 `copy/ui-strings.json` 直接读（不经被测代码）；
//  - 基线处数 89 是改前实测值，来源 `.tmp/m241/scan-before.log`
//    （`widget_sites=89`，同一次运行里 `registered_sites=89`、`no_key_sites=0`）。
//
// 判据（墨渊 #241 seq 10/11 裁「甲」，seq 13 要求把 0 的口径写死）：
//  - 扫描范围：`lib/` 下全部 `.dart`（递归）；
//  - 去注释（行注释与块注释），字符串内容不动；
//  - 位置集合：`Text(` / `title:` / `label:` / `hintText:` / `tooltip:` 之后紧跟的字符串字面量；
//  - 字面量必须含中文；
//  - 含插值（`$`）的不算「写死」，单独计数（属 ①类，归 #246）。
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final RegExp _cjk = RegExp(r'[\u4e00-\u9fff]');

/// 位置关键字 + 紧跟的单/双引号字面量。第 1 组 = 单引号体，第 2 组 = 双引号体。
final RegExp _site = RegExp(
  r'(?:Text\(\s*(?:const\s+)?|title:\s*(?:const\s+)?|label:\s*(?:const\s+)?|hintText:\s*(?:const\s+)?|tooltip:\s*(?:const\s+)?)'
  r"'((?:[^'\\\n]|\\.)*)'"
  r'|'
  r'(?:Text\(\s*(?:const\s+)?|title:\s*(?:const\s+)?|label:\s*(?:const\s+)?|hintText:\s*(?:const\s+)?|tooltip:\s*(?:const\s+)?)'
  r'"((?:[^"\\\n]|\\.)*)"',
);

/// 去注释，保留字符串内容与换行（行号要对得上）。
String _stripComments(String source) {
  final StringBuffer out = StringBuffer();
  bool inBlock = false;
  bool inLine = false;
  bool inString = false;
  String? quote;
  for (int i = 0; i < source.length; i++) {
    final String c = source[i];
    final String two = i + 1 < source.length ? source.substring(i, i + 2) : '';
    if (inLine) {
      if (c == '\n') {
        inLine = false;
        out.write(c);
      }
      continue;
    }
    if (inBlock) {
      if (two == '*/') {
        inBlock = false;
        i++;
      }
      continue;
    }
    if (inString) {
      out.write(c);
      if (c == r'\' && i + 1 < source.length) {
        out.write(source[i + 1]);
        i++;
      } else if (c == quote) {
        inString = false;
        quote = null;
      }
      continue;
    }
    if (two == '//') {
      inLine = true;
      i++;
      continue;
    }
    if (two == '/*') {
      inBlock = true;
      i++;
      continue;
    }
    if (c == "'" || c == '"') {
      inString = true;
      quote = c;
      out.write(c);
      continue;
    }
    out.write(c);
  }
  return out.toString();
}

int _lineOf(String src, int offset) {
  int line = 1;
  for (int i = 0; i < offset && i < src.length; i++) {
    if (src.codeUnitAt(i) == 0x0A) line++;
  }
  return line;
}

/// 文案库：key → 登记文案。
Map<String, String> _loadCopy() {
  final File f = File('../../../../../copy/ui-strings.json');
  expect(f.existsSync(), isTrue, reason: '文案库文件必须存在：${f.path}');
  final Object? decoded = jsonDecode(f.readAsStringSync());
  final List<dynamic> list = decoded is Map
      ? (decoded['strings'] as List<dynamic>? ?? <dynamic>[])
      : (decoded as List<dynamic>);
  final Map<String, String> out = <String, String>{};
  for (final dynamic e in list) {
    if (e is Map && e['key'] is String && e['text'] is String) {
      out[e['key'] as String] = e['text'] as String;
    }
  }
  return out;
}

/// 一条 `/// \`key\`` 注释 + 紧随的 `const String name = '值';`。
final RegExp _decl = RegExp(
  r"///\s*`([a-z][a-z0-9_]*(\.[a-z0-9_]+)+)`[^\n]*\n(?:\s*///[^\n]*\n)*\s*const\s+String\s+(\w+)\s*=\s*'((?:[^'\\\n]|\\.)*)';",
);

class _Decl {
  _Decl(this.file, this.line, this.key, this.name, this.value);
  final String file;
  final int line;
  final String key;
  final String name;
  final String value;

  @override
  String toString() => '$file:$line $name = $value  ← $key';
}

/// 引号感知的 CSV 行切分：字段里的逗号不算分隔符，`""` 转义成一个 `"`。
List<String> _splitCsvLine(String line) {
  final List<String> cols = <String>[];
  final StringBuffer cur = StringBuffer();
  bool q = false;
  for (int i = 0; i < line.length; i++) {
    final String ch = line[i];
    if (ch == '"') {
      if (q && i + 1 < line.length && line[i + 1] == '"') {
        cur.write('"');
        i++;
      } else {
        q = !q;
      }
    } else if (ch == ',' && !q) {
      cols.add(cur.toString());
      cur.clear();
    } else {
      cur.write(ch);
    }
  }
  cols.add(cur.toString());
  return cols;
}

/// 从 `start`（指向 `.replaceAll(` 的点号）起，按括号配对读完整条链。
///
/// 链形如 `X.replaceAll(a,b).replaceAll(c,d)`：第一个右括号之后若紧跟
/// （可跨空白）`.replaceAll(`，说明链没完，继续读。字符串里的括号与引号要跳过。
String _readReplaceChain(String src, int start) {
  int i = start;
  int depth = 0;
  bool inStr = false;
  String? q;
  while (i < src.length) {
    final String ch = src[i];
    if (inStr) {
      if (ch == r'\' && i + 1 < src.length) {
        i += 2;
        continue;
      }
      if (ch == q) inStr = false;
      i++;
      continue;
    }
    if (ch == "'" || ch == '"') {
      inStr = true;
      q = ch;
      i++;
      continue;
    }
    if (ch == '(') depth++;
    if (ch == ')') {
      depth--;
      if (depth == 0) {
        int p = i + 1;
        while (p < src.length && ' \n\r\t'.contains(src[p])) {
          p++;
        }
        if (src.startsWith('.replaceAll(', p)) {
          i = p;
          continue;
        }
        return src.substring(start, i + 1);
      }
    }
    i++;
  }
  return src.substring(start);
}

List<File> _libFiles() {
  final Directory dir = Directory('lib');
  expect(dir.existsSync(), isTrue, reason: '必须在 v2 目录下运行（找不到 lib/）');
  return dir
      .listSync(recursive: true)
      .whereType<File>()
      .where((File f) => f.path.endsWith('.dart'))
      .toList()
    ..sort((File a, File b) => a.path.compareTo(b.path));
}

void main() {
  // CL-01：直接断言——widget 参数位置上不再有中文字面量。
  //
  // 「0 处」的口径就是上面注释里那五条；任何一条放宽都会让这条断言变弱，
  // 所以判据写在这里，改判据必须改注释。
  test('CL-01 界面 widget 参数里没有写死的中文字面量（0 处）', () {
    final List<String> offenders = <String>[];
    for (final File f in _libFiles()) {
      final String src = _stripComments(f.readAsStringSync());
      for (final RegExpMatch m in _site.allMatches(src)) {
        final String body = m.group(1) ?? m.group(2) ?? '';
        if (!_cjk.hasMatch(body)) continue;
        if (body.contains(r'$')) continue;
        offenders.add('${f.path}:${_lineOf(src, m.start)}\t$body');
      }
    }
    expect(
      offenders,
      isEmpty,
      reason: '这些位置仍是内联中文，应改为按 key 命名的常量引用：\n${offenders.join('\n')}',
    );
  });

  // CL-02：反向断言——内联中文处数比改前减少，且不增加。
  //
  // 基线 89 是改前实测值（`.tmp/m241/scan-before.log` 的 `widget_sites=89`），
  // 不是被测代码算出来的。这里重新扫一遍现状与它比，两个数各有来源。
  test('CL-02 内联中文处数从基线 89 降到 0，且未增加', () {
    const int baseline = 89;
    int now = 0;
    for (final File f in _libFiles()) {
      final String src = _stripComments(f.readAsStringSync());
      for (final RegExpMatch m in _site.allMatches(src)) {
        final String body = m.group(1) ?? m.group(2) ?? '';
        if (!_cjk.hasMatch(body)) continue;
        if (body.contains(r'$')) continue;
        now++;
      }
    }
    expect(now, lessThan(baseline), reason: '本卡结束后内联中文处数必须比改前 89 少');
    expect(now, 0, reason: '首版目标是把 ②类 89 处全部改成按名引用');
  });

  // CL-03：每个带键注释的常量，其值与文案库登记值逐字相等（-ceq，不用「包含」）。
  //
  // 期望值从 json 独立读；被测值是源码里的字面量。两边都不是从对方推出来的。
  test('CL-03 带键注释的常量值与文案库登记值逐字相等', () {
    final Map<String, String> copy = _loadCopy();
    final List<_Decl> decls = <_Decl>[];
    for (final File f in _libFiles()) {
      final String raw = f.readAsStringSync();
      for (final RegExpMatch m in _decl.allMatches(raw)) {
        decls.add(
          _Decl(
            f.path,
            _lineOf(raw, m.start),
            m.group(1)!,
            m.group(3)!,
            m.group(4)!,
          ),
        );
      }
    }
    // 扫到 0 条时下面的比较会恒真，所以先要求「确实扫到了」。
    expect(
      decls.length,
      greaterThanOrEqualTo(30),
      reason: '带键注释的常量太少（${decls.length} 条），多半是解析没生效',
    );

    final List<String> notRegistered = <String>[];
    final List<String> valueMismatch = <String>[];
    for (final _Decl d in decls) {
      if (!copy.containsKey(d.key)) {
        notRegistered.add('$d');
        continue;
      }
      if (copy[d.key] != d.value) {
        valueMismatch.add('$d 文案库=[${copy[d.key]}]');
      }
    }
    expect(
      notRegistered,
      isEmpty,
      reason: '这些键没在文案库登记：\n${notRegistered.join('\n')}',
    );
    expect(
      valueMismatch,
      isEmpty,
      reason: '常量值与登记值不等：\n${valueMismatch.join('\n')}',
    );
  });

  // CL-04：同一个键在同一个文件里只能有一条声明值；跨文件出现多份时值必须逐字相同。
  //
  // 这条盯的是墨渊 seq 17 裁的那件事：**同一句话不能在代码里有两份字面量**。
  // 两份的害处是「文案库改了这个键，改了一份、漏了另一份，界面上同一句话两个版本，
  // 而且没有任何门禁会红」。Dart 的库不能跨文件共享一个 const 而不 import，
  // 所以「跨文件各声明一份」是允许的——但值必须与登记值完全一致（CL-03 已逐条核），
  // 而**同一文件内出现两条同 key 声明**没有任何理由，直接判红。
  test('CL-04 同一文件内不重复声明同一个键', () {
    final Map<String, String> copy = _loadCopy();
    final List<String> dupInFile = <String>[];
    for (final File f in _libFiles()) {
      final String raw = f.readAsStringSync();
      final Map<String, List<String>> byKey = <String, List<String>>{};
      for (final RegExpMatch m in _decl.allMatches(raw)) {
        byKey.putIfAbsent(m.group(1)!, () => <String>[]).add(m.group(3)!);
      }
      for (final MapEntry<String, List<String>> e in byKey.entries) {
        if (e.value.length > 1) {
          dupInFile.add('${f.path}\t${e.key}\t${e.value.join(' / ')}');
        }
      }
    }
    expect(
      dupInFile,
      isEmpty,
      reason: '同一文件里同一个键声明了多次：\n${dupInFile.join('\n')}',
    );
    // 扫到 0 个键时上面的检查恒真，所以先要求确实扫到了键。
    expect(
      copy.length,
      greaterThanOrEqualTo(500),
      reason: '文案库键数太少（${copy.length}），多半读错了文件',
    );
  });

  // CL-05（#252 改写）：widget 参数位上「含插值的中文字面量」现在是 0 处。
  //
  // 历史：本卡之前是 11 处（#241 交单报的数，判据是「`Text(` 后可跨行」；
  // 墨渊按「同一行」口径数出 9 处，差的 2 处是 `item_detail.dart` 的
  // `收藏时间：${…}` 与 `将打开：… · $linkForm`，两处 `Text(` 都在上一行）。
  // #252 把这批全部改成「常量 + replaceAll」，所以现在应为 0。
  //
  // 断言写「等于 0」而不是「小于 11」：小于 11 时改一半也能过。
  test('CL-05 widget 参数位里没有含插值的中文字面量（0 处）', () {
    final List<String> offenders = <String>[];
    for (final File f in _libFiles()) {
      final String src = _stripComments(f.readAsStringSync());
      for (final RegExpMatch m in _site.allMatches(src)) {
        final String body = m.group(1) ?? m.group(2) ?? '';
        if (!_cjk.hasMatch(body)) continue;
        if (!body.contains(r'$')) continue;
        offenders.add('${f.path}\t$body');
      }
    }
    expect(
      offenders,
      isEmpty,
      reason: '这些位置仍是含插值的内联中文，应改成「常量 + replaceAll」：\n${offenders.join('\n')}',
    );
  });

  // CL-06（#252 新增）：带占位符的常量，其占位符集合与调用点填充集合一致。
  //
  // 判据：对每个「值含 {name}」的带键注释常量，在源码里找它的调用点，
  // 每个 `replaceAll('{x}', …)` 的 x 必须出现在登记文案的占位符里，且反过来也成立。
  // 缺一个占位符 → 界面上会露出 `{name}` 原文；多一个 → 填了不存在的洞。
  test('CL-06 占位符常量与调用点填充一一对应', () {
    // 先确认文案库能读（读不到时下面的解析会静默扫到 0 个，那是假绿）。
    final Map<String, String> copy = _loadCopy();
    expect(copy.length, greaterThanOrEqualTo(500), reason: '文案库键数太少');
    final List<File> files = _libFiles();
    final StringBuffer all = StringBuffer();
    final Map<String, String> declFile = <String, String>{};
    for (final File f in files) {
      final String t = f.readAsStringSync();
      all.write(t);
      all.write('\n');
      for (final RegExpMatch m in _decl.allMatches(t)) {
        declFile[m.group(3)!] = f.path;
      }
    }
    final String src = all.toString();

    final List<String> problems = <String>[];
    int checked = 0;
    declFile.forEach((String name, String file) {
      // 该常量的值（从 _decl 里取）
      String? value;
      for (final RegExpMatch m in _decl.allMatches(
        File(file).readAsStringSync(),
      )) {
        if (m.group(3) == name) {
          value = m.group(4);
          break;
        }
      }
      if (value == null || !value.contains('{')) return;
      final Set<String> want = RegExp(
        r'\{([^}]+)\}',
      ).allMatches(value).map((RegExpMatch m) => m.group(1)!).toSet();
      // 找调用点：name 后（可跨空白）跟 .replaceAll(
      final Set<String> got = <String>{};
      int from = 0;
      bool found = false;
      while (true) {
        final int k = src.indexOf(name, from);
        if (k < 0) break;
        from = k + name.length;
        int p = from;
        while (p < src.length && ' \n\r\t'.contains(src[p])) {
          p++;
        }
        if (!src.startsWith('.replaceAll(', p)) continue;
        found = true;
        // 按括号配对精确读完整条 replaceAll 链（不用固定窗口——
        // 固定窗口会跨到下一个调用点，把别的常量的占位符算进来）。
        final String chain = _readReplaceChain(src, p);
        for (final RegExpMatch m in RegExp(
          r"\.replaceAll\(\s*'\{([^}]+)\}'",
        ).allMatches(chain)) {
          got.add(m.group(1)!);
        }
      }
      if (!found) return; // 常量已声明但暂无调用点，不判红
      checked++;
      if (want.difference(got).isNotEmpty || got.difference(want).isNotEmpty) {
        problems.add(
          '$name（${declFile[name]}）登记=${want.join(",")} 调用=${got.join(",")}',
        );
      }
    });
    expect(
      checked,
      greaterThanOrEqualTo(80),
      reason: '只核到 $checked 个占位符常量，多半解析没生效',
    );
    expect(problems, isEmpty, reason: '占位符与填充不匹配：\n${problems.join('\n')}');
  });

  // CL-06b（#252 新增，变异验证补的）：每个占位符的填充值必须用对变量。
  //
  // 为什么要有这一条：CL-06 只核「占位符名有没有被 replaceAll」，不核「填进去的是不是那个变量」。
  // 变异实测：把 `recycleCountTotal.replaceAll('{count}', '$count')` 改成 `'$days'`，
  // CL-01…CL-07 全绿——占位符名对得上，但界面会显示错值。这条就是补那个洞。
  //
  // 判据：填充值里必须出现占位符名（忽略前导下划线与大小写）。
  //  - `{count}` 填 `'$count'` ✓；填 `'$days'` ✗
  //  - `{collectedAt}` 填三目表达式（内含 collectedAt）✓
  //  - `{lastSyncAt}` 填 `_formatTime(_lastSyncAt)` ✓（去掉前导下划线后含 lastSyncAt）
  //
  // 范围：只核「对照表 84 行」涉及的那些常量。不核全部带键注释常量——
  // `link.add.recognized` 的 `{平台}`、`tier.blocked.batch` 的 `{n}`/`{list}`
  // 这些是 #206/#220 更早的写法，占位符名与变量名本来就不同名，
  // 拿这条判据去核它们会误报（实测 3 条）。它们不在本卡范围。
  test('CL-06b 占位符填充值必须引用同名变量（本卡 84 行的常量）', () {
    // 从对照表读「本卡涉及哪些键」——期望值来源独立于被测代码。
    final File csv = File('../../../../../copy/带占位符内联文案对照表.csv');
    expect(csv.existsSync(), isTrue, reason: '对照表必须存在：${csv.path}');
    final Set<String> inScope = <String>{};
    for (final String line in csv.readAsLinesSync().skip(1)) {
      if (line.trim().isEmpty) continue;
      // 必须用引号感知的切分：「代码里的原文」列里含逗号（如 `String path) => '已导出…'`），
      // 直接 split(',') 会让键名列错位（实测只解析出 67 个键，实际 84 行）。
      final List<String> c = _splitCsvLine(line);
      if (c.length < 3) continue;
      inScope.add(c[2].trim());
    }
    expect(
      inScope.length,
      greaterThanOrEqualTo(80),
      reason: '对照表只解析出 ${inScope.length} 个键，多半读错了文件',
    );

    final List<File> files = _libFiles();
    final StringBuffer all = StringBuffer();
    final Map<String, String> declFile = <String, String>{};
    final Map<String, String> declKey = <String, String>{};
    for (final File f in files) {
      final String t = f.readAsStringSync();
      all.write(t);
      all.write('\n');
      for (final RegExpMatch m in _decl.allMatches(t)) {
        declFile[m.group(3)!] = f.path;
        declKey[m.group(3)!] = m.group(1)!;
      }
    }
    final String src = all.toString();

    final List<String> problems = <String>[];
    int checked = 0;
    declFile.forEach((String name, String file) {
      // 只核本卡范围内的键
      if (!inScope.contains(declKey[name])) return;
      int from = 0;
      while (true) {
        final int k = src.indexOf(name, from);
        if (k < 0) break;
        from = k + name.length;
        int p = from;
        while (p < src.length && ' \n\r\t'.contains(src[p])) {
          p++;
        }
        if (!src.startsWith('.replaceAll(', p)) continue;
        final String chain = _readReplaceChain(src, p);
        // 逐个 (占位符, 填充) 核
        for (final RegExpMatch m in RegExp(
          r"\.replaceAll\(\s*'\{([^}]+)\}'\s*,\s*([\s\S]+?)\)(?=\s*(?:\.replaceAll|$|,|\)))",
        ).allMatches(chain)) {
          final String ph = m.group(1)!;
          final String fill = m.group(2)!;
          checked++;
          // 归一：去掉 $ { } 引号 前导下划线，转小写
          final String norm = fill
              .replaceAll(RegExp(r'[\$\{\}\x27\s]'), '')
              .replaceAll('_', '')
              .toLowerCase();
          final String phNorm = ph.replaceAll('_', '').toLowerCase();
          if (!norm.contains(phNorm)) {
            problems.add('$name（${declFile[name]}）{$ph} 填的是 [$fill]');
          }
        }
      }
    });
    expect(
      checked,
      greaterThanOrEqualTo(80),
      reason: '只核到 $checked 个 replaceAll，多半解析没生效',
    );
    expect(
      problems,
      isEmpty,
      reason: '这些占位符填的不是同名变量（界面会显示错值）：\n${problems.join('\n')}',
    );
  });

  // CL-07（#252 新增）：反向断言——界面上的中文 widget 字面量总数不增加。
  //
  // #252 前：#241 交单时 0 处纯字面量 + 11 处插值 = 11 处「含中文的 widget 字面量」。
  // 本卡结束后应为 0（全部按名引用）。这条同时防「改完又顺手加新字面量」。
  test('CL-07 含中文的 widget 字面量总数从 11 降到 0', () {
    const int baseline = 11;
    int now = 0;
    for (final File f in _libFiles()) {
      final String src = _stripComments(f.readAsStringSync());
      for (final RegExpMatch m in _site.allMatches(src)) {
        final String body = m.group(1) ?? m.group(2) ?? '';
        if (_cjk.hasMatch(body)) now++;
      }
    }
    expect(now, lessThan(baseline), reason: '本卡结束后必须比改前 11 处少');
    expect(now, 0, reason: '首版目标是把这 11 处全部改成按名引用');
  });
}
