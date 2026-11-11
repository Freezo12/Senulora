import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/reservoir/reservoir_math.dart';
import 'package:sensora/features/reservoir/controllers/reservoir_readings_controller.dart';

void main() {
  final now = DateTime.utc(2026, 11, 11, 13);
  List<DistanceSample> samples() => List.generate(
        10,
        (i) => DistanceSample(
          valueCm: 30,
          measuredAt: now.subtract(Duration(seconds: i)),
        ),
      );

  test('consulta calcula a janela de 10 leituras e notifica', () async {
    var updates = 0;
    final controller = ReservoirReadingsController(
      deviceId: 'device-1',
      loadDistances: (id) async {
        expect(id, 'device-1');
        return samples();
      },
      geometry: () => null,
      clock: () => now,
    )..addListener(() => updates++);
    await controller.refresh();
    expect(controller.window?.ready, isTrue);
    expect(controller.window?.meanCm, 30);
    expect(controller.error, isNull);
    expect(updates, 1);
    controller.dispose();
  });

  test('consultas simultaneas nao duplicam requisicoes', () async {
    final pending = Completer<List<DistanceSample>>();
    var calls = 0;
    final controller = ReservoirReadingsController(
      deviceId: 'device-1',
      loadDistances: (_) {
        calls++;
        return pending.future;
      },
      geometry: () => null,
      clock: () => now,
    );
    final first = controller.refresh();
    await controller.refresh();
    expect(calls, 1);
    pending.complete(samples());
    await first;
    expect(controller.window?.ready, isTrue);
    controller.dispose();
  });

  test('falha limpa leitura e atualizacao posterior recupera', () async {
    var calls = 0;
    final controller = ReservoirReadingsController(
      deviceId: 'device-1',
      loadDistances: (_) async {
        if (calls++ == 1) throw StateError('offline');
        return samples();
      },
      geometry: () => null,
      clock: () => now,
    );
    await controller.refresh();
    expect(controller.window?.ready, isTrue);
    await controller.refresh();
    expect(controller.window, isNull);
    expect(controller.error, contains('offline'));
    await controller.refresh();
    expect(controller.window?.ready, isTrue);
    expect(controller.error, isNull);
    controller.dispose();
  });

  test('resposta pendente apos dispose nao atualiza a tela', () async {
    final pending = Completer<List<DistanceSample>>();
    var updates = 0;
    final controller = ReservoirReadingsController(
      deviceId: 'device-1',
      loadDistances: (_) => pending.future,
      geometry: () => null,
      clock: () => now,
    )..addListener(() => updates++);
    final request = controller.refresh();
    controller.dispose();
    pending.complete(samples());
    await request;
    expect(updates, 0);
  });
}
