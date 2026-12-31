import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:bookmarkhub_android/domain/settings/storage_settings.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_icons.dart';
import 'package:bookmarkhub_android/features/settings/settings_controls.dart';

// ── 文案（逐字照 #149《回收站与设置存储业务口径及文案》）──────────

const String setSavedLocation = '保存位置';
const String btnChangeLocation = '更改位置';
const String btnOpenLocation = '在资源管理器中打开';
const String btnRedetect = '重新检测';
const String setRedetectRunning = '正在检测…';
const String setRedetectNever = '还没检测过';
const String setLocationReadonly = '这个位置不可写，换个目录再试';
const String dialogLogoutTitle = '退出登录？';
const String dialogLogoutCancel = '取消';
const String btnLogoutConfirm = '退出并删除凭证';

// ── #252：带占位符的文案常量（值逐字等于 copy/ui-strings.json 的登记文案）──

/// `diag.check_ok`：检测通过时的说明。
const String diagCheckOk = '检测正常 · 上次检测 {time}';

String setRedetectOk(String time) => diagCheckOk.replaceAll('{time}', time);

/// `fail.check_reason`：检测失败原因前缀。
const String failCheckReason = '检测失败：{reason}';

String failRedetect(String reason) =>
    failCheckReason.replaceAll('{reason}', reason);

/// `unit.logout_clear_note`：退出登录对话框正文。
const String unitLogoutClearNote = '只清本机登录凭证，本地收藏、标签与设置保留；重新登录后可继续同步。';

String dialogLogoutBody(String _) => unitLogoutClearNote;

// ── 设置页里的存储卡 ───────────────────────────────────────────────

class StorageCard extends StatefulWidget {
  const StorageCard({super.key, required this.repository});

  final StorageSettingsRepository repository;

  @override
  State<StorageCard> createState() => _StorageCardState();
}

class _StorageCardState extends State<StorageCard> {
  bool _detecting = false;
  String? _failure;
  bool _checked = false;

  Future<void> _redetect() async {
    setState(() {
      _detecting = true;
      _failure = null;
    });
    final StorageDetection result = await widget.repository.redetect();
    if (!mounted) return;
    setState(() {
      _detecting = false;
      _checked = true;
      _failure = result.reason;
    });
  }

  String _formatTime(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.year}-${two(time.month)}-${two(time.day)} '
        '${two(time.hour)}:${two(time.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final DateTime? last = widget.repository.lastCheckedAt;
    final V2Palette p = V2Palette.of(context);
    final bool failed = _failure != null;
    final bool ok = !_detecting && !failed && _checked && last != null;
    final String status = _detecting
        ? setRedetectRunning
        : failed
        ? failRedetect(_failure!)
        : ok
        ? setRedetectOk(_formatTime(last))
        : setRedetectNever;
    final Color statusColor = failed
        ? p.danger
        : ok
        ? p.success
        : p.muted;
    final Color statusBg = failed
        ? p.dangerSoft
        : ok
        ? p.successSoft
        : p.surfaceAlt;
    final IconData? statusIcon = failed
        ? V2Icons.errorBadge
        : ok
        ? V2Icons.checkMark
        : _detecting
        ? null
        : V2Icons.info;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: p.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(V2Icons.storage, size: 18, color: p.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  setSavedLocation,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: p.text,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: p.surfaceAlt,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: p.border),
            ),
            child: Row(
              children: <Widget>[
                Icon(V2Icons.folder, size: 15, color: p.muted),
                const SizedBox(width: 8),
                Expanded(
                  child: SelectableText(
                    widget.repository.currentPath,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: AppTextSize.sm,
                      color: p.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              SettingsActionButton(
                icon: V2Icons.refresh,
                label: btnRedetect,
                onPressed: _detecting ? null : _redetect,
              ),
              if (widget.repository.supportsMigration)
                SettingsActionButton(
                  icon: V2Icons.folder,
                  label: btnChangeLocation,
                  onPressed: widget.repository.readonly ? null : () {},
                ),
            ],
          ),
          if (widget.repository.readonly) ...<Widget>[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: p.dangerSoft,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Row(
                children: <Widget>[
                  Icon(V2Icons.warning, size: 14, color: p.danger),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      setLocationReadonly,
                      style: TextStyle(
                        fontSize: AppTextSize.sm,
                        color: p.danger,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: statusBg,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Row(
              children: <Widget>[
                if (statusIcon != null)
                  Icon(statusIcon, size: 14, color: statusColor)
                else
                  SizedBox(
                    width: 13,
                    height: 13,
                    child: ProgressRing(
                      strokeWidth: 2,
                      activeColor: statusColor,
                    ),
                  ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    status,
                    style: TextStyle(
                      fontSize: AppTextSize.sm,
                      color: statusColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
