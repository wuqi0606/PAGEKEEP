/// 数据层 [Platform] 与展示层 [CmpPlatform] 的映射（登录域本地副本）。
///
/// 平台名只来自组件枚举，页面不写死；与 onboard 域的同一映射保持独立，
/// 避免登录域 import 别的页面域。
library;

import '../../core/core.dart';
import '../../ui/cmp_foundation.dart';

/// Platform → CmpPlatform。
CmpPlatform loginPlatformOf(Platform platform) {
  switch (platform) {
    case Platform.bilibili:
      return CmpPlatform.bilibili;
    case Platform.zhihu:
      return CmpPlatform.zhihu;
    case Platform.tieba:
      return CmpPlatform.tieba;
    case Platform.xiaohongshu:
      return CmpPlatform.xiaohongshu;
    case Platform.xiaoheihe:
      return CmpPlatform.xiaoheihe;
    case Platform.browser:
      return CmpPlatform.browser;
  }
}

/// 平台展示文字（B站/知乎/…）。
String loginPlatformLabel(Platform platform) => loginPlatformOf(platform).label;
