import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/features/reservoir/models/reservoir_readings_preview.dart';
import 'package:sensora/features/reservoir/widgets/reservoir_readings_preview_card.dart';

void main() {
  test('10 leituras de minutos distintos recentes ficam prontas', () {
    final now = DateTime.utc(2026, 11, 23, 20, 0);
    final preview = ReservoirReadingsPreview.fromTimestamps([
      for (var i = 0; i < 10; i++) now.subtract(Duration(minutes: i)),
    ], checkedAt: now);
    expect(preview.count, 10);
    expect(preview.oldestAt, now.subtract(const Duration(minutes: 9)));
    expect(preview.latestAt, now);
    expect(preview.hasTenRecentReadings(now), isTrue);
  });

  test('mistura de leituras antigas nao fica pronta', () {
    final now = DateTime.utc(2026, 11, 23, 20, 0);
    final preview = ReservoirReadingsPreview.fromTimestamps([
      for (var i = 0; i < 9; i++) now.subtract(Duration(minutes: i)),
      now.subtract(const Duration(days: 1)),
    ], checkedAt: now);
    expect(preview.count, 10);
    expect(preview.hasTenRecentReadings(now), isFalse);
  });

  test('apenas 9 leituras recentes nao fica pronta', () {
    final now = DateTime.utc(2026, 11, 23, 20, 0);
    final preview = ReservoirReadingsPreview.fromTimestamps([
      for (var i = 0; i < 9; i++) now.subtract(Duration(minutes: i)),
    ], checkedAt: now);
    expect(preview.count, 9);
    expect(preview.hasTenRecentReadings(now), isFalse);
  });

  test('ordena entrada e limita a dez horarios', () {
    final now = DateTime.utc(2026, 11, 23, 20, 0);
    final preview = ReservoirReadingsPreview.fromTimestamps([
      for (var i = 19; i >= 0; i--) now.subtract(Duration(minutes: i)),
    ], checkedAt: now);
    expect(preview.count, 10);
    expect(preview.oldestAt, now.subtract(const Duration(minutes: 9)));
  });

  testWidgets('mostra leitura mais antiga e quantidade ANTES do calculo',
      (tester) async {
    final now = DateTime.now().toUtc();
    final preview = ReservoirReadingsPreview.fromTimestamps([
      for (var i = 0; i < 10; i++) now.subtract(Duration(minutes: i)),
    ], checkedAt: now);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: ReservoirReadingsPreviewCard(
            preview: preview,
            loading: false,
            error: null,
            onRefresh: () {},
          ),
        ),
      ),
    ));
    expect(find.textContaining('VERIFICAR LEITURAS ANTES DE CALCULAR'), findsOneWidget);
    expect(find.text('Leituras encontradas: 10 de 10'), findsOneWidget);
    expect(find.textContaining('Mais antiga:'), findsOneWidget);
    expect(find.textContaining('Mais recente:'), findsOneWidget);
    expect(find.byTooltip('Atualizar horários das leituras'), findsOneWidget);
  });

  testWidgets('sem 10 leituras sinaliza que nao estao recentes', (tester) async {
    final now = DateTime.now().toUtc();
    final preview = ReservoirReadingsPreview.fromTimestamps([
      now.subtract(const Duration(days: 1)),
    ], checkedAt: now);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ReservoirReadingsPreviewCard(
          preview: preview,
          loading: false,
          error: null,
          onRefresh: () {},
        ),
      ),
    ));
    expect(find.text('Leituras encontradas: 1 de 10'), findsOneWidget);
    expect(find.textContaining('Ainda não há 10 leituras recentes'), findsOneWidget);
  });
}
