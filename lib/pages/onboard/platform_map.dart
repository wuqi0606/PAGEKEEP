/// 数据层 [Platform] 与展示层 [CmpPlatform] 的映射。
///
/// 平台名（B站/知乎/…）只来自组件枚举，页面不写死；未知平台按 browser 兜底。
library;

import '../../core/core.dart';
import '../../ui/cmp_foundation.dart';

/// Platform → CmpPlatform。
CmpPlatform cmpPlatformOf(Platform platform) {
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
