/// V2 新界面文案常量（供 copy_literal 门禁按名引用）。
library;

import 'package:bookmarkhub_android/domain/platform/platform.dart';
import 'package:bookmarkhub_android/ui/strings.dart';

/// 顶栏账号信息：未读取到本机凭证时的兜底。
const String v2AccountNoLogin = '未登录';

/// 顶栏账号信息：单个平台。
String v2AccountOne(String platform) => '已登录 · $platform';

/// 顶栏账号信息：多个平台。
String v2AccountMany(int count) => '已登录 · $count 个平台';

const String v2AccountPanelTitle = '已登录平台';
const String v2AccountLoginOther = '登录其他平台';
const String v2AccountEmpty = '还没有登录平台';
const String v2OpenInBrowser = '在浏览器中打开';
const String v2ProfileOpenFailed = '无法打开浏览器，请稍后重试';

String v2PlatformLabelOf(String id) => switch (id) {
  platformBilibili => platformBilibiliLabel,
  platformZhihu => platformZhihuLabel,
  platformXiaoheihe => platformXiaoheiheLabel,
  _ => id,
};

const String v2AutoParseHint = '自动解析标题与正文，无需手动修改';
const String v2TitleMissingBadge = '标题待补';
const String v2GoneBadge = '已失效';
const String v2SearchPlaceholder = '搜索收藏、作者、标签…';
const String settingsSubtitle = '通用偏好、平台账号、存储与隐私都在这里管理';
