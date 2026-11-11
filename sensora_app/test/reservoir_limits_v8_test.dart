import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/reservoir/reservoir_math.dart';

void main() {
  final now = DateTime.utc(2026, 11, 11, 12);

  const box = ReservoirGeometry(
    shape: ReservoirShape.rectangular,
    heightCm: 100,
    sensorToBottomCm: 100,
    widthCm: 60,
    lengthCm: 80,
  );

  DistanceSample sample(double cm, Duration age) => DistanceSample(
    valueCm: cm,
    measuredAt: now.subtract(age),
  );

  group('Limites da geometria - sem alterar o calculo', () {
    test('dimensoes invalidas nao geram capacidade nem volume', () {
      const invalid = ReservoirGeometry(
        shape: ReservoirShape.rectangular,
        heightCm: 0,
        sensorToBottomCm: 100,
        widthCm: 60,
        lengthCm: 80,
      );
      expect(invalid.isValid, isFalse);
      expect(invalid.capacityLiters, isNull);
      expect(invalid.estimate(20), isNull);
    });

    test('distancias nao positivas e nao finitas sao rejeitadas', () {
      expect(box.estimate(0), isNull);
      expect(box.estimate(-5), isNull);
      expect(box.estimate(double.nan), isNull);
      expect(box.estimate(double.infinity), isNull);
    });

    test('distancia alem do fundo limita o volume a zero', () {
      final value = box.estimate(150)!;
      expect(value.volumeLiters, 0);
      expect(value.percent, 0);
      expect(value.waterHeightCm, 0);
    });

    test('altura calculada nunca ultrapassa a capacidade', () {
      const shifted = ReservoirGeometry(
        shape: ReservoirShape.rectangular,
        heightCm: 100,
        sensorToBottomCm: 110,
        widthCm: 60,
        lengthCm: 80,
      );
      final value = shifted.estimate(1)!;
      expect(value.waterHeightCm, 100);
      expect(value.percent, 100);
      expect(value.volumeLiters, value.capacityLiters);
    });
  });

  group('Janela de 15 segundos - amostras reais', () {
    test('amostra com 15 segundos exatos ainda esta na janela', () {
      final samples = [
        for (var i = 0; i < 9; i++) sample(30, Duration(seconds: i)),
        sample(30, const Duration(seconds: 15)),
      ];
      final result = DistanceAverager.aggregate(samples, now: now);
      expect(result.ready, isTrue);
      expect(result.accepted, 10);
      expect(result.meanCm, 30);
    });

    test('amostra com mais de 15 segundos nao completa a janela', () {
      final samples = [
        for (var i = 0; i < 9; i++) sample(30, Duration(seconds: i)),
        sample(30, const Duration(seconds: 15, milliseconds: 1)),
      ];
      final result = DistanceAverager.aggregate(samples, now: now);
      expect(result.ready, isFalse);
      expect(result.received, 9);
      expect(result.meanCm, isNull);
    });

    test('leituras no futuro sao ignoradas', () {
      final samples = [
        for (var i = 0; i < 9; i++) sample(30, Duration(seconds: i)),
        DistanceSample(valueCm: 30, measuredAt: now.add(const Duration(seconds: 1))),
      ];
      expect(DistanceAverager.aggregate(samples, now: now).ready, isFalse);
    });

    test('amostras fora da geometria nao contam para a media', () {
      final samples = [
        for (var i = 0; i < 9; i++) sample(30, Duration(seconds: i)),
        sample(106, const Duration(seconds: 9)),
      ];
      final result = DistanceAverager.aggregate(
        samples,
        now: now,
        geometry: box,
      );
      expect(result.received, 9);
      expect(result.ready, isFalse);
    });

    test('outlier nao desloca a media das 10 amostras validas', () {
      final samples = [
        for (var i = 0; i < 10; i++) sample(30, Duration(seconds: i)),
        sample(80, const Duration(seconds: 10)),
      ];
      final result = DistanceAverager.aggregate(samples, now: now);
      expect(result.received, 11);
      expect(result.accepted, 10);
      expect(result.ready, isTrue);
      expect(result.meanCm, 30);
    });
  });
}
