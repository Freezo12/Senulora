import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/reservoir/reservoir_math.dart';
import 'package:sensora/features/reservoir/widgets/reservoir_summary_card.dart';

void main() {
  testWidgets('cartao sem media continua mostrando aviso de amostras', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ReservoirSummaryCard(estimate: null, data: null),
        ),
      ),
    );
    expect(find.text('Aguardando medições suficientes'), findsOneWidget);
    expect(find.text('0 de 10 amostras válidas na janela de 15 segundos.'),
        findsOneWidget);
  });

  testWidgets('cartao com volume preserva litros, percentual e progresso', (
    tester,
  ) async {
    const estimate = ReservoirEstimate(
      distanceCm: 30,
      waterHeightCm: 70,
      volumeLiters: 336,
      capacityLiters: 480,
      percent: 70,
    );
    const window = DistanceWindow(
      received: 12,
      accepted: 10,
      meanCm: 30,
      latestAt: null,
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ReservoirSummaryCard(estimate: estimate, data: window),
        ),
      ),
    );
    expect(find.text('336.0 L'), findsOneWidget);
    expect(find.text('70.0% da capacidade'), findsOneWidget);
    final progress = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(progress.value, 0.7);
  });
}
