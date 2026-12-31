import 'package:fluent_ui/fluent_ui.dart' as f;
import 'package:fluent_ui/fluent_ui.dart';

import 'package:bookmarkhub_android/app/app_container.dart';
import 'package:bookmarkhub_android/app/app_scope.dart';
import 'package:bookmarkhub_android/app/home_shell.dart';
import 'package:bookmarkhub_android/features/auth/login_page.dart';
import 'package:bookmarkhub_android/ui/strings.dart';
import 'package:bookmarkhub_android/ui/theme/theme_mode_store.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';

/// V2 入口：组合根装配一次，启动分流只负责选择登录页或主外壳。
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final AppContainer container = await AppContainer.bootstrap();
  runApp(AppRoot(container: container));
}

/// 主题与路由根。
class AppRoot extends StatefulWidget {
  const AppRoot({super.key, required this.container});

  final AppContainer container;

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
    return AppScope(
      container: widget.container,
      child: FluentApp(
        title: navInbox,
        debugShowCheckedModeBanner: false,
        theme: buildFluentLightTheme(),
        darkTheme: buildFluentDarkTheme(),
        themeMode: _mode,
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          f.FluentLocalizations.delegate,
        ],
        home: StartupGate(
          container: widget.container,
          themeMode: _mode,
          onThemeModeChange: _onModeChanged,
        ),
      ),
    );
  }
}

/// 启动分流：启动页 → 读凭证探活 → 登录页或外壳。
class StartupGate extends StatefulWidget {
  const StartupGate({
    super.key,
    required this.container,
    this.themeMode = ThemeMode.system,
    this.onThemeModeChange,
  });

  final AppContainer container;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode>? onThemeModeChange;

  @override
  State<StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<StartupGate> {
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
    await widget.container.trashRepository.cleanupExpired();
    // 启动只读本机凭证：有凭证立即进主页，不在启动阶段串行做网络探活。
    final List<String> saved = await widget.container.session.savedPlatforms();
    if (!mounted) return;
    setState(() {
      _probing = false;
      _loggedIn = saved.isNotEmpty;
      _hadSaved = saved.isNotEmpty;
      _loginError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_probing) return const SplashPage();
    if (_loggedIn) {
      return HomePage(
        container: widget.container,
        onLoggedOut: () => setState(() {
          _loggedIn = false;
          _loginError = null;
        }),
        themeMode: widget.themeMode,
        onThemeModeChange: widget.onThemeModeChange,
      );
    }
    return LoginPage(
      session: widget.container.session,
      initialError: _loginError,
      hadSavedCredential: _hadSaved,
      onLoggedIn: () => setState(() => _loggedIn = true),
    );
  }
}
