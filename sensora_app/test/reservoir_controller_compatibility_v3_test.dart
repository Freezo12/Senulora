import 'dart:async';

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

  List<DistanceSample> readings() => [
    for (var i = 0; i < 10; i++)
      DistanceSample(valueCm: 50, measuredAt: now.subtract(Duration(minutes: i))),
  ];

  test('Consulta manual notifica uma vez ao concluir e calcula media', () async {
    var changes = 0;
    var calls = 0;
    final controller = ReservoirReadingsController(
      deviceId: 'device-test',
      geometry: () => geometry,
      clock: () => now,
      loadDistances: (_) async {
        calls++;
        return readings();
      },
    );
    controller.addListener(() => changes++);
    expect(calls, 0);
    await controller.refresh();
    expect(calls, 1);
    expect(changes, 1);
    expect(controller.window?.ready, isTrue);
    controller.dispose();
  });

  test('Erro preserva a causa para diagnostico e permite tentar novamente', () async {
    var calls = 0;
    final controller = ReservoirReadingsController(
      deviceId: 'device-test',
      geometry: () => geometry,
      clock: () => now,
      loadDistances: (_) async {
        calls++;
        if (calls == 1) throw StateError('offline');
        return readings();
      },
    );
    await controller.refresh();
    expect(controller.window, isNull);
    expect(controller.error, contains('offline'));
    await controller.refresh();
    expect(controller.error, isNull);
    expect(controller.window?.ready, isTrue);
    controller.dispose();
  });

  test('Future concluido apos dispose nao notifica', () async {
    final completer = Completer<List<DistanceSample>>();
    final controller = ReservoirReadingsController(
      deviceId: 'device-test',
      geometry: () => geometry,
      clock: () => now,
      loadDistances: (_) => completer.future,
    );
    var changes = 0;
    controller.addListener(() => changes++);
    final pending = controller.refresh();
    expect(changes, 0);
    controller.dispose();
    completer.complete(readings());
    await pending;
    expect(changes, 0);
  });
}
