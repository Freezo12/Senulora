import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/reservoir/reservoir_math.dart';
import 'package:sensora/features/reservoir/controllers/reservoir_readings_controller.dart';

void main() {
  final now = DateTime.utc(2026, 11, 23, 20);
  const geometry = ReservoirGeometry(
    shape: ReservoirShape.rectangular,
    heightCm: 400,
    sensorToBottomCm: 400,
    widthCm: 100,
    lengthCm: 200,
  );

  List<DistanceSample> samples(int count, {double distanceCm = 50}) => [
    for (var i = 0; i < count; i++)
      DistanceSample(
        valueCm: distanceCm,
        measuredAt: now.subtract(Duration(minutes: i)),
      ),
  ];

  test('10 leituras em 10 minutos geram media e volume corretos', () {
    final result = DistanceAverager.aggregateLatest(
      samples(10), now: now, geometry: geometry,
    );
    expect(result.ready, isTrue);
    expect(result.received, 10);
    expect(result.accepted, 10);
    expect(result.meanCm, closeTo(50, 0.0001));
    final estimate = geometry.estimate(result.meanCm!);
    expect(estimate, isNotNull);
    expect(estimate!.volumeLiters, closeTo(7000, 0.0001));
    expect(estimate.percent, closeTo(87.5, 0.0001));
  });

  test('9 leituras ainda nao permitem calculo', () {
    final result = DistanceAverager.aggregateLatest(
      samples(9), now: now, geometry: geometry,
    );
    expect(result.meanCm, isNull);
    expect(result.received, 9);
  });

  test('Leituras mais antigas continuam validas e possuem data', () {
    final old = now.subtract(const Duration(days: 3));
    final records = [
      for (var i = 0; i < 10; i++)
        DistanceSample(
          valueCm: 50,
          measuredAt: old.subtract(Duration(minutes: i)),
        ),
    ];
    final result = DistanceAverager.aggregateLatest(
      records, now: now, geometry: geometry,
    );
    expect(result.ready, isTrue);
    expect(result.latestAt, old);
  });

  test('Leitura fisicamente impossivel nao vira media artificial', () {
    final records = samples(10);
    records[0] = DistanceSample(valueCm: 900, measuredAt: now);
    final result = DistanceAverager.aggregateLatest(
      records, now: now, geometry: geometry,
    );
    expect(result.meanCm, isNull);
    expect(result.received, 9);
  });

  test('Leitura discrepante plausivel e excluida da media', () {
    final records = samples(10);
    records[0] = DistanceSample(valueCm: 80, measuredAt: now);
    final result = DistanceAverager.aggregateLatest(
      records, now: now, geometry: geometry,
    );
    expect(result.ready, isTrue);
    expect(result.accepted, 9);
    expect(result.meanCm, closeTo(50, 0.0001));
  });

  test('Controller so consulta quando o usuario solicita', () async {
    var calls = 0;
    final controller = ReservoirReadingsController(
      deviceId: 'teste',
      geometry: () => geometry,
      clock: () => now,
      loadDistances: (_) async {
        calls++;
        return samples(10);
      },
    );
    expect(calls, 0);
    expect(controller.hasRequested, isFalse);
    await controller.refresh();
    expect(calls, 1);
    expect(controller.hasRequested, isTrue);
    expect(controller.window?.ready, isTrue);
    controller.clear();
    expect(controller.window, isNull);
    expect(controller.hasRequested, isFalse);
    controller.dispose();
  });
}
