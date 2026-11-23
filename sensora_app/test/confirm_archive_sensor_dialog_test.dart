import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/features/admin/widgets/confirm_archive_sensor_dialog.dart';

void main() {
  testWidgets('remocao exige confirmacao e Cancelar nao arquiva',
      (tester) async {
    bool? result;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => FilledButton(
            onPressed: () async {
              result = await showDialog<bool>(
                context: context,
                builder: (_) => const ConfirmArchiveSensorDialog(
                  sensorName: 'Sensor Teste',
                  sensorType: 'test_sensor',
                  deviceName: 'ESP32 Teste',
                ),
              );
            },
            child: const Text('Abrir'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Remover sensor do Senulora?'), findsOneWidget);
    final action = find.widgetWithText(FilledButton, 'Remover sensor');
    expect(tester.widget<FilledButton>(action).onPressed, isNull);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(result, isFalse);
  });

  testWidgets('remocao so habilita depois de marcar ciencia',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: ConfirmArchiveSensorDialog(
          sensorName: 'Sensor Teste',
          sensorType: 'test_sensor',
          deviceName: 'ESP32 Teste',
        ),
      ),
    ));
    final remove = find.widgetWithText(FilledButton, 'Remover sensor');
    expect(tester.widget<FilledButton>(remove).onPressed, isNull);
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    expect(tester.widget<FilledButton>(remove).onPressed, isNotNull);
  });
}
