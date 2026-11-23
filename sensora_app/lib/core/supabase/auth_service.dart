import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  // Mantemos o dominio pages.dev ate que senulora.com.br esteja ativo no Cloudflare.
  // Pode ser sobrescrito na compilacao via --dart-define ou env/prod.json.
  static const String signupEmailConfirmationUrl = String.fromEnvironment(
    'SENULORA_SIGNUP_CONFIRM_URL',
    defaultValue: 'https://senulora.com.br/confirmar-email',
  );

  AuthService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  User? get currentUser => _client.auth.currentUser;
  Session? get currentSession => _client.auth.currentSession;
  Stream<AuthState> get onAuthStateChange => _client.auth.onAuthStateChange;

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) {
    return _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<AuthResponse> signUp({
    required String email,
    required String password,
  }) {
    return _client.auth.signUp(
      email: email.trim(),
      password: password,
      emailRedirectTo: signupEmailConfirmationUrl,
      data: const {'app': 'sensora'},
    );
  }

  Future<void> sendPasswordReset(String email) {
    return _client.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: 'https://senulora.com.br/redefinir-senha',
    );
  }

  Future<void> updatePassword(String password) async {
    await _client.auth.updateUser(UserAttributes(password: password));
  }

  Future<void> signOut() => _client.auth.signOut();

  String friendlyMessage(Object error) {
    if (error is AuthException) {
      final raw = error.message.toLowerCase();
      if (raw.contains('invalid login credentials')) {
        return 'E-mail ou senha incorretos.';
      }
      if (raw.contains('email not confirmed')) {
        return 'Confirme seu e-mail antes de entrar.';
      }
      if (raw.contains('user already registered')) {
        return 'Já existe uma conta com este e-mail.';
      }
      if (raw.contains('password') && raw.contains('least')) {
        return 'A senha não atende ao tamanho mínimo exigido.';
      }
      if (raw.contains('rate limit')) {
        return 'Muitas tentativas em pouco tempo. Tente novamente em instantes.';
      }
      return error.message;
    }
    return 'Não foi possível concluir a autenticação: $error';
  }
}
