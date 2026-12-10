/// 登录域测试夹具：载入 copy/ui-strings.json 作为文案源。
///
/// 与生产同一份文件（仓库根目录 copy/ui-strings.json），页面用到的 key
/// 缺一个就 fail-fast，避免测试里复制字面量。
library;

import 'dart:io';

import 'package:bookmark_hub/pages/login/login.dart';

/// 载入文案（仓库根目录 copy/ui-strings.json）。
LoginCopy loadLoginCopy() {
  final File file = File('../copy/ui-strings.json');
  if (!file.existsSync()) {
    throw StateError('未找到文案文件：${file.absolute.path}');
  }
  return LoginCopy.fromJson(file.readAsStringSync());
}
