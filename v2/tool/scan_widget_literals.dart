// 这是命令行扫描工具，输出就是它的产出（print 到 stdout 供人读与脚本抓）。
// `avoid_print` 针对的是 app 代码里的调试打印，对 CLI 工具不适用。
// 用文件级 ignore 而不是把 tool/** 加进 analysis_options.yaml 的 exclude：
// 那会改动共享配置，且会让 tool/ 下其他真正需要检查的问题也一起漏掉。
// ignore_for_file: avoid_print

// #241 甲口径补扫：只数「出现在 widget 参数里的中文字面量」。
//
// 判据（墨渊 #241 seq 10 裁定）：
//  - 只扫 v2/lib 的 .dart；
//  - 只取 `Text(` / `const Text(` / `title:` / `label:` / `hintText:` 后面紧跟的
//    字符串字面量；
//  - **排除插值**（含 ${...} 或 $x 的串不算「写死」，它们已经拼了变量）；
//  - 输出时标出「文案库里有没有逐字相同的登记」。
//
// 跑法（在 v2/ 下）：
//   dart run tool/scan_widget_literals.dart
//
// ── 本文件的历史（#293）──────────────────────────────────────────────
// 这个脚本原在 `.tmp/m241/old-tool/`，**写出来之后从未跑通过**：L19 的正则
// 多了一个无配对的右括号，构造 RegExp 时抛 `Unmatched ')'`。修法见下方 _sites。
//
// 另修了两处让脚本能真正跑起来的问题：
//  1. 原来 `Directory('lib')` 与 `File('../../../../../copy/ui-strings.json')`
//     是相对**当前工作目录**的，从别的目录跑就崩。改成相对**脚本自身位置**解析。
//  2. 原来文案库路径写死五个 `../`，从 `v2/tool/` 出发到仓库根是四个 `../`
//     （tool → v2 → app → bookmark_hub → rust），原路径差一级。
import 'dart:convert';
import 'dart:io';

final RegExp _cjk = RegExp(r'[\u4e00-\u9fff]');

/// widget 参数位置 → 其后的中文字面量。
/// 1 = 单引号字面量体，2 = 双引号字面量体。
///
/// **#293 修的正则 bug**：原写法把 `const Text(` 放在 `(?:...)` 组**外面**，
/// 于是多出一个无配对的 `)`（左 8 右 9），RegExp 构造即抛 `Unmatched ')'`。
/// 正确写法是把它作为**第 2 个候选**放进同一个组里。
final RegExp _sites = RegExp(
  r'(?:Text\(\s*|const\s+Text\(\s*|title:\s*(?:const\s+)?'
  r'|label:\s*(?:const\s+)?|hintText:\s*(?:const\s+)?)'
  r"'((?:[^'\\\n]|\\.)*)'"
  r'|"((?:[^"\\\n]|\\.)*)"',
);

/// 去掉注释（不动字符串内容）。
String _stripComments(String source) {
  final StringBuffer out = StringBuffer();
  bool inBlock = false, inLine = false, inString = false;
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

void main() {
  // 以脚本自身位置为基准，不依赖当前工作目录。
  // 本文件在 v2/tool/ 下，所以 v2 根是它的父目录。
  final String toolDir = File(Platform.script.toFilePath()).parent.path;
  final String v2Dir = Directory(toolDir).parent.path;
  final String libDir = '$v2Dir${Platform.pathSeparator}lib';

  final Directory lib = Directory(libDir);
  if (!lib.existsSync()) {
    stderr.writeln('找不到 lib 目录: $libDir');
    exit(2);
  }

  final List<File> files =
      lib
          .listSync(recursive: true)
          .whereType<File>()
          .where((File f) => f.path.endsWith('.dart'))
          .toList()
        ..sort((File a, File b) => a.path.compareTo(b.path));

  // 文案库：从 v2 往上找到 copy/ui-strings.json（逐级上溯，不写死 ../ 层数）。
  final Set<String> registered = <String>{};
  File? copyFile;
  Directory probe = Directory(v2Dir);
  for (int i = 0; i < 8; i++) {
    final File cand = File(
      '${probe.path}${Platform.pathSeparator}copy${Platform.pathSeparator}ui-strings.json',
    );
    if (cand.existsSync()) {
      copyFile = cand;
      break;
    }
    final Directory up = probe.parent;
    if (up.path == probe.path) break;
    probe = up;
  }
  if (copyFile != null) {
    final Object? decoded = jsonDecode(copyFile.readAsStringSync());
    final List<dynamic> list = decoded is Map
        ? (decoded['strings'] as List<dynamic>? ?? <dynamic>[])
        : (decoded as List<dynamic>);
    for (final dynamic e in list) {
      if (e is Map && e['text'] is String) {
        registered.add((e['text'] as String).trim());
      }
    }
  } else {
    stderr.writeln('未找到 copy/ui-strings.json，registered 统计将为 0');
  }

  final List<String> hits = <String>[];
  final Set<String> uniqueTexts = <String>{};
  int interpolated = 0;

  for (final File f in files) {
    final String src = _stripComments(f.readAsStringSync());
    for (final RegExpMatch m in _sites.allMatches(src)) {
      final String body = m.group(1) ?? m.group(2) ?? '';
      if (!_cjk.hasMatch(body)) continue;
      // 排除插值：含 ${...} 或 $x 的串不算「写死」。
      if (body.contains(r'$')) {
        interpolated++;
        continue;
      }
      int line = 1;
      for (int i = 0; i < m.start && i < src.length; i++) {
        if (src.codeUnitAt(i) == 0x0A) line++;
      }
      uniqueTexts.add(body);
      final bool reg = registered.contains(body.trim());
      hits.add('${reg ? "REGISTERED" : "no-key    "}\t${f.path}:$line\t$body');
    }
  }

  final int registeredCount = hits
      .where((String h) => h.startsWith('REGISTERED'))
      .length;

  print('WIDGET_SCAN files=${files.length}');
  print('WIDGET_SCAN widget_cjk_literals=${hits.length}');
  print('WIDGET_SCAN unique_texts=${uniqueTexts.length}');
  print('WIDGET_SCAN registered_hits=$registeredCount');
  print('WIDGET_SCAN no_key_hits=${hits.length - registeredCount}');
  print('WIDGET_SCAN skipped_interpolated=$interpolated');
  print('WIDGET_SCAN registered_source=${copyFile?.path ?? "(none)"}');
  print('---- 明细（REGISTERED = 文案库有逐字登记）----');
  for (final String h in hits) {
    print(h);
  }
}
