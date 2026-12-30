import 'dart:io';

import 'package:bookmarkhub_android/domain/sync/sync_unit.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_unit_strings.dart';
import 'package:bookmarkhub_android/features/sync_units/sync_unit_ui.dart';

extension SyncPlatformUi on SyncPlatform {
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

  String get tierExplanation =>
      tierExplanationOn(isAndroid: Platform.isAndroid);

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

  String get tierCondition => tierBadge;
}

extension SyncUnitUi on SyncUnit {
  String get rowSubtitle => unitRowPlatformFolderCount
      .replaceAll('{label}', platform.label)
      .replaceAll('{folderName}', folderName)
      .replaceAll('{itemCount}', '$itemCount');
}

String folderFailureMessage(
    SyncPlatform platform, FolderLoadFailure failure) {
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
      return platform.tierExplanation;
  }
}
