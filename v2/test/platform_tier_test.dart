import 'package:flutter_test/flutter_test.dart';

import 'package:bookmarkhub_android/domain/sync/sync_unit.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_unit_strings.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_unit_ui.dart';

void main() {
  group('四档档位（#195 §2/§3）', () {
    test('逐平台档位写死：可用 / 需真机 / 需适配 / 不可行', () {
      expect(SyncPlatform.bilibili.tier, PlatformTier.available);
      expect(SyncPlatform.zhihu.tier, PlatformTier.available);
      expect(SyncPlatform.xiaohongshu.tier, PlatformTier.available);
      expect(SyncPlatform.xiaoheihe.tier, PlatformTier.available);
      expect(SyncPlatform.tieba.tier, PlatformTier.unavailable);
    });

    test('只有「可用」档能勾选（#195 §4.1）', () {
      expect(SyncPlatform.bilibili.selectable, isTrue);
      expect(SyncPlatform.zhihu.selectable, isTrue);
      expect(SyncPlatform.xiaohongshu.selectable, isTrue);
      expect(SyncPlatform.xiaoheihe.selectable, isTrue);
      expect(SyncPlatform.tieba.selectable, isFalse);
    });

    test('贴吧文案逐字：去掉「可以手动添加」这个不存在的承诺', () {
      expect(unitTiebaBlocked, '贴吧暂不支持自动同步收藏。');
      expect(unitTiebaBlocked.contains('手动添加'), isFalse);
    });

    test('角标与说明卡文案按 #206 登记的 key 取', () {
      expect(SyncPlatform.xiaohongshu.tierBadge, '');
      expect(SyncPlatform.xiaoheihe.tierBadge, '');
      expect(SyncPlatform.tieba.tierBadge, '暂不支持');
      expect(SyncPlatform.xiaoheihe.tierExplanation, '');
      expect(SyncPlatform.tieba.tierExplanation, '贴吧暂不支持自动同步收藏。');
    });

    test('小红书已接入应用内登录，不再走「需应用内登录」说明卡', () {
      expect(SyncPlatform.xiaohongshu.tierExplanationOn(isAndroid: false), '');
      expect(SyncPlatform.xiaohongshu.tierExplanationOn(isAndroid: true), '');
    });
  });
}
