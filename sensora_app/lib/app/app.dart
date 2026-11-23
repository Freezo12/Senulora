import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/mqtt/mqtt_credentials_repository.dart';
import '../core/mqtt/mqtt_service.dart';
import '../core/supabase/account_service.dart';
import '../core/supabase/auth_service.dart';
import '../core/supabase/sensor_history_repository.dart';
import '../core/supabase/sensor_registry_repository.dart';
import '../features/auth/login_page.dart';
import '../features/auth/password_recovery_page.dart';
import '../features/home/home_shell.dart';
import 'session/auth_navigation_state.dart';
import 'theme/app_colors.dart';
import 'theme/app_theme.dart';

class SensoraApp extends StatefulWidget {
  const SensoraApp({super.key});

  @override
  State<SensoraApp> createState() => _SensoraAppState();
}

class _SensoraAppState extends State<SensoraApp> {
  late final MqttCredentialsRepository _mqttCredentialsRepository;
  late final MqttService _mqttService;
  late final AuthService _authService;
  late final AccountService _accountService;
  late final SensorHistoryRepository _historyRepository;
  late final SensorRegistryRepository _sensorRegistryRepository;
  late final AuthNavigationState _authNavigation;

  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  StreamSubscription<AuthState>? _authSubscription;

  User? _user;
  bool _ready = false;
  bool _navigationScheduled = false;
  String? _shownRoute;

  @override
  void initState() {
    super.initState();
    _mqttCredentialsRepository = MqttCredentialsRepository();
    _sensorRegistryRepository = SensorRegistryRepository();
    _mqttService = MqttService(
      credentialsRepository: _mqttCredentialsRepository,
      registryRepository: _sensorRegistryRepository,
    );
    _authService = AuthService();
    _accountService = AccountService();
    _historyRepository = SensorHistoryRepository();
    _user = _authService.currentUser;
    _authNavigation = AuthNavigationState(initialUserId: _user?.id);

    _authSubscription = _authService.onAuthStateChange.listen(
      _handleAuthState,
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('[AUTH] Falha no stream: $error');
        debugPrintStack(stackTrace: stackTrace);
        if (!mounted) return;
        if (_authService.currentUser == null) {
          _clearAuthenticatedState();
          _scheduleNavigation();
        }
      },
    );

    unawaited(_bootstrap());
  }

  void _handleAuthState(AuthState state) {
    if (!mounted) return;

    final nextUser = state.session?.user;
    final identityChanged = _authNavigation.applyAuthEvent(
      userId: nextUser?.id,
      signedOut: state.event == AuthChangeEvent.signedOut,
      passwordRecoveryEvent: state.event == AuthChangeEvent.passwordRecovery,
    );
    if (state.event == AuthChangeEvent.signedOut || nextUser == null) {
      _clearAuthenticatedState();
    } else {
      if (identityChanged) {
        // Uma troca direta A -> B tambem precisa invalidar o MQTT da conta A.
        // Eventos de refresh de token da mesma conta nao limpam as leituras.
        _mqttService.resetForAccountTransition(notify: false);
        unawaited(_bootstrapDatabase());
      }
      _user = nextUser;
    }

    // A rota inicial NÃO é reconstruída com MaterialApp.home.
    // O Navigator recebe uma única transição atômica por identidade/estado.
    _scheduleNavigation();
  }

  void _clearAuthenticatedState() {
    _mqttService.resetForAccountTransition(notify: false);
    _user = null;
    _authNavigation.clear();
  }

  Future<void> _bootstrap() async {
    if (_user != null) {
      await _bootstrapDatabase();
    }
    if (!mounted) return;
    _ready = true;
    _scheduleNavigation();
  }

  Future<void> _bootstrapDatabase() async {
    try {
      await _sensorRegistryRepository.fetchActiveSensors();
    } catch (error) {
      debugPrint('[SUPABASE] Cadastro de sensores indisponível: $error');
    }
  }

  Widget _destinationFor(User? user, bool recovery) {
    if (user == null) {
      return LoginPage(authService: _authService);
    }
    if (recovery) {
      return PasswordRecoveryPage(
        authService: _authService,
        onDone: () {
          if (!mounted) return;
          _authNavigation.completePasswordRecovery();
          _scheduleNavigation();
        },
      );
    }
    return HomeShell(
      mqttService: _mqttService,
      historyRepository: _historyRepository,
      userEmail: user.email ?? 'usuario@exemplo.com',
      onLogout: _logout,
      onDeleteAccount: _deleteAccount,
    );
  }

  void _scheduleNavigation() {
    if (!_ready || !mounted || _navigationScheduled) return;
    _navigationScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _navigationScheduled = false;
      if (!mounted || !_ready) return;

      final target = _authNavigation.routeIdentity;
      if (target == _shownRoute) return;
      final navigator = _navigatorKey.currentState;
      if (navigator == null) {
        _scheduleNavigation();
        return;
      }

      final userSnapshot = _user;
      final recoverySnapshot = _authNavigation.passwordRecovery;
      _shownRoute = target;
      debugPrint('[NAV] Abrindo rota raiz: $target');
      navigator.pushAndRemoveUntil<void>(
        MaterialPageRoute<void>(
          settings: RouteSettings(name: '/$target'),
          builder: (_) => _destinationFor(userSnapshot, recoverySnapshot),
        ),
        (route) => false,
      );
    });
  }

  Future<void> _logout() async {
    // O listener do Supabase realizará toda a transição de rota.
    _mqttService.resetForAccountTransition(notify: false);
    await _authService.signOut();
    if (!mounted) return;
    if (_authService.currentUser == null) {
      _clearAuthenticatedState();
      _scheduleNavigation();
    }
  }

  Future<void> _deleteAccount() async {
    // Não faz pop de AccountPage, nem altera MaterialApp.home.
    // A página de conta aguarda a operação; o listener (ou fallback abaixo)
    // faz uma única substituição da pilha inteira após o logout.
    await _accountService.deleteCurrentAccount();
    try {
      await _authService.signOut();
    } catch (error) {
      debugPrint('[AUTH] Conta excluída; signOut remoto falhou: $error');
    }
    if (!mounted) return;
    _clearAuthenticatedState();
    _scheduleNavigation();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _mqttService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // MaterialApp e sua rota home são IMUTÁVEIS para toda a sessão.
    // Isso evita trocar o subtree raiz enquanto uma rota/modal está aberta.
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Senulora',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      builder: (context, child) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: child ?? const SizedBox.shrink(),
      ),
      home: const _StartupScreen(),
    );
  }
}

class _StartupScreen extends StatelessWidget {
  const _StartupScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.surface,
      body: Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      ),
    );
  }
}
