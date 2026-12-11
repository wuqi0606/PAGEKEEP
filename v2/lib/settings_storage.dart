import 'package:material_ui/material_ui.dart';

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

String setRedetectOk(String time) => '检测正常 · 上次检测 $time';

String failRedetect(String reason) => '检测失败：$reason';

String dialogLogoutBody(String platform) =>
    '只清本机的 $platform 登录凭证，本地收藏、标签与设置保留；重新登录后可继续同步。';

// ── 存储设置仓库（D5：数据层不支持迁移时入口隐藏）────────────────

class StorageDetection {
  const StorageDetection.ok() : reason = null;

  const StorageDetection.failed(this.reason);

  final String? reason;

  bool get ok => reason == null;
}

abstract class StorageSettingsRepository {
  /// D5：当前数据层是否支持迁移；false 时「更改位置」入口必须隐藏。
  bool get supportsMigration;

  String get currentPath;

  /// 目录不可写时「更改位置」禁用并给只读说明。
  bool get readonly;

  DateTime? get lastCheckedAt;

  Future<StorageDetection> redetect();
}

class InMemoryStorageSettingsRepository implements StorageSettingsRepository {
  InMemoryStorageSettingsRepository({
    this.supportsMigration = false,
    this.currentPath = r'C:\Users\Lolit\BookmarkHub\library',
    this.readonly = false,
    this.detection = const StorageDetection.ok(),
  });

  @override
  final bool supportsMigration;
  @override
  final String currentPath;
  @override
  final bool readonly;
  @override
  DateTime? lastCheckedAt;

  StorageDetection detection;

  @override
  Future<StorageDetection> redetect() async {
    lastCheckedAt = DateTime.now();
    return detection;
  }
}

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
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          ListTile(
            title: const Text(setSavedLocation),
            subtitle: SelectableText(
              widget.repository.currentPath,
              style: const TextStyle(fontFamily: 'monospace'),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                OutlinedButton(
                  onPressed: _detecting ? null : _redetect,
                  child: const Text(btnRedetect),
                ),
                if (widget.repository.supportsMigration)
                  OutlinedButton(
                    onPressed: widget.repository.readonly ? null : () {},
                    child: const Text(btnChangeLocation),
                  ),
              ],
            ),
          ),
          if (widget.repository.readonly)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(setLocationReadonly),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text(
              _detecting
                  ? setRedetectRunning
                  : _failure != null
                      ? failRedetect(_failure!)
                      : _checked && last != null
                          ? setRedetectOk(_formatTime(last))
                          : setRedetectNever,
            ),
          ),
        ],
      ),
    );
  }
}
