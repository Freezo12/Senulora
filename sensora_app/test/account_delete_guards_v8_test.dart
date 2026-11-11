import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/features/account/account_page.dart';

void main() {
  Future<void> openDeleteDialog(WidgetTester tester) async {
    await tester.tap(find.text('Excluir conta'));
    await tester.pumpAndSettle();
    expect(find.text('Excluir conta permanentemente?'), findsOneWidget);
  }

  testWidgets('cancelar exclusao nao aciona servico de conta', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: AccountPage(
          userEmail: 'teste@example.com',
          onDeleteAccount: () async { calls++; },
        ),
      ),
    );
    await openDeleteDialog(tester);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(find.text('Excluir conta permanentemente?'), findsNothing);
  });

  testWidgets('confirmacao incorreta nao exclui a conta', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: AccountPage(
          userEmail: 'teste@example.com',
          onDeleteAccount: () async { calls++; },
        ),
      ),
    );
    await openDeleteDialog(tester);
    await tester.enterText(find.byType(TextField), 'NAO');
    await tester.tap(find.text('Excluir definitivamente'));
    await tester.pumpAndSettle();
    expect(calls, 0);
  });

  testWidgets('confirmacao EXCLUIR chama a exclusao apenas uma vez', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: AccountPage(
          userEmail: 'teste@example.com',
          onDeleteAccount: () async { calls++; },
        ),
      ),
    );
    await openDeleteDialog(tester);
    await tester.enterText(find.byType(TextField), ' EXCLUIR ');
    await tester.tap(find.text('Excluir definitivamente'));
    // O fluxo de sucesso deixa o indicador "Excluindo..." ativo ate que
    // o controlador de autenticacao substitua a tela. Sua animacao e
    // continua, portanto pumpAndSettle() nunca terminaria neste teste
    // isolado (sem o controlador real de navegacao).
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();
    expect(calls, 1);
    expect(find.text('Excluindo...'), findsOneWidget);

    // Avancar mais um pouco sem aguardar a animacao infinita terminar.
    // O callback deve ter sido chamado uma unica vez.
    await tester.pump(const Duration(milliseconds: 200));
    expect(calls, 1);
  });

  testWidgets('falha ao excluir nao impede nova tentativa', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: AccountPage(
          userEmail: 'teste@example.com',
          onDeleteAccount: () async {
            calls++;
            throw StateError('Falha simulada');
          },
        ),
      ),
    );
    await openDeleteDialog(tester);
    await tester.enterText(find.byType(TextField), 'EXCLUIR');
    await tester.tap(find.text('Excluir definitivamente'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.textContaining('Não foi possível excluir a conta'), findsOneWidget);
    expect(find.text('Excluir conta'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
