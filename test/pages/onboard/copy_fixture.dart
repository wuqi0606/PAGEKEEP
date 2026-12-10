/// 接入与同步域测试夹具：载入 copy/ui-strings.json 作为文案源。
///
/// 与生产同一份文件（app/../copy/ui-strings.json），保证「页面用到的 key
/// 一定在文案库里」可机检；测试不复制文案，避免两处漂移。
library;

import 'dart:io';

import 'package:bookmark_hub/pages/onboard/onboard.dart';

/// 载入文案（仓库根目录 copy/ui-strings.json）。
OnboardCopy loadOnboardCopy() {
  final File file = File('../copy/ui-strings.json');
  if (!file.existsSync()) {
    throw StateError('未找到文案文件：${file.absolute.path}');
  }
  return OnboardCopy.fromJson(file.readAsStringSync());
}
