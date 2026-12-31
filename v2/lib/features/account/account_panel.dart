/// 顶栏账号入口与已登录平台面板。
library;

import 'package:fluent_ui/fluent_ui.dart';

import 'package:bookmarkhub_android/domain/auth/account_session.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:bookmarkhub_android/ui/v2_strings.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_common.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_icons.dart';

/// 顶栏右侧账号胶囊：叠放已登录平台头像 + 平台数量。
class V2AccountChip extends StatelessWidget {
  const V2AccountChip({super.key, required this.accounts, required this.onTap});

  final List<SavedPlatformAccount> accounts;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    final int count = accounts.length;
    final String label = count == 0
        ? v2AccountNoLogin
        : count == 1
        ? v2AccountOne(v2PlatformLabelOf(accounts.first.platform))
        : v2AccountMany(count);
    final String tip = count == 0
        ? v2AccountNoLogin
        : accounts
              .map(
                (SavedPlatformAccount a) =>
                    '${v2PlatformLabelOf(a.platform)} '
                    '${a.displayName ?? ''}',
              )
              .join('、');
    return Tooltip(
      message: tip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            height: 40,
            padding: EdgeInsets.only(left: count == 0 ? 8 : 6, right: 10),
            decoration: BoxDecoration(
              color: count == 0 ? p.surface : const Color(0xFFFFFFFF),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: count == 0
                    ? p.border
                    : p.primary.withValues(alpha: 0.34),
              ),
              boxShadow: count == 0
                  ? null
                  : <BoxShadow>[
                      BoxShadow(
                        color: p.primary.withValues(alpha: 0.10),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (count == 0)
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: p.primary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      V2Icons.contact,
                      size: 13,
                      color: Color(0xFFFFFFFF),
                    ),
                  )
                else
                  _AvatarStack(accounts: accounts.take(3).toList()),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: count == 0 ? p.textSecondary : p.text,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(V2Icons.chevronDown, size: 11, color: p.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AvatarStack extends StatelessWidget {
  const _AvatarStack({required this.accounts});

  final List<SavedPlatformAccount> accounts;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 27.0 + (accounts.length - 1) * 20.0,
      height: 28,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          for (int i = 0; i < accounts.length; i++)
            Positioned(
              left: i * 20.0,
              child: Container(
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFFFFFFFF),
                ),
                padding: const EdgeInsets.all(1.5),
                child: AccountAvatar(account: accounts[i], size: 25),
              ),
            ),
        ],
      ),
    );
  }
}

/// 用户头像：有真实头像用网络图，未加载/失败时退回平台色 + 昵称首字。
class AccountAvatar extends StatelessWidget {
  const AccountAvatar({
    super.key,
    required this.account,
    required this.size,
    this.showPlatformBadge = false,
  });

  final SavedPlatformAccount account;
  final double size;
  final bool showPlatformBadge;

  @override
  Widget build(BuildContext context) {
    final Widget avatar = _buildAvatar();
    if (!showPlatformBadge) return avatar;
    final String? asset = v2PlatformAsset(account.platform, '');
    final double badgeSize = (size * 0.42).clamp(16.0, 22.0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          avatar,
          if (asset != null)
            Positioned(
              right: -3,
              bottom: -2,
              child: Container(
                width: badgeSize,
                height: badgeSize,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(badgeSize * 0.28),
                  border: Border.all(color: const Color(0xFFFFFFFF), width: 2),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x22000000),
                      blurRadius: 4,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(badgeSize * 0.28 - 1),
                  child: Image.asset(asset, fit: BoxFit.cover),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAvatar() {
    final String? url = account.avatarUrl;
    if (url != null && url.trim().isNotEmpty) {
      return ClipOval(
        child: Image.network(
          url,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _fallbackAvatar(),
          loadingBuilder:
              (BuildContext context, Widget child, ImageChunkEvent? progress) {
                if (progress == null) return child;
                return _fallbackAvatar();
              },
        ),
      );
    }
    return _fallbackAvatar();
  }

  Widget _fallbackAvatar() {
    final Color base = v2PlatformColor(account.platform, '');
    final String name = (account.displayName ?? '').trim();
    final String initial = name.isEmpty
        ? v2PlatformLabelOf(account.platform).substring(0, 1)
        : name.substring(0, 1).toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: <Color>[base.withValues(alpha: 0.92), base],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Text(
        initial,
        style: TextStyle(
          color: const Color(0xFFFFFFFF),
          fontSize: size * 0.42,
          fontWeight: FontWeight.w700,
          height: 1,
        ),
      ),
    );
  }
}

/// 弹出账号面板；打开时后台静默刷新资料，点击右侧跳转按钮用系统浏览器打开个人中心。
Future<void> showAccountPanel(
  BuildContext context, {
  required AccountSession session,
  required List<SavedPlatformAccount> accounts,
  required int totalPlatforms,
  required Future<void> Function(SavedPlatformAccount account) onOpenProfile,
  required VoidCallback onLoginOther,
  ValueChanged<SavedPlatformAccount>? onAccountUpdated,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: v2AccountPanelTitle,
    barrierColor: const Color(0x14000000),
    transitionDuration: const Duration(milliseconds: 150),
    pageBuilder:
        (
          BuildContext dialogContext,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
        ) {
          final bool narrow = MediaQuery.of(dialogContext).size.width < 700;
          return SafeArea(
            child: Align(
              alignment: narrow ? Alignment.topCenter : Alignment.topRight,
              child: Padding(
                padding: EdgeInsets.only(
                  top: narrow ? 78 : 74,
                  right: narrow ? 12 : 20,
                  left: narrow ? 12 : 0,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 332),
                  child: _AccountPanel(
                    session: session,
                    accounts: accounts,
                    totalPlatforms: totalPlatforms,
                    onOpenProfile: onOpenProfile,
                    onLoginOther: onLoginOther,
                    onAccountUpdated: onAccountUpdated,
                  ),
                ),
              ),
            ),
          );
        },
    transitionBuilder:
        (
          BuildContext context,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
          Widget child,
        ) {
          final Animation<double> curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, -0.03),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
  );
}

class _AccountPanel extends StatefulWidget {
  const _AccountPanel({
    required this.session,
    required this.accounts,
    required this.totalPlatforms,
    required this.onOpenProfile,
    required this.onLoginOther,
    this.onAccountUpdated,
  });

  final AccountSession session;
  final List<SavedPlatformAccount> accounts;
  final int totalPlatforms;
  final Future<void> Function(SavedPlatformAccount account) onOpenProfile;
  final VoidCallback onLoginOther;
  final ValueChanged<SavedPlatformAccount>? onAccountUpdated;

  @override
  State<_AccountPanel> createState() => _AccountPanelState();
}

class _AccountPanelState extends State<_AccountPanel> {
  late List<SavedPlatformAccount> _accounts;
  final Set<String> _loading = <String>{};

  @override
  void initState() {
    super.initState();
    _accounts = List<SavedPlatformAccount>.of(widget.accounts);
    _refreshProfiles();
  }

  /// 面板打开时静默刷新一次资料；已经有缓存时先展示缓存，不阻塞跳转。
  Future<void> _refreshProfiles() async {
    for (final SavedPlatformAccount account in List<SavedPlatformAccount>.of(
      _accounts,
    )) {
      if (!mounted) return;
      setState(() => _loading.add(account.platform));
      final SavedPlatformAccount updated = await widget.session
          .refreshAccountProfile(account);
      if (!mounted) return;
      setState(() {
        _loading.remove(account.platform);
        final int index = _accounts.indexWhere(
          (SavedPlatformAccount a) => a.platform == updated.platform,
        );
        if (index >= 0) _accounts[index] = updated;
      });
      widget.onAccountUpdated?.call(updated);
    }
  }

  /// 点击右侧跳转按钮：不触发刷新，直接用当前已缓存/已拉到的个人中心地址。
  void _openProfile(int index) {
    final SavedPlatformAccount account = _accounts[index];
    final String? url = account.profileUrl;
    if (url == null || url.trim().isEmpty) return;
    Navigator.of(context).pop();
    widget.onOpenProfile(account);
  }

  void _loginOther() {
    Navigator.of(context).pop();
    widget.onLoginOther();
  }

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    final bool canLoginOther = _accounts.length < widget.totalPlatforms;
    return Container(
      key: const ValueKey<String>('account-panel'),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x2E201812),
            blurRadius: 60,
            offset: Offset(0, 24),
          ),
          BoxShadow(
            color: Color(0x14201812),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.all(6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 9, 10, 7),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    v2AccountPanelTitle,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: p.text,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: p.primarySoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${_accounts.length} / ${widget.totalPlatforms}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: p.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_accounts.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: Text(
                v2AccountEmpty,
                style: TextStyle(fontSize: 12.5, color: p.textSecondary),
              ),
            ),
          for (int i = 0; i < _accounts.length; i++)
            _AccountRow(
              account: _accounts[i],
              loading: _loading.contains(_accounts[i].platform),
              onJump: () => _openProfile(i),
            ),
          if (canLoginOther) ...<Widget>[
            if (_accounts.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                child: Container(height: 1, color: p.border),
              ),
            Padding(
              padding: const EdgeInsets.all(2),
              child: _LoginOtherButton(onTap: _loginOther),
            ),
          ],
        ],
      ),
    );
  }
}

bool _isFallbackProfileUrl(String? url) {
  final String value = (url ?? '').trim();
  return value.isEmpty ||
      value == 'https://www.zhihu.com/' ||
      value == 'https://www.bilibili.com/';
}

class _AccountRow extends StatefulWidget {
  const _AccountRow({
    required this.account,
    required this.loading,
    required this.onJump,
  });

  final SavedPlatformAccount account;
  final bool loading;
  final VoidCallback onJump;

  @override
  State<_AccountRow> createState() => _AccountRowState();
}

class _AccountRowState extends State<_AccountRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    final SavedPlatformAccount account = widget.account;
    final String label = v2PlatformLabelOf(account.platform);
    final String name = (account.displayName ?? '').trim();
    final String title = name.isEmpty ? label : name;
    final bool waitingForProfile =
        widget.loading && _isFallbackProfileUrl(account.profileUrl);
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        key: ValueKey<String>('account-row-${account.platform}'),
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: _hover ? p.hover : p.hover.withValues(alpha: 0),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: <Widget>[
            Tooltip(
              message: label,
              child: AccountAvatar(
                key: ValueKey<String>('account-avatar-${account.platform}'),
                account: account,
                size: 42,
                showPlatformBadge: true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: p.text,
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (waitingForProfile)
              const SizedBox(
                width: 30,
                height: 30,
                child: Center(
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: ProgressRing(strokeWidth: 2),
                  ),
                ),
              )
            else
              _ProfileJumpButton(
                platform: account.platform,
                onTap: widget.onJump,
              ),
          ],
        ),
      ),
    );
  }
}

class _ProfileJumpButton extends StatefulWidget {
  const _ProfileJumpButton({required this.platform, required this.onTap});

  final String platform;
  final VoidCallback onTap;

  @override
  State<_ProfileJumpButton> createState() => _ProfileJumpButtonState();
}

class _ProfileJumpButtonState extends State<_ProfileJumpButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    return Tooltip(
      message: v2OpenInBrowser,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          key: ValueKey<String>('account-jump-${widget.platform}'),
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOut,
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _hover
                  ? p.primarySoft
                  : p.primarySoft.withValues(alpha: 0),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              V2Icons.open,
              size: 16,
              color: _hover ? p.primary : p.muted,
            ),
          ),
        ),
      ),
    );
  }
}

class _LoginOtherButton extends StatefulWidget {
  const _LoginOtherButton({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_LoginOtherButton> createState() => _LoginOtherButtonState();
}

class _LoginOtherButtonState extends State<_LoginOtherButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        key: const ValueKey<String>('account-login-other'),
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: p.primarySoft.withValues(alpha: _hover ? 1 : 0.55),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: p.primary.withValues(alpha: _hover ? 0.42 : 0.20),
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: p.primarySoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(V2Icons.add, size: 15, color: p.primary),
              ),
              const SizedBox(width: 12),
              Text(
                v2AccountLoginOther,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: p.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
