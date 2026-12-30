import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'package:bookmarkhub_android/data/platform/adapters.dart';
import 'package:bookmarkhub_android/data/platform/default_adapter_factories.dart';
import 'package:bookmarkhub_android/api.dart';
import 'package:bookmarkhub_android/data/content/xiaoheihe_content.dart';
import 'package:bookmarkhub_android/data/content/zhihu_content.dart';
import 'package:bookmarkhub_android/data_privacy.dart';
import 'package:bookmarkhub_android/db.dart';
import 'package:bookmarkhub_android/core/http_transport.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/notifications.dart';
import 'package:bookmarkhub_android/domain/search/search.dart';
import 'package:bookmarkhub_android/settings_storage.dart';
import 'package:bookmarkhub_android/storage.dart';
import 'package:bookmarkhub_android/domain/sync/sync_pipeline.dart';
import 'package:bookmarkhub_android/sync_units.dart';
import 'package:bookmarkhub_android/tag_management.dart';
import 'package:bookmarkhub_android/trash.dart';
import 'package:bookmarkhub_android/ui/theme/app_theme.dart';
import 'package:bookmarkhub_android/ui/theme/theme_mode_store.dart';
import 'package:bookmarkhub_android/ui.dart';

/// V2 入口：装配存储、客户端与书库，交给启动分流决定进登录页还是外壳。
///
/// 应用标题 `nav.inbox`「收藏箱」直接用 [ui.dart] 的 `navInbox`——同一个键
/// 只留一条声明路径，不在两个文件里各写一份字面量。
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final AccountStorage storage = AccountStorage();
  // 书库要拿到同一个凭证存储：同步单元页靠它读各平台的 Cookie 才能列出收藏夹。
  final Library library = await Library.openDefault(credentials: storage);
  runApp(
    AppRoot(
      storage: storage,
      client: ApiClient(),
      library: library,
    ),
  );
}

/// 主题与路由根。
class AppRoot extends StatefulWidget {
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
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> {
  static const ThemeModeStore _themeStore = ThemeModeStore();
  ThemeMode _mode = ThemeMode.system;

  @override
  void initState() {
    super.initState();
    _themeStore.load().then((ThemeMode mode) {
      if (mounted) setState(() => _mode = mode);
    });
  }

  Future<void> _onModeChanged(ThemeMode mode) async {
    if (mode == _mode) return;
    setState(() => _mode = mode);
    await _themeStore.save(mode);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: navInbox,
      debugShowCheckedModeBanner: false,
      theme: buildCmpLightTheme(),
      darkTheme: buildCmpDarkTheme(),
      themeMode: _mode,
      home: StartupGate(
        storage: widget.storage,
        client: widget.client,
        library: widget.library,
        themeMode: _mode,
        onThemeModeChange: _onModeChanged,
      ),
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
    this.libraryPath,
    this.zhihuContentSource,
    this.xiaoheiheContentSource,
    this.transport,
    this.themeMode = ThemeMode.system,
    this.onThemeModeChange,
  });

  /// 当前主题档与切换回调，由 [AppRoot] 注入。
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode>? onThemeModeChange;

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

  /// 库文件路径（导入前拿来做文件级备份）。
  final String? libraryPath;

  /// 知乎正文内容源；为空且存在书库时使用真实抓取 + SQLite 缓存。
  final ZhihuContentSource? zhihuContentSource;

  /// 小黑盒正文内容源；为空且存在书库时使用真实抓取 + SQLite 缓存。
  final XiaoheiheContentService? xiaoheiheContentSource;

  /// 启动探活与知乎正文抓取使用的取数实现；测试可注入假实现。
  final HttpTransport? transport;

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
      widget.dataPrivacyController ?? _defaultDataPrivacyController();

  /// 数据与隐私页的默认控制器：**有真实库就用真实实现**（导出落真实文件、
  /// 导入写真实库、统计走真实表）；没有库时才退回内存桩（测试用）。
  DataPrivacyController _defaultDataPrivacyController() {
    final Library? library = widget.library;
    if (library == null) return InMemoryDataPrivacyController();
    return SqliteDataPrivacyController(
      db: library.db,
      backupDirectory: _backupDirectory(),
      dbPath: library.path,
    );
  }

  /// 导出目录：库文件旁边的 backups 子目录。
  Directory _backupDirectory() {
    final Library? library = widget.library;
    final String base =
        library?.path ?? p.join(Directory.current.path, libraryFileName);
    return Directory(p.join(p.dirname(base), 'backups'));
  }

  /// 收藏箱的数据层检索（#221）：按关键词查库，返回条数与命中总数。
  Future<SearchOutcome> _searchEntries(String keyword) async {
    final Library? library = widget.library;
    if (library == null) {
      final List<FavEntry> entries = await widget.client.favoriteEntries();
      return SearchOutcome(
        entries:
            entries.where((FavEntry entry) => entry.matches(keyword)).toList(),
        totalCount: entries.length,
        returnedCount: entries.length,
        truncatedByResultLimit: false,
        truncatedByScanLimit: false,
      );
    }
    return searchItems(library.db, keyword);
  }

  /// 默认加载器：按已登录的平台跑真实同步管线（拉取 + 按 #179 写进真实库），
  /// 再把库里的条目返回给收藏箱。
  ///
  /// 凭证只从应用自己的凭证存储取（登录页粘贴的那份），不读人工验收用的凭证目录。
  Future<List<FavEntry>> _loadEntriesFromLibrary() async {
    final Library? library = widget.library;
    if (library == null) {
      return widget.client.favoriteEntries();
    }
    try {
      final SyncCoordinator coordinator = SyncCoordinator(
        credentials: widget.storage,
        store: library.syncStore,
        adapterFactories:
            defaultAdapterFactories(const RealHttpTransport()),
      );
      await coordinator.runAll();
    } catch (_) {
      // 同步这一步出问题也要让用户看到库里已有的条目，所以这里不把异常抛给页面。
      // 平台侧的登录失效与网络失败由管线自己记进批次，不走异常。
    }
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
    final SavedAccount? biliAccount = await widget.storage.load();
    final String? zhihuCookie =
        await widget.storage.loadCookie(platformZhihu);
    final String? xiaoheiheCookie =
        await widget.storage.loadCookie(platformXiaoheihe);
    final bool hasBili =
        biliAccount != null && biliAccount.cookie.trim().isNotEmpty;
    final bool hasZhihu = zhihuCookie != null && zhihuCookie.trim().isNotEmpty;
    final bool hasXiaoheihe =
        xiaoheiheCookie != null && xiaoheiheCookie.trim().isNotEmpty;
    if (!hasBili && !hasZhihu && !hasXiaoheihe) {
      if (mounted) setState(() => _probing = false);
      return;
    }
    _hadSaved = true;
    ProbeKind? failure;
    if (hasBili) {
      widget.client.setCookie(biliAccount.cookie);
      final ProbeResult result = await widget.client.probe();
      if (!mounted) return;
      if (result.kind == ProbeKind.valid) {
        setState(() {
          _probing = false;
          _loggedIn = true;
        });
        return;
      }
      if (result.kind == ProbeKind.notLoggedIn) {
        // 明确「未登录」才清凭证；网络失败/被风控保留，避免误判掉登录。
        await widget.storage.clear();
      } else {
        failure = result.kind;
      }
    }
    if (hasZhihu) {
      final ZhihuAdapter adapter = ZhihuAdapter(
        transport: widget.transport ?? const RealHttpTransport(),
        cookie: zhihuCookie,
      );
      final LoginStatus status = await adapter.checkLogin();
      if (!mounted) return;
      if (status == LoginStatus.valid) {
        setState(() {
          _probing = false;
          _loggedIn = true;
        });
        return;
      }
      if (status == LoginStatus.notLoggedIn) {
        await widget.storage.clearCookie(platformZhihu);
      } else {
        failure ??= status == LoginStatus.riskControl
            ? ProbeKind.riskControl
            : ProbeKind.networkError;
      }
    }
    if (hasXiaoheihe) {
      final XiaoheiheAdapter adapter = XiaoheiheAdapter(
        transport: widget.transport ?? const RealHttpTransport(),
        cookie: xiaoheiheCookie,
      );
      final LoginStatus status = await adapter.checkLogin();
      if (!mounted) return;
      if (status == LoginStatus.valid) {
        setState(() {
          _probing = false;
          _loggedIn = true;
        });
        return;
      }
      if (status == LoginStatus.notLoggedIn) {
        await widget.storage.clearCookie(platformXiaoheihe);
      } else {
        failure ??= status == LoginStatus.riskControl
            ? ProbeKind.riskControl
            : ProbeKind.networkError;
      }
    }
    if (!mounted) return;
    setState(() {
      _probing = false;
      _loginError =
          failure == null ? loginMessageExpired : _startupMessage(failure);
    });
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
        linkAddRepository: widget.library?.linkAdd,
        searchEntries: _searchEntries,
        zhihuContentSource: widget.zhihuContentSource ??
            (widget.library == null
                ? null
                : ZhihuContentService(
                    cache: widget.library!.contentCache,
                    credentials: widget.storage,
                  )),
        xiaoheiheContentSource: widget.xiaoheiheContentSource ??
            (widget.library == null
                ? null
                : XiaoheiheContentService(
                    cache: widget.library!.contentCache,
                    credentials: widget.storage,
                  )),
        themeMode: widget.themeMode,
        onThemeModeChange: widget.onThemeModeChange,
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
