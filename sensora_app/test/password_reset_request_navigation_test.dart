import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sensora/core/supabase/auth_service.dart';
import 'package:sensora/features/auth/login_page.dart';

void main() {
  testWidgets('Recuperação abre sem e-mail preenchido no login', (tester) async {
    final client = SupabaseClient(
      'https://example.supabase.co',
      'chave-publica-exclusiva-para-teste',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    await tester.pumpWidget(MaterialApp(
      home: LoginPage(authService: AuthService(client: client)),
    ));
    await tester.ensureVisible(find.text('Esqueci a senha'));
    await tester.tap(find.text('Esqueci a senha'));
    await tester.pumpAndSettle();
    expect(find.text('Recuperar sua senha'), findsOneWidget);
    expect(find.text('Enviar link de recuperação'), findsOneWidget);
    expect(find.text('Informe um e-mail válido.'), findsNothing);
  });
}
