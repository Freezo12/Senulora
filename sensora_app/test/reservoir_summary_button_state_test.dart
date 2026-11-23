import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/reservoir/reservoir_math.dart';
import 'package:sensora/features/reservoir/widgets/reservoir_summary_card.dart';

void main() {
  testWidgets('Antes do botao, nao mostra percentual inventado', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: ReservoirSummaryCard(
          estimate: null, data: null, hasRequested: false,
        ),
      ),
    ));
    expect(find.text('Pronto para calcular'), findsOneWidget);
    expect(find.textContaining('87,5%'), findsNothing);
  });

  testWidgets('Compatibilidade: cartao legado mostra aviso antigo', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: ReservoirSummaryCard(estimate: null, data: null),
      ),
    ));
    expect(find.text('Aguardando medições suficientes'), findsOneWidget);
    expect(find.textContaining('0 de 10 amostras válidas'), findsOneWidget);
  });

  testWidgets('Compatibilidade: cartao legado preserva volume', (tester) async {
    const estimate = ReservoirEstimate(
      distanceCm: 50,
      waterHeightCm: 350,
      volumeLiters: 336,
      capacityLiters: 400,
      percent: 84,
    );
    final data = DistanceWindow(
      received: 10,
      accepted: 10,
      meanCm: 50,
      latestAt: DateTime.now().toUtc(),
    );
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ReservoirSummaryCard(estimate: estimate, data: data),
      ),
    ));
    expect(find.text('336.0 L'), findsOneWidget);
    expect(find.text('84.0% da capacidade'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });

  testWidgets('Sem 10 leituras mostra orientacao clara', (tester) async {
    final data = DistanceWindow(
      received: 4,
      accepted: 4,
      meanCm: null,
      latestAt: DateTime.now().toUtc(),
    );
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ReservoirSummaryCard(
          estimate: null,
          data: data,
          hasRequested: true,
        ),
      ),
    ));
    expect(find.text('Medições insuficientes'), findsOneWidget);
    expect(find.textContaining('4 de 10'), findsOneWidget);
  });
}
