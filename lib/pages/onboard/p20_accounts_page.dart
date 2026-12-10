/// P-20 账号与凭证设置：账号状态、重新登录/退出、写开关与安全说明。
///
/// 状态（#35 P-20）：默认（每个平台一行）/ 空（没有接入任何平台）/
/// 失败（凭证过期，带重新登录）/ 离线（只读，禁用接入）。
/// 凭证只展示键名/状态：已接入与已过期账号在行下显示「凭据键：键名」
/// （如 bilibili.cookie），没有键名时显示「未保存凭证」；页面不读也不
/// 展示凭证值；头像缺资产时显示平台首字默认标识，不留空白；退出确认
/// 弹窗默认焦点在「取消」。
library;

import 'package:material_ui/material_ui.dart';

import '../../ui/cmp_foundation.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/cmp_banner.dart';
import '../../ui/widgets/cmp_buttons.dart';
import '../../ui/widgets/cmp_chip.dart';
import '../../ui/widgets/cmp_dialog.dart';
import '../../ui/widgets/cmp_empty_state.dart';
import '../../ui/widgets/cmp_note.dart';
import '../../ui/widgets/cmp_rows.dart';
import '../../ui/widgets/cmp_table.dart';
import 'copy.dart';
import 'format.dart';
import 'models.dart';
import 'platform_map.dart';

/// P-20 账号与凭证设置页。
class P20AccountsPage extends StatelessWidget {
  /// 创建账号设置页。
  ///
  /// [accounts] 为已解析的账号列表；[onLogout] 在用户确认「退出并删除凭证」
  /// 后回调（删除动作由外壳调数据层）；[onToggleWrite] 写开关变更。
  const P20AccountsPage({
    super.key,
    required this.copy,
    required this.accounts,
    this.connectivity = true,
    this.onAddAccount,
    this.onRelogin,
    this.onLogout,
    this.onToggleWrite,
  });

  /// 文案源。
  final OnboardCopy copy;

  /// 已解析的账号列表。
  final List<OnboardAccount> accounts;

  /// 连通性（false = 离线：接入/重新登录禁用）。
  final bool connectivity;

  /// 添加账号（→ P-02/P-03）。
  final VoidCallback? onAddAccount;

  /// 重新登录。
  final void Function(OnboardAccount account)? onRelogin;

  /// 退出并删除凭证（确认后回调）。
  final void Function(OnboardAccount account)? onLogout;

  /// 允许写操作到平台 开关。
  final void Function(OnboardAccount account, bool value)? onToggleWrite;

  @override
  Widget build(BuildContext context) {
    final bool offline = !connectivity;
    OnboardAccount? expired;
    for (final OnboardAccount a in accounts) {
      if (a.status == OnboardAccountStatus.expired) {
        expired = a;
        break;
      }
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (offline) ...<Widget>[
            CmpBanner(
              tone: CmpBannerTone.warn,
              message: copy.text('offline.overview'),
            ),
            const SizedBox(height: AppSpacing.s3),
          ],
          if (expired != null) ...<Widget>[
            CmpBanner(
              tone: CmpBannerTone.error,
              message: copy.text('fail.auth_expired'),
              actionLabel: copy.text('btn.relogin'),
              onAction: onRelogin == null ? null : () => onRelogin!(expired!),
            ),
            const SizedBox(height: AppSpacing.s3),
          ],
          if (accounts.isEmpty)
            CmpEmptyState(
              title: copy.text('empty.accounts.title'),
              description: copy.text('empty.accounts.desc'),
              actionLabel: copy.text('btn.go_connect'),
              onAction: onAddAccount,
            )
          else if (CmpDensityScope.kindOf(context) == CmpDensityKind.pc)
            // P-20 §3：PC 用 CMP-14 表格（表头 平台/账号/最近同步/状态）。
            _accountTable(context, accounts, offline)
          else
            for (final OnboardAccount account in accounts) ...<Widget>[
              _accountRow(context, account, offline),
              // 凭证行：已接入/已过期的账号都在行下展示凭证状态（有键名给
              // 「凭据键：键名」，没有给「未保存凭证」），不展示凭证值；
              // 未接入的平台即使带了键名也不展示，避免「状态说有/展示说有」矛盾。
              if (account.status == OnboardAccountStatus.connected ||
                  account.status == OnboardAccountStatus.expired)
                _credentialKeyLine(context, account),
              if (account.status == OnboardAccountStatus.connected)
                _writeToggleRow(context, account),
            ],
          const SizedBox(height: AppSpacing.s4),
          Align(
            alignment: Alignment.centerLeft,
            child: CmpButton(
              label: copy.text('btn.add_account'),
              onPressed: offline ? null : onAddAccount,
            ),
          ),
          const SizedBox(height: AppSpacing.s4),
          CmpNote(
            // #58 走查 M9：P-20 用专属 key account.security_note（P-21 继续用
            // guide.security_note）。外壳文案快照尚未收录新 key 时回退旧 key，
            // 两 key 文案相同，回退不改变显示；快照补齐后自动切到专属 key。
            text: copy.has('account.security_note')
                ? copy.text('account.security_note')
                : copy.text('guide.security_note'),
          ),
        ],
      ),
    );
  }

  /// PC 账号表（CMP-14）：表头 平台 / 账号 / 最近同步 / 状态；行内保留头像、
  /// 凭证键名、状态角标、重新登录 / 退出与写开关（P-20 §3：PC 列表表格）。
  ///
  /// 列名口径（#78 Thread）：平台列复用 guide.field_platform、状态列复用
  /// filter.status（同名文本复用，不另建 key）；账号列与最近同步列用 P-20
  /// 专属 key account.column_account / account.column_last_sync。
  ///
  /// 四个表头一律走 [OnboardCopy.has] 兜底：生产注入了内嵌文案快照
  /// （lib/app/copy_bundle.dart），快照未收录的 key 若直接 copy.text 会抛
  /// MissingCopyKey（fail-fast，页面不静默降级）——快照补缺前这里只留空列头、
  /// 表格结构照做，快照收齐后自动有文字。
  Widget _accountTable(
    BuildContext context,
    List<OnboardAccount> accounts,
    bool offline,
  ) {
    String header(String key) => copy.has(key) ? copy.text(key) : '';
    return CmpTable(
      headers: <String>[
        header('guide.field_platform'),
        header('account.column_account'),
        header('account.column_last_sync'),
        header('filter.status'),
      ],
      columnFlex: const <int>[2, 3, 2, 3],
      rowWidgets: <List<Widget>>[
        for (final OnboardAccount account in accounts)
          _accountCells(context, account, offline),
      ],
    );
  }

  List<Widget> _accountCells(
    BuildContext context,
    OnboardAccount account,
    bool offline,
  ) {
    final CmpPalette palette = cmpPaletteOf(context);
    final String platformLabel = cmpPlatformOf(account.platform).label;
    final String title = account.displayName.isEmpty
        ? platformLabel
        : account.displayName;
    final String statusText = copy.text(_statusKey(account.status));
    final bool showCredential =
        account.status == OnboardAccountStatus.connected ||
        account.status == OnboardAccountStatus.expired;
    final bool canRelogin =
        !offline &&
        (account.status == OnboardAccountStatus.connected ||
            account.status == OnboardAccountStatus.expired);
    final bool canLogout = account.status == OnboardAccountStatus.connected;
    return <Widget>[
      // 平台列：头像 + 平台名。
      Row(
        children: <Widget>[
          _avatar(context, account),
          const SizedBox(width: AppSpacing.s2),
          Flexible(
            child: Text(
              platformLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppTextSize.bodySm,
                color: palette.text,
              ),
            ),
          ),
        ],
      ),
      // 账号列：昵称（空则平台名）+ 凭证状态（「凭据键：键名」/「未保存凭证」，
      // 只展示键名不展示值）。
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppTextSize.bodySm,
              fontWeight: FontWeight.w500,
              color: palette.text,
            ),
          ),
          if (showCredential)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                _credentialText(account),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppTextSize.xs,
                  color: palette.muted,
                  letterSpacing: 0.4,
                ),
              ),
            ),
        ],
      ),
      // 最近同步列。
      Text(
        formatOnboardTime(copy, account.lastSyncAt),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: AppTextSize.bodySm, color: palette.muted),
      ),
      // 状态列：状态角标 + 行内操作 + 写开关（已接入）。
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          CmpStatusChip(tone: _chipTone(account.status), text: statusText),
          if (canRelogin || canLogout)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s1),
              child: Wrap(
                spacing: AppSpacing.s1,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  if (canRelogin)
                    CmpButton(
                      label: copy.text('btn.relogin'),
                      variant: CmpButtonVariant.ghost,
                      onPressed: onRelogin == null
                          ? null
                          : () => onRelogin!(account),
                    ),
                  if (canLogout)
                    CmpButton(
                      label: copy.text('btn.logout_confirm'),
                      variant: CmpButtonVariant.ghost,
                      onPressed: () => _confirmLogout(context, account),
                    ),
                ],
              ),
            ),
          if (account.status == OnboardAccountStatus.connected)
            _writeToggleInline(context, account),
        ],
      ),
    ];
  }

  /// PC 表内的写开关（移动端仍用整行 [_writeToggleRow]）。
  Widget _writeToggleInline(BuildContext context, OnboardAccount account) {
    final CmpPalette palette = cmpPaletteOf(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Flexible(
          child: Text(
            copy.text('set.write_toggle'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppTextSize.bodySm,
              color: palette.muted,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.s1),
        Switch(
          value: account.writeAllowed,
          onChanged: onToggleWrite == null
              ? null
              : (bool value) => onToggleWrite!(account, value),
        ),
      ],
    );
  }

  Widget _accountRow(
    BuildContext context,
    OnboardAccount account,
    bool offline,
  ) {
    final String platformLabel = cmpPlatformOf(account.platform).label;
    final String title = account.displayName.isEmpty
        ? platformLabel
        : account.displayName;
    final String statusText = copy.text(_statusKey(account.status));
    final String time = formatOnboardTime(copy, account.lastSyncAt);
    final bool canRelogin =
        !offline &&
        (account.status == OnboardAccountStatus.connected ||
            account.status == OnboardAccountStatus.expired);
    final bool canLogout = account.status == OnboardAccountStatus.connected;
    return CmpRow(
      leading: _avatar(context, account),
      title: title,
      // 头像占位后平台名不在行首了，副标题带上平台名，信息不丢。
      subtitle: '$platformLabel · $statusText · $time',
      trailing: Wrap(
        spacing: AppSpacing.s2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          CmpStatusChip(tone: _chipTone(account.status), text: statusText),
          if (canRelogin)
            CmpButton(
              label: copy.text('btn.relogin'),
              variant: CmpButtonVariant.ghost,
              onPressed: onRelogin == null ? null : () => onRelogin!(account),
            ),
          if (canLogout)
            CmpButton(
              label: copy.text('btn.logout_confirm'),
              variant: CmpButtonVariant.ghost,
              onPressed: () => _confirmLogout(context, account),
            ),
        ],
      ),
    );
  }

  /// 平台头像：有头像地址时加载；缺资产或加载失败时显示平台首字的默认标识，
  /// 不留空白（P-20 规格 key 元素「昵称头像」）。
  Widget _avatar(BuildContext context, OnboardAccount account) {
    final Widget fallback = _defaultAvatar(context, account);
    final Widget avatar = account.avatarUrl.trim().isEmpty
        ? fallback
        : ClipOval(
            child: SizedBox(
              width: 32,
              height: 32,
              child: Image.network(
                account.avatarUrl,
                fit: BoxFit.cover,
                errorBuilder: (
                  BuildContext context,
                  Object error,
                  StackTrace? stack,
                ) => fallback,
              ),
            ),
          );
    return KeyedSubtree(
      key: ValueKey<String>('account-avatar-${account.platform.wire}'),
      child: avatar,
    );
  }

  /// 缺头像资产时的默认标识：平台名首字 + 浅底圆形占位。
  Widget _defaultAvatar(BuildContext context, OnboardAccount account) {
    final CmpPalette palette = cmpPaletteOf(context);
    final String label = cmpPlatformOf(account.platform).label;
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.surface2,
        shape: BoxShape.circle,
      ),
      child: Text(
        label.isEmpty ? '#' : label.substring(0, 1),
        style: TextStyle(
          fontSize: AppTextSize.bodySm,
          height: AppLineHeight.bodySm / AppTextSize.bodySm,
          color: palette.muted,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  /// 凭证键名行：显示「凭据键：键名」（如 bilibili.cookie），无键名时显示
  /// 「未保存凭证」；只给状态不给凭证值。
  Widget _credentialKeyLine(BuildContext context, OnboardAccount account) {
    final CmpPalette palette = cmpPaletteOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.s6, 0, AppSpacing.s3, 0),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          _credentialText(account),
          style: TextStyle(
            fontSize: AppTextSize.bodySm,
            height: AppLineHeight.bodySm / AppTextSize.bodySm,
            color: palette.muted,
            letterSpacing: 0.4,
          ),
        ),
      ),
    );
  }

  /// 凭证行文案：有键名时走 account.credential_key（{key} 占位），无键名时
  /// 走 account.credential_empty；两个 key 尚未进外壳快照时回退到裸键名、
  /// 兜底空串，避免外壳少注入一条就整页抛 MissingCopyKey（#73 文案）。
  String _credentialText(OnboardAccount account) {
    final String keyName = account.credentialKeyName.trim();
    if (keyName.isEmpty) {
      return copy.has('account.credential_empty')
          ? copy.text('account.credential_empty')
          : '';
    }
    return copy.has('account.credential_key')
        ? copy.format('account.credential_key', <String, String>{
            'key': keyName,
          })
        : keyName;
  }

  Widget _writeToggleRow(BuildContext context, OnboardAccount account) {
    final CmpPalette palette = cmpPaletteOf(context);
    return Padding(
      padding: const EdgeInsets.only(left: AppSpacing.s6),
      child: Row(
        children: <Widget>[
          Text(
            copy.text('set.write_toggle'),
            style: TextStyle(
              fontSize: AppTextSize.bodySm,
              color: palette.muted,
            ),
          ),
          const SizedBox(width: AppSpacing.s2),
          Switch(
            value: account.writeAllowed,
            onChanged: onToggleWrite == null
                ? null
                : (bool value) => onToggleWrite!(account, value),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLogout(
    BuildContext context,
    OnboardAccount account,
  ) async {
    final String platformLabel = cmpPlatformOf(account.platform).label;
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return CmpConfirmDialog(
          title: copy.text('dialog.logout.title'),
          body: copy.format('dialog.logout.body', <String, String>{
            'platform': platformLabel,
          }),
          confirmLabel: copy.text('btn.logout_confirm'),
          cancelLabel: copy.text('dialog.logout.cancel'),
          danger: true,
          // 破坏性操作默认焦点在「取消」，避免误确认。
          confirmAutofocus: false,
          onConfirm: () {
            Navigator.of(dialogContext).pop();
            onLogout?.call(account);
          },
          onCancel: () => Navigator.of(dialogContext).pop(),
        );
      },
    );
  }

  String _statusKey(OnboardAccountStatus status) {
    switch (status) {
      case OnboardAccountStatus.connected:
        return 'status.connected';
      case OnboardAccountStatus.expired:
        return 'status.expired';
      case OnboardAccountStatus.loginInProgress:
        return 'status.syncing';
      case OnboardAccountStatus.research:
        return 'status.research';
      case OnboardAccountStatus.androidOnly:
        return 'status.android_only';
      case OnboardAccountStatus.disconnected:
        return 'status.disconnected';
    }
  }

  CmpChipTone _chipTone(OnboardAccountStatus status) {
    switch (status) {
      case OnboardAccountStatus.connected:
        return CmpChipTone.connected;
      case OnboardAccountStatus.expired:
        return CmpChipTone.gone;
      case OnboardAccountStatus.loginInProgress:
        return CmpChipTone.syncing;
      case OnboardAccountStatus.research:
      case OnboardAccountStatus.androidOnly:
      case OnboardAccountStatus.disconnected:
        return CmpChipTone.pending;
    }
  }
}
