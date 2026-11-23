import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/features/admin/widgets/admin_transfer_card.dart';

void main() {
  testWidgets('Exige e-mail, confirmacao e segundo dialogo', (tester) async {
    int calls = 0;
    int completed = 0;
    String receivedEmail = '';
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: AdminTransferCard(
            onTransfer: (email, confirmation) async {
              calls++;
              receivedEmail = email;
              expect(confirmation, 'TRANSFERIR ADMIN');
            },
            onTransferred: () { completed++; },
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Transferir administração global'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Iniciar transferência'));
    await tester.tap(find.text('Iniciar transferência'));
    await tester.pumpAndSettle();
    expect(find.text('Informe um e-mail válido.'), findsOneWidget);
    expect(calls, 0);

    await tester.enterText(find.byType(TextFormField).at(0), 'teste@exemplo.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'TRANSFERIR ADMIN');
    await tester.ensureVisible(find.text('Iniciar transferência'));
    await tester.tap(find.text('Iniciar transferência'));
    await tester.pumpAndSettle();
    expect(find.text('Confirmar transferência global?'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(calls, 0);

    await tester.ensureVisible(find.text('Iniciar transferência'));
    await tester.tap(find.text('Iniciar transferência'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transferir administração'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(completed, 1);
    expect(receivedEmail, 'teste@exemplo.com');
  });
}
