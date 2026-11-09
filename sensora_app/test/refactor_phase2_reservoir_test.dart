import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/reservoir/reservoir_math.dart';

void main() {
  test('classes de geometria mantem exportacao pelo caminho antigo', () {
    const geometry = ReservoirGeometry(
      shape: ReservoirShape.rectangular,
      heightCm: 100,
      sensorToBottomCm: 100,
      widthCm: 60,
      lengthCm: 80,
    );
    expect(geometry.estimate(30)!.volumeLiters, closeTo(336, 0.001));
  });

  test('10 leituras validas geram a mesma media de distancia', () {
    final now = DateTime.utc(2026, 11, 9, 12);
    final samples = List.generate(
      10,
      (i) => DistanceSample(
        valueCm: 30,
        measuredAt: now.subtract(Duration(seconds: i)),
      ),
    );
    final window = DistanceAverager.aggregate(samples, now: now);
    expect(window.ready, isTrue);
    expect(window.meanCm, 30);
    expect(window.accepted, 10);
  });
}
