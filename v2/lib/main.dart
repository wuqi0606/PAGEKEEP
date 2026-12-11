import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'storage.dart';
import 'ui.dart';

/// V2 入口：装配存储与客户端，交给启动分流决定进登录页还是外壳。
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(AppRoot(storage: AccountStorage(), client: ApiClient()));
}

/// 主题与路由根。
class AppRoot extends StatelessWidget {
  const AppRoot({super.key, required this.storage, required this.client});

  final AccountStorage storage;
  final ApiClient client;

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
      home: StartupGate(storage: storage, client: client),
    );
  }
}

/// 启动分流：启动页 → 读凭证探活 → 登录页或外壳。
class StartupGate extends StatefulWidget {
  const StartupGate({super.key, required this.storage, required this.client});

  final AccountStorage storage;
  final ApiClient client;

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
      return HomePage(storage: widget.storage, client: widget.client);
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
