/// 页面层的小格式化：日期/数字转文字，文字本身仍走 copy/。
library;

import 'copy.dart';

/// 上次同步时间展示（本地时区、分钟精度）；[time] 为 null 时用「时间未知」文案。
String formatOnboardTime(OnboardCopy copy, DateTime? time) {
  if (time == null) {
    return copy.text('status.time_unknown');
  }
  final DateTime local = time.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)} '
      '${two(local.hour)}:${two(local.minute)}';
}
