import 'dart:io';
import 'package:bookmarkhub_android/data/platform/adapters.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_unit_strings.dart';

// ── 数据模型 ───────────────────────────────────────────────────────

/// 平台档位（#195 §2 的四档：面向用户的可用性）。
///
/// 与 #136 的技术三档不冲突：#136 说「能不能采」，这里说「我现在能不能用」。
enum PlatformTier {
  /// 可用：正常勾选与同步（B站、知乎、小黑盒）。
  available,

  /// 需真机：技术上能做，但只能在安卓应用内 WebView 里做（小红书）。
  needDevice,

  /// 需适配：接口存在，但需要本仓尚未实现的能力（当前无平台使用）。
  needAdapter,

  /// 不可行：用户登录态下也拿不到该列表（贴吧）。
  unavailable,
}

enum SyncPlatform { bilibili, zhihu, xiaohongshu, xiaoheihe, tieba }

extension SyncPlatformInfo on SyncPlatform {
  String get label {
    switch (this) {
      case SyncPlatform.bilibili:
        return 'B站';
      case SyncPlatform.zhihu:
        return '知乎';
      case SyncPlatform.xiaohongshu:
        return '小红书';
      case SyncPlatform.xiaoheihe:
        return '小黑盒';
      case SyncPlatform.tieba:
        return '贴吧';
    }
  }

  /// 档位（#195 §3 逐平台写死）。
  PlatformTier get tier {
    switch (this) {
      case SyncPlatform.bilibili:
      case SyncPlatform.zhihu:
      case SyncPlatform.xiaoheihe:
        return PlatformTier.available;
      case SyncPlatform.xiaohongshu:
        return PlatformTier.needDevice;
      case SyncPlatform.tieba:
        return PlatformTier.unavailable;
    }
  }

  /// 只有「可用」档能勾选（#195 §4.1）。
  bool get selectable => tier == PlatformTier.available;

  /// 档位角标文字（#206 的 key）。
  String get tierBadge {
    switch (tier) {
      case PlatformTier.available:
        return '';
      case PlatformTier.needDevice:
        return tierNeedDeviceBadge;
      case PlatformTier.needAdapter:
        return tierNeedAdapterBadge;
      case PlatformTier.unavailable:
        return tierUnavailableBadge;
    }
  }

  /// 档位说明卡的原因正文（照引 #195 §5 / #206 的 key）。
  ///
  /// 小红书**按端取**：PC 行用 `tier.need_device.pc`（带「电脑上暂时不行」这个原因），
  /// 安卓行用 `tier.need_device.android`（#195 §4.1 与 #202 §3.2 原本就是按端分行）。
  String get tierExplanation =>
      tierExplanationOn(isAndroid: Platform.isAndroid);

  /// 按端取说明文案（`isAndroid` 可注入，测试用）。
  String tierExplanationOn({required bool isAndroid}) {
    switch (tier) {
      case PlatformTier.available:
        return '';
      case PlatformTier.needDevice:
        return isAndroid ? tierNeedDeviceAndroid : tierNeedDevicePc;
      case PlatformTier.needAdapter:
        return tierNeedAdapter;
      case PlatformTier.unavailable:
        return unitTiebaBlocked;
    }
  }

  /// 说明卡标题里的「{condition}」。
  String get tierCondition => tierBadge;
}

class PlatformFolder {
  const PlatformFolder({required this.id, required this.name, this.count = 0});

  /// 「全部收藏」的 id 为空字符串，按空值参与唯一判定。
  final String id;
  final String name;
  final int count;
}

enum FolderLoadFailure {
  network,
  loginExpired,
  rateLimited,
  noFolders,
  unavailable
}

String folderFailureMessage(SyncPlatform platform, FolderLoadFailure failure) {
  switch (failure) {
    case FolderLoadFailure.network:
      return failNetwork(platform.label);
    case FolderLoadFailure.loginExpired:
      return failLoginExpired(platform.label);
    case FolderLoadFailure.rateLimited:
      return failRateLimited(platform.label);
    case FolderLoadFailure.noFolders:
      return failNoFolders(platform.label);
    case FolderLoadFailure.unavailable:
      // 不可用档不是「失败」，是「这个平台现在用不了」：给档位说明，不给失败话术。
      return platform.tierExplanation;
  }
}

class FolderLoadResult {
  const FolderLoadResult.folders(this.folders) : failure = null;

  const FolderLoadResult.failed(this.failure) : folders = null;

  final List<PlatformFolder>? folders;
  final FolderLoadFailure? failure;
}

enum SyncUnitStatus { normal, syncing, failed }

class SyncUnit {
  const SyncUnit({
    required this.id,
    required this.platform,
    required this.folderId,
    required this.folderName,
    required this.name,
    this.itemCount = 0,
    this.status = SyncUnitStatus.normal,
  });

  final String id;
  final SyncPlatform platform;
  final String folderId;
  final String folderName;
  final String name;
  final int itemCount;
  final SyncUnitStatus status;

  String get rowSubtitle => unitRowPlatformFolderCount
      .replaceAll('{label}', platform.label)
      .replaceAll('{folderName}', folderName)
      .replaceAll('{itemCount}', '$itemCount');

  SyncUnit copyWith({int? itemCount, SyncUnitStatus? status}) => SyncUnit(
        id: id,
        platform: platform,
        folderId: folderId,
        folderName: folderName,
        name: name,
        itemCount: itemCount ?? this.itemCount,
        status: status ?? this.status,
      );
}

class UnitDraft {
  const UnitDraft({
    required this.platform,
    required this.folderId,
    required this.folderName,
    required this.name,
  });

  final SyncPlatform platform;
  final String folderId;
  final String folderName;
  final String name;
}

class UniqueConflict {
  const UniqueConflict({required this.folderName, required this.unitName});

  final String folderName;
  final String unitName;
}

class SaveUnitsResult {
  const SaveUnitsResult.saved(this.units)
      : conflicts = const <UniqueConflict>[],
        lockChanged = false,
        unavailablePlatform = null;

  const SaveUnitsResult.conflicts(this.conflicts)
      : units = const <SyncUnit>[],
        lockChanged = false,
        unavailablePlatform = null;

  const SaveUnitsResult.lockChanged()
      : units = const <SyncUnit>[],
        conflicts = const <UniqueConflict>[],
        lockChanged = true,
        unavailablePlatform = null;

  /// 保存前拦截：该平台档位不可用，**不创建单元**（#195 §4.2）。
  const SaveUnitsResult.unavailable(this.unavailablePlatform)
      : units = const <SyncUnit>[],
        conflicts = const <UniqueConflict>[],
        lockChanged = false;

  final List<SyncUnit> units;
  final List<UniqueConflict> conflicts;
  final bool lockChanged;

  /// 被拦下的平台（不可用档）。
  final SyncPlatform? unavailablePlatform;
}

// ── 仓库（内存态；测试可注入假实现）────────────────────────────────

/// 按平台与 Cookie 提供适配器（测试可注入假适配器，不打真人账号）。
typedef PlatformAdapterProvider = PlatformAdapter? Function(
  SyncPlatform platform,
  String cookie,
);
