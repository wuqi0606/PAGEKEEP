import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'adapters.dart';
import 'api.dart';
import 'http_transport.dart';
import 'sync_pipeline.dart';
import 'ui/theme/app_theme.dart';
import 'ui/theme/tokens.dart';
import 'ui/widgets/cmp.dart';

// ── 文案（逐字照 #145《同步单元业务口径与失败文案》）────────────────

const String unitEmptyTitle = '还没有同步单元';

/// `unit.empty.cta`：空态与新建对话框的入口按钮。
const String unitEmptyCta = '新建同步单元';

/// 页头主按钮（与空态 CTA 区分，避免同文案出现两处）。
const String unitNewActionLabel = '新建单元';
const String unitPickOne = '先选一个收藏夹';
const String unitBatchConfirm = '确认创建';
const String unitBatchBack = '返回修改';
const String unitBindTaken = '该收藏夹已绑定';
const String unitBindKnow = '知道了';
const String unitBindGo = '去看看那个单元';
const String unitLockTitle = '同步单元刚被改过';
const String unitLockRetry = '刷新并重试';
const String unitLockCancel = '取消';
const String unitDelTitle = '删除同步单元？';
const String unitDelConfirm = '删除';
const String unitDelCancel = '取消';
const String unitTiebaBlocked = '贴吧暂不支持自动同步收藏。';

/// `unit.sync_action`：单元行上的同步按钮提示。
const String unitSyncAction = '同步';

/// `status.syncing_now`：单元同步中的状态文案。
const String statusSyncingNow = '正在同步…';

/// `unit.sync_progress`：批量同步时的进度文案。
const String unitSyncProgress = '正在同步 {done}/{total} 个单元…';

String unitSyncProgressText(int done, int total) =>
    unitSyncProgress.replaceAll('{done}', '$done').replaceAll('{total}', '$total');

// ── 本文件界面用到的通用文案键（#241 收口：界面中文一律按名引用）──────────

/// `nav.sync_units`：同步单元页标题与侧栏入口。
const String navSyncUnits = '同步单元';

/// `btn.edit`：单元行上的编辑按钮提示。
const String btnEdit = '编辑';

/// `btn.delete`：单元行上的删除按钮提示。
const String btnDelete = '删除';

/// `btn.cancel`：新建单元各步的取消。
const String btnCancel = '取消';

/// `btn.back`：新建单元各步的返回。
const String btnBack = '返回';

/// `btn.next`：新建单元的下一步。
const String btnNext = '下一步';

/// `btn.close`：档位拦截横幅的关闭提示。
const String btnClose = '关闭';

/// `btn.retry`：收藏夹加载失败后的重试。
///
/// 名字带 Folders 后缀是因为 `ui.dart` 同时导入本文件与 `tag_management.dart`，
/// 后者已有 `btnRetry`；同名会让导入方出现歧义引用。
const String btnRetryFolders = '重试';

/// `btn.relogin`：登录态过期后的重新登录。
const String btnRelogin = '重新登录';

/// `btn.select_all`：收藏夹列表全选。
const String btnSelectAll = '全选';

// ── 档位文案（按 #206 登记在 copy/ 里的 key 名引用，文本与 ui-strings.csv 一致）──

/// `tier.need_device.badge`：小红书档角标。
const String tierNeedDeviceBadge = '需应用内登录';

/// `tier.need_device.pc`：小红书需真机说明（PC 版）。
/// `tier.need_device.pc`：小红书需真机说明（PC 版）。
///
/// #220 定稿：带「电脑上暂时不行」这个原因——PC 用户要知道**为什么这台机器上不行**。
const String tierNeedDevicePc =
    '小红书要在手机应用内登录后才能同步；电脑上暂时不行，这条登录路径我们还没做，做好之后就能用。';

/// `tier.need_device.android`：小红书需真机说明（安卓版）。
///
/// 本轮 PC 与安卓**两端都灰显**（安卓的应用内登录路径本轮没实现），
/// 所以两端统一用这一句——它不承诺「换手机就能用」。
const String tierNeedDeviceAndroid = '小红书要在应用内登录后才能同步；应用内登录我们还没做，做好之后就能用。';

/// `tier.need_adapter`：小黑盒需适配说明。
const String tierNeedAdapter = '小黑盒的接口每次都要算一串校验码，我们还没做这块；做好之后这里就能用，现在先不占你时间。';

/// `tier.need_adapter.badge`：小黑盒档角标。
const String tierNeedAdapterBadge = '待适配';

/// `tier.unavailable.badge`：贴吧档角标。
const String tierUnavailableBadge = '暂不支持';

/// `tier.card.title`：不可用档说明卡标题（{platform}：{condition}）。
const String tierCardTitle = '{platform}：{condition}';

/// `tier.action.guide`：说明卡的下一步。
const String tierActionGuide = '看使用指南';

/// `tier.action.dismiss`：说明卡的关闭按钮。
const String tierActionDismiss = '知道了';

/// `tier.blocked.batch`：批量创建里含多个不可用平台时的拦截横幅。
const String tierBlockedBatch = '有 {n} 个平台现在还不能同步：{list}';

/// `unit.tier_changed`：平台档位后来变了时，单元上的角标。
const String unitTierChanged = '这个平台现在需要{条件}';
const String unitStatusOk = '正常';
const String unitStatusFailed = '同步失败';
const String unitEmptyFolder = '这个收藏夹里还没有内容';
const String unitAllFavoriteSuffix = '全部收藏';
const String unitRenameTitle = '重命名同步单元';

/// `unit.rename_save`：重命名对话框的保存。
const String unitRenameSave = '保存';

// ── #252：带占位符的文案常量（值逐字等于 copy/ui-strings.json 的登记文案）──

/// `unit.will_create`：批量创建标题。
const String unitWillCreate = '将创建 {count} 个同步单元';

String unitBatchTitle(int count) =>
    unitWillCreate.replaceAll('{count}', '$count');

/// `unit.will_create_detail`：批量创建正文。
const String unitWillCreateDetail =
    '这次会创建：{folderNames}。确认后开始创建，重复的收藏夹会提示「该收藏夹已绑定」并跳过。';

String unitBatchBody(List<String> folderNames) =>
    unitWillCreateDetail.replaceAll('{folderNames}', folderNames.join('、'));

/// `unit.folder_already_bound`：收藏夹已有同步单元。
const String unitFolderAlreadyBound =
    '「{folderName}」已经有一个同步单元了：{unitName}。换个收藏夹，或者直接去那个单元看。';

String unitBindBody(String folderName, String unitName) =>
    unitFolderAlreadyBound
        .replaceAll('{folderName}', folderName)
        .replaceAll('{unitName}', unitName);

/// `unit.lock_conflict`：同步单元在别处被改过。
const String unitLockConflict =
    '你打开这个窗口之后，同步单元在别处有变动（{change}）。这次保存没有生效，刷新后再试一次。';

String unitLockBody(String change) =>
    unitLockConflict.replaceAll('{change}', change);

/// `unit.delete_body`：删除同步单元确认框正文（前半）。
const String unitDeleteBody =
    '「{unitName}」会从同步单元列表移除，之后不再自动同步{platform}的「{folderName}」。';

/// `unit.deleted_keep_items`：删除同步单元确认框正文（后半）。
const String unitDeletedKeepItems = '已经导入收藏箱的 {count} 条内容仍留在收藏箱，不会跟着删除。';

String unitDelBody(
        String unitName, String platform, String folderName, int count) =>
    unitDeleteBody
        .replaceAll('{unitName}', unitName)
        .replaceAll('{platform}', platform)
        .replaceAll('{folderName}', folderName) +
    unitDeletedKeepItems.replaceAll('{count}', '$count');

/// `unit.deleted_note`：删除后的提示。
const String unitDeletedNote = '已删除同步单元；已导入的 {count} 条内容仍在收藏箱';

String unitDelDone(int count) =>
    unitDeletedNote.replaceAll('{count}', '$count');

/// `unit.bound_skipped`：已绑定的收藏夹被跳过。
const String unitBoundSkipped = '有 {count} 个收藏夹已绑定，已跳过';

String unitBoundSummary(int count) =>
    unitBoundSkipped.replaceAll('{count}', '$count');

/// `fail.slow_or_unreachable`：平台响应太慢或连不上。
const String failSlowOrUnreachable = '{platform}响应太慢或连不上，请检查网络后再试。';

String failNetwork(String platform) =>
    failSlowOrUnreachable.replaceAll('{platform}', platform);

/// `fail.auth_expired_read_folders_period`：登录过期读不到收藏夹（带句号）。
const String failAuthExpiredReadFoldersPeriod =
    '{platform}的登录已过期，需要重新登录才能读收藏夹。';

String failLoginExpired(String platform) =>
    failAuthExpiredReadFoldersPeriod.replaceAll('{platform}', platform);

/// `fail.rate_limited_30min_long`：平台限流（长版）。
const String failRateLimited30minLong = '{platform}暂时限制了访问，请过 30 分钟再试，别连着重试。';

String failRateLimited(String platform) =>
    failRateLimited30minLong.replaceAll('{platform}', platform);

/// `unit.no_folders_platform`：该平台还没有收藏夹。
const String unitNoFoldersPlatform = '这个账号在{platform}还没有收藏夹，先去平台上建一个吧。';

String failNoFolders(String platform) =>
    unitNoFoldersPlatform.replaceAll('{platform}', platform);

/// `unit.name_with_suffix`：同名单元加序号后缀。
const String unitNameWithSuffix = '{name}（{suffix}）';

/// `unit.row_platform_folder_count`：同步单元行副标题。
const String unitRowPlatformFolderCount =
    '{label} · {folderName} · {itemCount} 条';

/// `sync.count_items`：收藏夹条数。
const String syncCountItems = '{count} 条';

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

/// 生产默认的适配器提供方：真实 HTTP 取数。
PlatformAdapter? defaultAdapterProvider(
  SyncPlatform platform,
  String cookie,
  HttpTransport transport,
) {
  switch (platform) {
    case SyncPlatform.bilibili:
      return BilibiliAdapter(transport: transport, cookie: cookie);
    case SyncPlatform.zhihu:
      return ZhihuAdapter(transport: transport, cookie: cookie);
    case SyncPlatform.xiaoheihe:
      return XiaoheiheAdapter(transport: transport, cookie: cookie);
    case SyncPlatform.xiaohongshu:
    case SyncPlatform.tieba:
      // 这两档本轮不可用，不给适配器（也就不会有任何请求）。
      return null;
  }
}

/// 按 #192 的适配器列出收藏夹。
///
/// **四种情形严格分开**（#195 §6.1；墨渊 2026-12-11 采纳的对照表）：
/// - 不可用档 → **零请求**，直接给「不可用」，**不说「没有收藏夹」**；
/// - 凭证缺失或过期 → `loginExpired`（登录提示），**与空列表分开**；
/// - 限流 / 网络失败 → `rateLimited` / `network`；
/// - 登录有效但没有收藏夹 → `noFolders`（中性提示）。
Future<FolderLoadResult> loadFoldersWithAdapters(
  SyncPlatform platform, {
  required CredentialStore? credentials,
  required PlatformAdapterProvider? provider,
}) async {
  if (!platform.selectable) {
    return const FolderLoadResult.failed(FolderLoadFailure.unavailable);
  }
  if (credentials == null || provider == null) {
    return const FolderLoadResult.failed(FolderLoadFailure.network);
  }
  final String? cookie = await credentials.loadCookie(platform.name);
  if (cookie == null || cookie.isEmpty) {
    // 没凭证：给登录提示，**不是**「还没有收藏夹」。
    return const FolderLoadResult.failed(FolderLoadFailure.loginExpired);
  }
  final PlatformAdapter? adapter = provider(platform, cookie);
  if (adapter == null) {
    return const FolderLoadResult.failed(FolderLoadFailure.network);
  }
  final LoginStatus login = await adapter.checkLogin();
  switch (login) {
    case LoginStatus.notLoggedIn:
      return const FolderLoadResult.failed(FolderLoadFailure.loginExpired);
    case LoginStatus.riskControl:
      return const FolderLoadResult.failed(FolderLoadFailure.rateLimited);
    case LoginStatus.networkError:
      return const FolderLoadResult.failed(FolderLoadFailure.network);
    case LoginStatus.valid:
      break;
  }
  final List<RemoteFolder> folders = await adapter.listFolders();
  if (folders.isEmpty) {
    return const FolderLoadResult.failed(FolderLoadFailure.noFolders);
  }
  return FolderLoadResult.folders(folders
      .map((RemoteFolder folder) => PlatformFolder(
            id: folder.id,
            name: folder.name,
            // 不显示平台给的条目数（墨渊 2026-12-11 裁定）：#213 实测平台自称 236、
            // 它自己的列表只有 235，那个数字自己都跟列表对不上。
            count: 0,
          ))
      .toList());
}

abstract class SyncUnitRepository {
  /// 乐观锁版本：打开弹窗时读到，保存时带回。
  int get version;

  Future<List<SyncUnit>> loadUnits();

  Future<FolderLoadResult> loadFolders(SyncPlatform platform);

  Future<SaveUnitsResult> saveUnits(
    List<UnitDraft> drafts, {
    required int expectedVersion,
  });

  Future<void> deleteUnit(String unitId);

  Future<SyncUnit> renameUnit(String unitId, String name);

  Future<SyncUnit> syncUnit(SyncUnit unit);
}

/// 内存态实现：B 站收藏夹走真实接口，其余平台按 #145 的降级表现。
class InMemorySyncUnitRepository implements SyncUnitRepository {
  InMemorySyncUnitRepository({
    CredentialStore? credentials,
    PlatformAdapterProvider? adapterProvider,
    HttpTransport? transport,
  })  : _credentials = credentials,
        _adapterProvider = adapterProvider,
        _transport = transport ?? const RealHttpTransport();

  final CredentialStore? _credentials;
  final PlatformAdapterProvider? _adapterProvider;
  final HttpTransport _transport;
  final List<SyncUnit> _units = <SyncUnit>[];
  int _version = 1;
  int _nextId = 1;

  @override
  int get version => _version;

  @override
  Future<List<SyncUnit>> loadUnits() async =>
      List<SyncUnit>.unmodifiable(_units);

  @override
  Future<FolderLoadResult> loadFolders(SyncPlatform platform) =>
      loadFoldersWithAdapters(
        platform,
        credentials: _credentials,
        provider: _provider,
      );

  PlatformAdapter? _provider(SyncPlatform platform, String cookie) =>
      _adapterProvider?.call(platform, cookie) ??
      defaultAdapterProvider(platform, cookie, _transport);

  @override
  Future<SaveUnitsResult> saveUnits(
    List<UnitDraft> drafts, {
    required int expectedVersion,
  }) async {
    if (expectedVersion != _version) {
      return const SaveUnitsResult.lockChanged();
    }
    // 保存前拦截：不可用档一律**不创建单元**（#195 §4.2）。
    for (final UnitDraft draft in drafts) {
      if (!draft.platform.selectable) {
        return SaveUnitsResult.unavailable(draft.platform);
      }
    }
    final List<UniqueConflict> conflicts = <UniqueConflict>[];
    for (final UnitDraft draft in drafts) {
      for (final SyncUnit unit in _units) {
        if (unit.platform == draft.platform &&
            unit.folderId == draft.folderId) {
          conflicts.add(UniqueConflict(
            folderName: draft.folderName,
            unitName: unit.name,
          ));
          break;
        }
      }
    }
    if (conflicts.isNotEmpty) {
      return SaveUnitsResult.conflicts(conflicts);
    }
    final List<SyncUnit> created = <SyncUnit>[];
    for (final UnitDraft draft in drafts) {
      created.add(SyncUnit(
        id: 'unit-${_nextId++}',
        platform: draft.platform,
        folderId: draft.folderId,
        folderName: draft.folderName,
        name: _uniqueName(draft.name),
      ));
    }
    _units.addAll(created);
    _version++;
    return SaveUnitsResult.saved(created);
  }

  String _uniqueName(String name) {
    String candidate = name;
    int suffix = 2;
    while (_units.any((SyncUnit unit) => unit.name == candidate)) {
      candidate = unitNameWithSuffix
          .replaceAll('{name}', name)
          .replaceAll('{suffix}', '$suffix');
      suffix++;
    }
    return candidate;
  }

  @override
  Future<void> deleteUnit(String unitId) async {
    _units.removeWhere((SyncUnit unit) => unit.id == unitId);
    _version++;
  }

  @override
  Future<SyncUnit> renameUnit(String unitId, String name) async {
    final int index = _units.indexWhere((SyncUnit unit) => unit.id == unitId);
    if (index < 0) throw StateError('unit not found');
    final SyncUnit renamed = SyncUnit(
      id: _units[index].id,
      platform: _units[index].platform,
      folderId: _units[index].folderId,
      folderName: _units[index].folderName,
      name: name,
      itemCount: _units[index].itemCount,
      status: _units[index].status,
    );
    _units[index] = renamed;
    _version++;
    return renamed;
  }

  @override
  Future<SyncUnit> syncUnit(SyncUnit unit) async {
    final int index = _units.indexWhere((SyncUnit item) => item.id == unit.id);
    if (index < 0) return unit;
    final SyncUnit synced = _units[index].copyWith(
      itemCount: _units[index].itemCount,
      status: SyncUnitStatus.normal,
    );
    _units[index] = synced;
    return synced;
  }
}

// ── 同步单元页 ─────────────────────────────────────────────────────

class SyncUnitsPage extends StatefulWidget {
  const SyncUnitsPage({
    super.key,
    required this.client,
    this.repository,
    this.credentials,
    this.adapterProvider,
    this.isAndroid,
    this.refreshSignal,
  });

  final ApiClient client;

  /// 切到本页时由外壳递增，页面收到信号后重新读库里的单元与条目数。
  final ValueNotifier<int>? refreshSignal;

  /// 测试可注入；默认走内存仓库（收藏夹按 #192 的适配器拉）。
  final SyncUnitRepository? repository;

  /// 应用自己的凭证存储（默认仓库用它读各平台的 Cookie）。
  final CredentialStore? credentials;

  /// 适配器提供方（测试注入假适配器，不打真人账号）。
  final PlatformAdapterProvider? adapterProvider;

  /// 当前是否安卓端：小红书的说明文案**按端取**（#195 §4.1）。
  /// 不填按运行平台判定；测试可注入。
  final bool? isAndroid;

  @override
  State<SyncUnitsPage> createState() => _SyncUnitsPageState();
}

class _SyncUnitsPageState extends State<SyncUnitsPage> {
  late final SyncUnitRepository _repository = widget.repository ??
      InMemorySyncUnitRepository(
        credentials: widget.credentials,
        adapterProvider: widget.adapterProvider,
      );

  List<SyncUnit> _units = <SyncUnit>[];
  bool _loading = true;
  final Set<String> _syncingIds = <String>{};
  int _batchTotal = 0;
  int _batchDone = 0;

  @override
  void initState() {
    super.initState();
    widget.refreshSignal?.addListener(_onRefreshSignal);
    _reload();
  }

  @override
  void dispose() {
    widget.refreshSignal?.removeListener(_onRefreshSignal);
    super.dispose();
  }

  void _onRefreshSignal() {
    if (!mounted) return;
    _reload();
  }

  Future<void> _reload() async {
    final List<SyncUnit> units = await _repository.loadUnits();
    if (!mounted) return;
    setState(() {
      _units = units;
      _loading = false;
    });
  }

  Future<void> _openNewUnitDialog() async {
    final List<SyncUnit>? created = await showDialog<List<SyncUnit>>(
      context: context,
      builder: (BuildContext context) => NewSyncUnitDialog(
        repository: _repository,
        isAndroid: widget.isAndroid,
      ),
    );
    if (created == null || created.isEmpty || !mounted) return;
    // 先把新行显示出来再逐个跑真实同步，让进度可见。
    setState(() {
      _batchTotal = created.length;
      _batchDone = 0;
    });
    await _reload();
    for (final SyncUnit unit in created) {
      if (!mounted) return;
      await _syncOne(unit);
      if (!mounted) return;
      setState(() => _batchDone++);
    }
    if (!mounted) return;
    setState(() {
      _batchTotal = 0;
      _batchDone = 0;
    });
    await _reload();
  }

  Future<void> _syncOne(SyncUnit unit) async {
    if (_syncingIds.contains(unit.id)) return;
    setState(() {
      _syncingIds.add(unit.id);
      _replaceUnit(unit.copyWith(status: SyncUnitStatus.syncing));
    });
    try {
      final SyncUnit updated = await _repository.syncUnit(unit);
      if (!mounted) return;
      setState(() => _replaceUnit(updated));
    } catch (_) {
      if (!mounted) return;
      setState(() => _replaceUnit(unit.copyWith(status: SyncUnitStatus.failed)));
    } finally {
      if (mounted) {
        setState(() => _syncingIds.remove(unit.id));
      }
    }
  }

  void _replaceUnit(SyncUnit unit) {
    final int index = _units.indexWhere((SyncUnit item) => item.id == unit.id);
    if (index >= 0) _units[index] = unit;
  }

  Future<void> _rename(SyncUnit unit) async {
    final TextEditingController controller =
        TextEditingController(text: unit.name);
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text(unitRenameTitle),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: '单元名称'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(unitDelCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text(unitRenameSave),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty || !mounted) return;
    await _repository.renameUnit(unit.id, name);
    await _reload();
  }

  Future<void> _delete(SyncUnit unit) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text(unitDelTitle),
        content: Text(unitDelBody(
          unit.name,
          unit.platform.label,
          unit.folderName,
          unit.itemCount,
        )),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(unitDelCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(unitDelConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _repository.deleteUnit(unit.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(unitDelDone(unit.itemCount))),
    );
    await _reload();
  }

@override
  Widget build(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    final Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_units.isEmpty) {
      body = CmpEmptyState(
        icon: Icons.repeat_rounded,
        title: unitEmptyTitle,
        primary: FilledButton(
          onPressed: _openNewUnitDialog,
          child: const Text(unitEmptyCta),
        ),
      );
    } else {
      body = ListView.separated(
        padding: const EdgeInsets.only(bottom: AppSpacing.s6),
        itemCount: _units.length,
        separatorBuilder: (BuildContext context, int index) =>
            const SizedBox(height: AppSpacing.s2),
        itemBuilder: (BuildContext context, int index) {
          final SyncUnit unit = _units[index];
          final bool syncing = _syncingIds.contains(unit.id);
          final bool failed =
              !syncing && unit.status == SyncUnitStatus.failed;
          return CmpSurface(
            padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
            child: Row(
              children: <Widget>[
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: CmpPlatformBadge.colorOf(
                            unit.platform.label,
                            Theme.of(context).brightness == Brightness.dark)
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadius.xl),
                  ),
                  child: Icon(
                    Icons.folder_rounded,
                    size: 20,
                    color: CmpPlatformBadge.colorOf(
                        unit.platform.label,
                        Theme.of(context).brightness == Brightness.dark),
                  ),
                ),
                const SizedBox(width: AppSpacing.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              unit.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: AppTextSize.body,
                                fontWeight: FontWeight.w600,
                                color: p.text,
                              ),
                            ),
                          ),
                          if (syncing) ...<Widget>[
                            const SizedBox(width: 8),
                            const CmpStatusChip(
                              label: statusSyncingNow,
                              tone: CmpTone.info,
                            ),
                          ] else if (failed) ...<Widget>[
                            const SizedBox(width: 8),
                            const CmpStatusChip(
                              label: unitStatusFailed,
                              tone: CmpTone.danger,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        unit.rowSubtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: AppTextSize.sm, color: p.muted),
                      ),
                      if (syncing) ...<Widget>[
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          child: const LinearProgressIndicator(minHeight: 3),
                        ),
                      ],
                    ],
                  ),
                ),
                if (syncing)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else
                  IconButton(
                    key: ValueKey<String>('sync-unit-${unit.id}'),
                    tooltip: unitSyncAction,
                    icon: Icon(
                      failed ? Icons.sync_problem_rounded : Icons.sync_rounded,
                      size: 19,
                    ),
                    onPressed: () => _syncOne(unit),
                  ),
                IconButton(
                  tooltip: btnEdit,
                  icon: const Icon(Icons.edit, size: 19),
                  onPressed: syncing ? null : () => _rename(unit),
                ),
                IconButton(
                  tooltip: btnDelete,
                  icon: const Icon(Icons.delete, size: 19),
                  onPressed: syncing ? null : () => _delete(unit),
                ),
              ],
            ),
          );
        },
      );
    }
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CmpPageBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              CmpPageHeader(
                title: navSyncUnits,
                actions: <Widget>[
                  FilledButton.icon(
                    key: const ValueKey<String>('new-sync-unit-button'),
                    onPressed: _openNewUnitDialog,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text(unitNewActionLabel),
                  ),
                ],
              ),
              if (_batchTotal > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.s3),
                  child: CmpSurface(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    borderColor: p.info.withValues(alpha: 0.25),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Icon(Icons.sync_rounded, size: 16, color: p.info),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                unitSyncProgressText(_batchDone, _batchTotal),
                                style: TextStyle(
                                  fontSize: AppTextSize.sm,
                                  fontWeight: FontWeight.w600,
                                  color: p.info,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          child: LinearProgressIndicator(
                            value: _batchTotal == 0
                                ? null
                                : _batchDone / _batchTotal,
                            minHeight: 4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }
}

// ── 新建同步单元（五步）──────────────────────────────────────────

/// 档位角标（#202 §2：列表行右侧角标）。
class _TierBadge extends StatelessWidget {
  const _TierBadge(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return CmpStatusChip(label: text, tone: CmpTone.neutral);
  }
}

enum _NewUnitStep { platform, folders, select, name }

class NewSyncUnitDialog extends StatefulWidget {
  const NewSyncUnitDialog({
    super.key,
    required this.repository,
    this.isAndroid,
  });

  final SyncUnitRepository repository;

  /// 当前是否安卓端：小红书的说明文案**按端取**（#195 §4.1）。
  final bool? isAndroid;

  @override
  State<NewSyncUnitDialog> createState() => _NewSyncUnitDialogState();
}

class _NewSyncUnitDialogState extends State<NewSyncUnitDialog> {
  final TextEditingController _nameController = TextEditingController();

  late int _expectedVersion = widget.repository.version;
  _NewUnitStep _step = _NewUnitStep.platform;
  SyncPlatform? _platform;
  bool _loadingFolders = false;
  FolderLoadFailure? _folderFailure;
  List<PlatformFolder> _folders = <PlatformFolder>[];
  Set<String> _selected = <String>{};
  bool _saving = false;

  /// 保存前被拦下的平台（页顶横幅，#202 §4）。
  SyncPlatform? _blockedPlatform;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _choosePlatform(SyncPlatform platform) async {
    if (!platform.selectable) {
      // 不可用档：点开说明卡（#202 §3）。不进收藏夹步骤、**不发任何请求**。
      await _showTierCard(platform);
      return;
    }
    setState(() {
      _platform = platform;
      _step = _NewUnitStep.folders;
      _loadingFolders = true;
      _folderFailure = null;
      _folders = <PlatformFolder>[];
      _selected = <String>{};
    });
    final FolderLoadResult result =
        await widget.repository.loadFolders(platform);
    if (!mounted) return;
    setState(() {
      _loadingFolders = false;
      if (result.failure != null) {
        _folderFailure = result.failure;
        return;
      }
      final List<PlatformFolder> folders =
          result.folders ?? const <PlatformFolder>[];
      if (folders.isEmpty) {
        _folderFailure = FolderLoadFailure.noFolders;
        return;
      }
      _folders = folders;
      _step = _NewUnitStep.select;
    });
  }

  /// 不可用档的说明卡（#202 §3.1：标题 + 原因 + 可点的下一步 + 关闭）。
  Future<void> _showTierCard(SyncPlatform platform) async {
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(tierCardTitle
            .replaceAll('{platform}', platform.label)
            .replaceAll('{condition}', platform.tierCondition)),
        content: Text(
          platform.tierExplanationOn(
            isAndroid: widget.isAndroid ?? Platform.isAndroid,
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(tierActionGuide),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(tierActionDismiss),
          ),
        ],
      ),
    );
  }

  void _toggleFolder(PlatformFolder folder) {
    setState(() {
      if (_selected.contains(folder.id)) {
        _selected.remove(folder.id);
      } else {
        _selected.add(folder.id);
      }
    });
  }

  void _toggleAll() {
    setState(() {
      if (_selected.length == _folders.length) {
        _selected = <String>{};
      } else {
        _selected = _folders.map((PlatformFolder f) => f.id).toSet();
      }
    });
  }

  List<PlatformFolder> get _selectedFolders =>
      _folders.where((PlatformFolder f) => _selected.contains(f.id)).toList();

  Future<void> _next() async {
    final List<PlatformFolder> selected = _selectedFolders;
    if (selected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(unitPickOne)),
      );
      return;
    }
    if (selected.length == 1) {
      _nameController.text = selected.first.name;
      setState(() => _step = _NewUnitStep.name);
      return;
    }
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(unitBatchTitle(selected.length)),
        content: Text(unitBatchBody(
          selected.map((PlatformFolder f) => f.name).toList(),
        )),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(unitBatchBack),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(unitBatchConfirm),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _save(_draftsFor(selected));
    }
  }

  List<UnitDraft> _draftsFor(List<PlatformFolder> folders) {
    final SyncPlatform platform = _platform!;
    final String singleName = _nameController.text.trim();
    return folders
        .map((PlatformFolder folder) => UnitDraft(
              platform: platform,
              folderId: folder.id,
              folderName: folder.name,
              name: folders.length == 1 ? singleName : folder.name,
            ))
        .toList();
  }

  Future<void> _save(List<UnitDraft> drafts) async {
    if (_saving) return;
    // 保存前拦截（#202 §4）：不可用档一律**不创建单元**，页顶横幅说明原因。
    final List<SyncPlatform> blocked = drafts
        .map((UnitDraft draft) => draft.platform)
        .where((SyncPlatform platform) => !platform.selectable)
        .toSet()
        .toList();
    if (blocked.isNotEmpty) {
      setState(() => _blockedPlatform = blocked.first);
      return;
    }
    setState(() => _saving = true);
    final SaveUnitsResult result = await widget.repository
        .saveUnits(drafts, expectedVersion: _expectedVersion);
    if (!mounted) return;
    setState(() => _saving = false);
    if (result.unavailablePlatform != null) {
      // 仓库侧也兜了一道（不可用档不建单元）。
      setState(() => _blockedPlatform = result.unavailablePlatform);
      return;
    }
    if (result.lockChanged) {
      await _showLockConflict(drafts);
      return;
    }
    if (result.conflicts.isNotEmpty) {
      await _showUniqueConflict(result.conflicts);
      return;
    }
    Navigator.of(context).pop(result.units);
  }

  Future<void> _showUniqueConflict(List<UniqueConflict> conflicts) async {
    final UniqueConflict first = conflicts.first;
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text(unitBindTaken),
        content: Text(
          conflicts.length == 1
              ? unitBindBody(first.folderName, first.unitName)
              : '${unitBindBody(first.folderName, first.unitName)}\n'
                  '${unitBoundSummary(conflicts.length)}',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(unitBindKnow),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).pop();
            },
            child: const Text(unitBindGo),
          ),
        ],
      ),
    );
  }

  Future<void> _showLockConflict(List<UnitDraft> drafts) async {
    final bool? retry = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text(unitLockTitle),
        content: Text(unitLockBody('有变动')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(unitLockCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(unitLockRetry),
          ),
        ],
      ),
    );
    if (retry == true && mounted) {
      _expectedVersion = widget.repository.version;
      await _save(drafts);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(unitEmptyCta),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _buildStepIndicator(context),
              _buildBlockedBanner(),
              _buildPlatformStep(),
              _buildFoldersStep(),
              _buildSelectStep(),
              _buildNameStep(),
            ],
          ),
        ),
      ),
      actions: _buildActions(),
    );
  }

  List<Widget> _buildActions() {
    if (_step == _NewUnitStep.platform) {
      return <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(btnCancel),
        ),
      ];
    }
    if (_step == _NewUnitStep.folders) {
      return <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(btnCancel),
        ),
        TextButton(
          onPressed: () => setState(() => _step = _NewUnitStep.platform),
          child: const Text(btnBack),
        ),
      ];
    }
    if (_step == _NewUnitStep.select) {
      return <Widget>[
        TextButton(
          onPressed: () => setState(() => _step = _NewUnitStep.platform),
          child: const Text(btnBack),
        ),
        FilledButton(
          onPressed: _next,
          child: const Text(btnNext),
        ),
      ];
    }
    final bool nameValid = _nameController.text.trim().isNotEmpty &&
        _nameController.text.trim().length <= 24;
    return <Widget>[
      TextButton(
        onPressed: () => setState(() => _step = _NewUnitStep.select),
        child: const Text(btnBack),
      ),
      FilledButton(
        onPressed: _saving || !nameValid
            ? null
            : () => _save(_draftsFor(_selectedFolders)),
        child: _saving
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text(unitRenameSave),
      ),
    ];
  }

  /// 四步进度条：已完成/当前步骤用主色，未到步骤用线色。
  Widget _buildStepIndicator(BuildContext context) {
    final CmpPalette p = cmpPaletteOf(context);
    final int current = _step.index;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s3),
      child: Row(
        children: List<Widget>.generate(_NewUnitStep.values.length, (int i) {
          return Expanded(
            child: Container(
              height: 4,
              margin: EdgeInsets.only(right: i == _NewUnitStep.values.length - 1 ? 0 : 4),
              decoration: BoxDecoration(
                color: i <= current ? p.primary : p.line,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildBlockedBanner() {
    final SyncPlatform? blocked = _blockedPlatform;
    if (blocked == null) return const SizedBox.shrink();
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey<String>('tier-blocked-banner'),
      margin: const EdgeInsets.only(bottom: AppSpacing.s3),
      padding: const EdgeInsets.all(AppSpacing.s3),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border(left: BorderSide(color: scheme.tertiary, width: 4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(
              tierBlockedBatch
                  .replaceAll('{n}', '1')
                  .replaceAll('{list}', blocked.label),
              style: TextStyle(color: scheme.onTertiaryContainer),
            ),
          ),
          IconButton(
            tooltip: btnClose,
            icon: const Icon(Icons.close),
            onPressed: () => setState(() => _blockedPlatform = null),
          ),
        ],
      ),
    );
  }

  Widget _buildPlatformStep() {
    if (_step != _NewUnitStep.platform) return const SizedBox.shrink();
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: SyncPlatform.values.map((SyncPlatform platform) {
        final bool enabled = platform.selectable;
        return ListTile(
          contentPadding: EdgeInsets.zero,
          // 不可用档仍可点：点了弹说明卡（#202 §3.1「点它会看到说明卡」）。
          enabled: true,
          title: Text(
            platform.label,
            // 灰显（#195 §4.1）：不可用档标题用弱化色。
            style: enabled ? null : TextStyle(color: scheme.onSurfaceVariant),
          ),
          trailing: enabled ? null : _TierBadge(platform.tierBadge),
          onTap: () => _choosePlatform(platform),
        );
      }).toList(),
    );
  }

  Widget _buildFoldersStep() {
    if (_step != _NewUnitStep.folders) return const SizedBox.shrink();
    if (_loadingFolders) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.s6),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final FolderLoadFailure? failure = _folderFailure;
    if (failure == null) return const SizedBox.shrink();
    final SyncPlatform platform = _platform!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(folderFailureMessage(platform, failure)),
        const SizedBox(height: AppSpacing.s3),
        if (failure == FolderLoadFailure.network)
          TextButton(
            onPressed: () => _choosePlatform(platform),
            child: const Text(btnRetryFolders),
          ),
        if (failure == FolderLoadFailure.loginExpired)
          TextButton(
            onPressed: () => _choosePlatform(platform),
            child: const Text(btnRelogin),
          ),
        // 平台限流：等待，不提供「立刻重试」按钮。
        // 收藏夹为空：中性提示，换平台（返回上一步即可）。
      ],
    );
  }

  Widget _buildSelectStep() {
    if (_step != _NewUnitStep.select) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _selected.length == _folders.length,
          onChanged: (bool? _) => _toggleAll(),
          title: const Text(btnSelectAll),
        ),
        for (final PlatformFolder folder in _folders)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _selected.contains(folder.id),
            onChanged: (bool? _) => _toggleFolder(folder),
            title: Text(folder.name),
            subtitle: folder.count > 0
                ? Text(syncCountItems.replaceAll('{count}', '${folder.count}'))
                : null,
          ),
      ],
    );
  }

  Widget _buildNameStep() {
    if (_step != _NewUnitStep.name) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        TextField(
          controller: _nameController,
          autofocus: true,
          maxLength: 24,
          decoration: const InputDecoration(labelText: '单元名称'),
          onChanged: (String _) => setState(() {}),
        ),
      ],
    );
  }
}
