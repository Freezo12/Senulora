import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/reservoir/reservoir_math.dart';

void main() {
  test('reservatorio retangular: 336 litros e 70%', () {
    const geometry = ReservoirGeometry(
      shape: ReservoirShape.rectangular,
      heightCm: 100,
      sensorToBottomCm: 100,
      widthCm: 60,
      lengthCm: 80,
    );
    final result = geometry.estimate(30)!;
    expect(result.capacityLiters, closeTo(480, 0.001));
    expect(result.volumeLiters, closeTo(336, 0.001));
    expect(result.percent, closeTo(70, 0.001));
  });

  test('cilindro tem metade do volume na metade da altura', () {
    const geometry = ReservoirGeometry(
      shape: ReservoirShape.verticalCylinder,
      heightCm: 100,
      sensorToBottomCm: 110,
      diameterCm: 100,
    );
    final result = geometry.estimate(60)!;
    expect(result.percent, closeTo(50, 0.001));
  });

  test('cone ponta para baixo: meia altura nao significa 50% do volume', () {
    const geometry = ReservoirGeometry(
      shape: ReservoirShape.cone,
      heightCm: 100,
      sensorToBottomCm: 100,
      diameterCm: 100,
    );
    expect(geometry.estimate(50)!.percent, closeTo(12.5, 0.01));
  });

  test('cone ponta para cima: meia altura = 87.5% do volume', () {
    const geometry = ReservoirGeometry(
      shape: ReservoirShape.cone,
      heightCm: 100,
      sensorToBottomCm: 100,
      diameterCm: 100,
      coneTipUp: true,
    );
    expect(geometry.estimate(50)!.percent, closeTo(87.5, 0.01));
  });

  test('tronco de cone em extremos corresponde a 0% e 100%', () {
    const geometry = ReservoirGeometry(
      shape: ReservoirShape.truncatedCone,
      heightCm: 100,
      sensorToBottomCm: 100,
      bottomDiameterCm: 80,
      topDiameterCm: 100,
    );
    expect(geometry.estimate(100)!.percent, closeTo(0, 0.001));
    expect(geometry.estimate(1)!.percent, greaterThan(90));
  });

  test('menos de 10 leituras nao gera volume', () {
    final now = DateTime.utc(2026, 11, 4, 14);
    final readings = List.generate(
      9,
      (i) => DistanceSample(
        valueCm: 30 + i / 10,
        measuredAt: now.subtract(Duration(seconds: i)),
      ),
    );
    final result = DistanceAverager.aggregate(readings, now: now);
    expect(result.ready, isFalse);
    expect(result.accepted, 9);
  });

  test('10 leituras e 1 outlier: media robusta', () {
    final now = DateTime.utc(2026, 11, 4, 14);
    final readings =
        List.generate(
          10,
          (i) => DistanceSample(
            valueCm: 30 + (i.isEven ? 0.1 : -0.1),
            measuredAt: now.subtract(Duration(seconds: i)),
          ),
        )..add(
          DistanceSample(
            valueCm: 200,
            measuredAt: now.subtract(const Duration(seconds: 10)),
          ),
        );
    final result = DistanceAverager.aggregate(readings, now: now);
    expect(result.ready, isTrue);
    expect(result.accepted, 10);
    expect(result.meanCm, closeTo(30, 0.01));
  });

  test('leituras antigas nao entram na janela de 15 segundos', () {
    final now = DateTime.utc(2026, 11, 4, 14);
    final readings = List.generate(
      10,
      (i) => DistanceSample(
        valueCm: 30,
        measuredAt: now.subtract(Duration(seconds: 16 + i)),
      ),
    );
    expect(DistanceAverager.aggregate(readings, now: now).ready, isFalse);
  });
}
