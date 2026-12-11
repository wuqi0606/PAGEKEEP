import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'data_privacy.dart';
import 'db.dart';
import 'models.dart';
import 'notifications.dart';
import 'settings_storage.dart';
import 'storage.dart';
import 'sync_units.dart';
import 'tag_management.dart';
import 'trash.dart';
import 'ui.dart';

/// V2 入口：装配存储、客户端与书库，交给启动分流决定进登录页还是外壳。
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final Library library = await Library.openDefault();
  runApp(
    AppRoot(
      storage: AccountStorage(),
      client: ApiClient(),
      library: library,
    ),
  );
}

/// 主题与路由根。
class AppRoot extends StatelessWidget {
  const AppRoot({
    super.key,
    required this.storage,
    required this.client,
    this.library,
  });

  final AccountStorage storage;
  final ApiClient client;
  final Library? library;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '收藏箱',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.orange,
        useMaterial3: true,
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.orange,
        useMaterial3: true,
        brightness: Brightness.dark,
      ),
      home: StartupGate(storage: storage, client: client, library: library),
    );
  }
}

/// 启动分流：启动页 → 读凭证探活 → 登录页或外壳。
class StartupGate extends StatefulWidget {
  const StartupGate({
    super.key,
    required this.storage,
    required this.client,
    this.loadEntries,
    this.syncRepository,
    this.trashRepository,
    this.storageSettings,
    this.notificationSettings,
    this.permissionGateway,
    this.tagRepository,
    this.dataPrivacyController,
    this.library,
  });

  final AccountStorage storage;
  final ApiClient client;

  /// 传给收藏箱的数据加载器；测试可注入。
  final Future<List<FavEntry>> Function()? loadEntries;

  /// 传给同步单元页的仓库；测试可注入。
  final SyncUnitRepository? syncRepository;

  /// 传给设置页与回收站的仓库；测试可注入。
  final TrashRepository? trashRepository;
  final StorageSettingsRepository? storageSettings;

  /// 通知设置与权限；测试可注入。
  final NotificationSettingsRepository? notificationSettings;
  final NotificationPermissionGateway? permissionGateway;
  final TagRepository? tagRepository;
  final DataPrivacyController? dataPrivacyController;

  /// 书库（SQLite）；为空时测试用内存实现兜底。
  final Library? library;

  @override
  State<StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<StartupGate> {
  late final TrashRepository _trash = widget.trashRepository ??
      widget.library?.trash ??
      InMemoryTrashRepository();
  late final StorageSettingsRepository _storageSettings =
      widget.storageSettings ?? InMemoryStorageSettingsRepository();
  late final NotificationSettingsRepository _notificationSettings = widget
          .notificationSettings ??
      (widget.library == null
          ? InMemoryNotificationSettingsRepository()
          : KeyValueNotificationSettingsRepository(widget.library!.settings));
  late final NotificationPermissionGateway _permissionGateway =
      widget.permissionGateway ?? const NoopNotificationPermissionGateway();
  late final TagRepository _tagRepository =
      widget.tagRepository ?? InMemoryTagRepository();
  late final DataPrivacyController _dataPrivacyController =
      widget.dataPrivacyController ?? InMemoryDataPrivacyController();

  /// 默认加载器：从平台拉取后写入书库，再返回给收藏箱（真实落库路径）。
  Future<List<FavEntry>> _loadEntriesFromLibrary() async {
    final Library? library = widget.library;
    if (library == null) {
      return widget.client.favoriteEntries();
    }
    final List<FavEntry> entries = await widget.client.favoriteEntries();
    await library.items.saveAll(entries);
    return library.items.loadAll();
  }

  bool _probing = true;
  bool _loggedIn = false;
  bool _hadSaved = false;
  String? _loginError;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    // 应用启动时清理一次回收站到期项（#149 定的两个清理时点之一）。
    await _trash.cleanupExpired();
    final SavedAccount? saved = await widget.storage.load();
    if (saved == null) {
      if (mounted) setState(() => _probing = false);
      return;
    }
    _hadSaved = true;
    widget.client.setCookie(saved.cookie);
    final ProbeResult result = await widget.client.probe();
    if (!mounted) return;
    if (result.kind == ProbeKind.valid) {
      setState(() {
        _probing = false;
        _loggedIn = true;
      });
      return;
    }
    setState(() {
      _probing = false;
      _loginError = _startupMessage(result.kind);
    });
    // 只有明确「未登录」才清凭证；网络失败/被风控保留，避免把可恢复状态误判成掉登录。
    if (result.kind == ProbeKind.notLoggedIn) {
      await widget.storage.clear();
    }
  }

  String _startupMessage(ProbeKind kind) {
    switch (kind) {
      case ProbeKind.notLoggedIn:
        return loginMessageExpired;
      case ProbeKind.riskControl:
        return loginMessageRiskControl;
      case ProbeKind.networkError:
        return loginMessageNetwork;
      case ProbeKind.valid:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_probing) return const SplashPage();
    if (_loggedIn) {
      return HomePage(
        storage: widget.storage,
        client: widget.client,
        loadEntries: widget.loadEntries ?? _loadEntriesFromLibrary,
        syncRepository: widget.syncRepository ?? widget.library?.syncUnits,
        trashRepository: _trash,
        storageSettings: _storageSettings,
        notificationSettings: _notificationSettings,
        permissionGateway: _permissionGateway,
        tagRepository: _tagRepository,
        dataPrivacyController: _dataPrivacyController,
        onLoggedOut: () => setState(() {
          _loggedIn = false;
          _loginError = null;
        }),
      );
    }
    return LoginPage(
      storage: widget.storage,
      client: widget.client,
      initialError: _loginError,
      hadSavedCredential: _hadSaved,
      onLoggedIn: () => setState(() => _loggedIn = true),
    );
  }
}
