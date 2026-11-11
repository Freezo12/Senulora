import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/app/session/auth_navigation_state.dart';

void main() {
  test('sem sessao a rota inicial continua sendo login', () {
    final state = AuthNavigationState();
    expect(state.routeIdentity, 'login');
    expect(state.passwordRecovery, isFalse);
  });

  test('usuario autenticado abre home com a identidade correta', () {
    final state = AuthNavigationState(initialUserId: 'conta-a');
    expect(state.routeIdentity, 'home:conta-a');
  });

  test('login novo sinaliza bootstrap do cadastro uma vez', () {
    final state = AuthNavigationState();
    expect(
      state.applyAuthEvent(
        userId: 'conta-a',
        signedOut: false,
        passwordRecoveryEvent: false,
      ),
      isTrue,
    );
    expect(
      state.applyAuthEvent(
        userId: 'conta-a',
        signedOut: false,
        passwordRecoveryEvent: false,
      ),
      isFalse,
    );
    expect(state.routeIdentity, 'home:conta-a');
  });

  test('recuperacao de senha muda e restaura apenas a rota', () {
    final state = AuthNavigationState(initialUserId: 'conta-a');
    expect(
      state.applyAuthEvent(
        userId: 'conta-a',
        signedOut: false,
        passwordRecoveryEvent: true,
      ),
      isFalse,
    );
    expect(state.routeIdentity, 'password-recovery:conta-a');
    state.completePasswordRecovery();
    expect(state.routeIdentity, 'home:conta-a');
  });

  test('troca de usuario sinaliza necessidade de novo cadastro', () {
    final state = AuthNavigationState(initialUserId: 'conta-a');
    expect(
      state.applyAuthEvent(
        userId: 'conta-b',
        signedOut: false,
        passwordRecoveryEvent: false,
      ),
      isTrue,
    );
    expect(state.routeIdentity, 'home:conta-b');
  });

  test('logout limpa identidade e recuperacao', () {
    final state = AuthNavigationState(initialUserId: 'conta-a');
    state.applyAuthEvent(
      userId: 'conta-a',
      signedOut: false,
      passwordRecoveryEvent: true,
    );
    expect(
      state.applyAuthEvent(
        userId: 'conta-a',
        signedOut: true,
        passwordRecoveryEvent: false,
      ),
      isFalse,
    );
    expect(state.routeIdentity, 'login');
    expect(state.passwordRecovery, isFalse);
  });

  test('evento sem usuario equivale a sessao ausente', () {
    final state = AuthNavigationState(initialUserId: 'conta-a');
    expect(
      state.applyAuthEvent(
        userId: null,
        signedOut: false,
        passwordRecoveryEvent: false,
      ),
      isFalse,
    );
    expect(state.routeIdentity, 'login');
  });
}
