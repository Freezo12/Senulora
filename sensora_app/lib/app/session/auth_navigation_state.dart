/// Mantem apenas a identidade de rota e o estado de recuperacao de senha.
///
/// Nao conhece Navigator, Supabase, MQTT ou widgets. A pagina raiz continua
/// responsavel por executar a navegacao e limpar os servicos da conta.
class AuthNavigationState {
  AuthNavigationState({String? initialUserId}) : _userId = initialUserId;

  String? _userId;
  bool _passwordRecovery = false;

  bool get passwordRecovery => _passwordRecovery;

  String get routeIdentity {
    final id = _userId;
    if (id == null) return 'login';
    if (_passwordRecovery) return 'password-recovery:$id';
    return 'home:$id';
  }

  /// Retorna true apenas quando uma identidade autenticada mudou.
  /// A ordem de tratamento dos eventos segue a implementacao anterior.
  bool applyAuthEvent({
    required String? userId,
    required bool signedOut,
    required bool passwordRecoveryEvent,
  }) {
    final previousId = _userId;
    if (signedOut || userId == null) {
      clear();
      return false;
    }
    _userId = userId;
    if (passwordRecoveryEvent) _passwordRecovery = true;
    return previousId != userId;
  }

  void completePasswordRecovery() {
    _passwordRecovery = false;
  }

  void clear() {
    _userId = null;
    _passwordRecovery = false;
  }
}
