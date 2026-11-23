import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/features/admin/widgets/change_device_role_dialog.dart';

void main() {
  testWidgets('Nao permite salvar o papel inalterado', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ChangeDeviceRoleDialog(
            userLabel: 'usuario@example.com',
            deviceName: 'ESP32 Temp&Humi',
            currentRole: 'manager',
          ),
        ),
      ),
    );

    final save = find.widgetWithText(FilledButton, 'Salvar alteração');
    expect(save, findsOneWidget);
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    expect(find.textContaining('EMQX'), findsWidgets);
  });

  testWidgets('Permite selecionar Viewer sem apagar acessos', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ChangeDeviceRoleDialog(
            userLabel: 'usuario@example.com',
            deviceName: 'ESP32 Temp&Humi',
            currentRole: 'manager',
          ),
        ),
      ),
    );

    await tester.tap(find.text('Manager').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Viewer').last);
    await tester.pumpAndSettle();

    final save = find.widgetWithText(FilledButton, 'Salvar alteração');
    expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
  });
}
