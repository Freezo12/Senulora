import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/reservoir/reservoir_math.dart';
import 'package:sensora/features/reservoir/widgets/reservoir_summary_card.dart';

void main() {
  final now = DateTime.utc(2026, 11, 23, 20);

  test('mais antiga corresponde a decima das dez ultimas', () {
    final readings = <DistanceSample>[
      for (var i = 0; i < 10; i++)
        DistanceSample(
          valueCm: 50,
          measuredAt: now.subtract(Duration(minutes: i)),
        ),
    ];
    final result = DistanceAverager.aggregateLatest(readings, now: now);
    expect(result.ready, isTrue);
    expect(result.received, 10);
    expect(result.latestAt, now);
    expect(result.oldestAt, now.subtract(const Duration(minutes: 9)));
  });

  test('mais antiga inclui leitura consultada descartada do calculo', () {
    final readings = <DistanceSample>[
      for (var i = 0; i < 10; i++)
        DistanceSample(
          valueCm: i == 9 ? -1 : 50,
          measuredAt: now.subtract(Duration(minutes: i)),
        ),
    ];
    final result = DistanceAverager.aggregateLatest(readings, now: now);
    expect(result.meanCm, isNull);
    expect(result.received, 9);
    expect(result.oldestAt, now.subtract(const Duration(minutes: 9)));
  });

  test('menos de dez leituras tambem informa a mais antiga', () {
    final result = DistanceAverager.aggregateLatest([
      DistanceSample(valueCm: 50, measuredAt: now),
      DistanceSample(
        valueCm: 50,
        measuredAt: now.subtract(const Duration(minutes: 1)),
      ),
    ], now: now);
    expect(result.meanCm, isNull);
    expect(result.oldestAt, now.subtract(const Duration(minutes: 1)));
  });

  testWidgets('mostra data da mais antiga e alerta quando intervalo e antigo',
      (tester) async {
    final latest = DateTime.now().toUtc().subtract(const Duration(minutes: 1));
    final oldest = latest.subtract(const Duration(days: 1));
    final data = DistanceWindow(
      received: 10,
      accepted: 10,
      meanCm: 50,
      latestAt: latest,
      oldestAt: oldest,
    );
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: ReservoirSummaryCard(
            estimate: null,
            data: data,
            hasRequested: true,
          ),
        ),
      ),
    ));
    expect(find.textContaining('Última medição registrada'), findsOneWidget);
    expect(find.textContaining('Leitura mais antiga consultada'), findsOneWidget);
    expect(find.textContaining('a média inclui medições com mais de 30 minutos'), findsOneWidget);
  });

  testWidgets('dez leituras recentes nao geram aviso de dados antigos',
      (tester) async {
    final latest = DateTime.now().toUtc().subtract(const Duration(minutes: 1));
    final oldest = latest.subtract(const Duration(minutes: 9));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: ReservoirSummaryCard(
            estimate: null,
            data: DistanceWindow(
              received: 10, accepted: 10, meanCm: 50,
              latestAt: latest, oldestAt: oldest,
            ),
            hasRequested: true,
          ),
        ),
      ),
    ));
    expect(find.textContaining('Leitura mais antiga consultada'), findsOneWidget);
    expect(find.textContaining('Atenção:'), findsNothing);
  });
}
