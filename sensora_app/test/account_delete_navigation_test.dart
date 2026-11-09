import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/features/account/account_page.dart';

void main() {
  testWidgets('exclusão substitui a pilha sem duas operações de pop', (
    tester,
  ) async {
    final navigatorKey = GlobalKey<NavigatorState>();

    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () {
                Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => AccountPage(
                      userEmail: 'teste@example.com',
                      onDeleteAccount: () async {
                        // Representa o auth listener: uma única substituição de
                        // pilha, sem popUntil na AccountPage ou no MaterialApp.
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          navigatorKey.currentState?.pushAndRemoveUntil<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => const Scaffold(
                                body: Center(child: Text('Login de teste')),
                              ),
                            ),
                            (route) => false,
                          );
                        });
                      },
                    ),
                  ),
                );
              },
              child: const Text('Abrir conta'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir conta'));
    await tester.pumpAndSettle();
    expect(find.text('Minha conta'), findsOneWidget);

    await tester.tap(find.text('Excluir conta'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'EXCLUIR');
    await tester.tap(find.text('Excluir definitivamente'));
    await tester.pumpAndSettle();

    expect(find.text('Login de teste'), findsOneWidget);
    expect(find.text('Minha conta'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
