import 'dart:math' as math;

import 'reservoir_geometry.dart';

export 'reservoir_geometry.dart';

class DistanceSample {
  const DistanceSample({required this.valueCm, required this.measuredAt});
  final double valueCm;
  final DateTime measuredAt;
}

class DistanceWindow {
  const DistanceWindow({
    required this.received,
    required this.accepted,
    required this.meanCm,
    required this.latestAt,
    this.oldestAt,
  });
  final int received;
  final int accepted;
  final double? meanCm;
  final DateTime? latestAt;
  /// Mais antiga entre as ate 10 leituras consultadas, mesmo se alguma
  /// for descartada da media por valor invalido ou discrepante.
  final DateTime? oldestAt;

  bool get ready => meanCm != null;
}

class DistanceAverager {
  static const minSamples = 10;
  static const window = Duration(seconds: 15); // Modo legado, sem uso na tela.
  static const minAcceptedSamples = 8;

  static DistanceWindow aggregate(
    List<DistanceSample> samples, {
    required DateTime now,
    ReservoirGeometry? geometry,
  }) {
    final start = now.subtract(window);
    final valid = samples.where((sample) {
      final d = sample.valueCm;
      if (!d.isFinite || d <= 0) return false;
      if (sample.measuredAt.isBefore(start) || sample.measuredAt.isAfter(now)) {
        return false;
      }
      if (geometry != null && geometry.isValid) {
        // 5 cm de tolerancia para reflexoes e imprecisoes na montagem.
        final minD = geometry.sensorToBottomCm - geometry.heightCm - 5;
        final maxD = geometry.sensorToBottomCm + 5;
        if (d < math.max(0.0, minD) || d > maxD) return false;
      }
      return true;
    }).toList();
    if (valid.length < minSamples) {
      return DistanceWindow(
        received: valid.length,
        accepted: valid.length,
        meanCm: null,
        latestAt: valid.isEmpty ? null : valid.last.measuredAt,
      );
    }
    final sorted = valid.map((s) => s.valueCm).toList()..sort();
    final median = _median(sorted);
    final deviations = sorted.map((x) => (x - median).abs()).toList()..sort();
    final mad = _median(deviations);
    // MAD robusto, com piso de 2 cm para nao rejeitar pequenas oscilacoes.
    final threshold = math.max(2.0, 3.5 * 1.4826 * mad);
    final accepted = valid
        .where((sample) => (sample.valueCm - median).abs() <= threshold)
        .toList();
    return DistanceWindow(
      received: valid.length,
      accepted: accepted.length,
      meanCm: accepted.length < minSamples
          ? null
          : accepted.map((s) => s.valueCm).reduce((a, b) => a + b) /
                accepted.length,
      latestAt: valid.isEmpty
          ? null
          : valid
                .map((s) => s.measuredAt)
                .reduce((a, b) => a.isAfter(b) ? a : b),
    );
  }

  /// Novo modo sob demanda: usa até as 10 últimas leituras salvas no banco,
  /// sem janela de 15 segundos. Mantemos aggregate() para compatibilidade
  /// com testes/integrações anteriores; a tela chama somente aggregateLatest().
  static DistanceWindow aggregateLatest(
    List<DistanceSample> samples, {
    required DateTime now,
    ReservoirGeometry? geometry,
  }) {
    final consulted = samples.take(minSamples).toList();
    DateTime? oldestAt;
    for (final sample in consulted) {
      if (oldestAt == null || sample.measuredAt.isBefore(oldestAt)) {
        oldestAt = sample.measuredAt;
      }
    }
    final valid = consulted.where((sample) {
      final d = sample.valueCm;
      if (!d.isFinite || d <= 0) return false;
      // Ignora leituras com horário muito à frente do relógio atual.
      if (sample.measuredAt.isAfter(now.add(const Duration(minutes: 5)))) {
        return false;
      }
      if (geometry != null && geometry.isValid) {
        final minD = geometry.sensorToBottomCm - geometry.heightCm - 5;
        final maxD = geometry.sensorToBottomCm + 5;
        if (d < math.max(0.0, minD) || d > maxD) return false;
      }
      return true;
    }).toList();

    DateTime? latestAt;
    for (final sample in valid) {
      if (latestAt == null || sample.measuredAt.isAfter(latestAt)) {
        latestAt = sample.measuredAt;
      }
    }
    if (valid.length < minSamples) {
      return DistanceWindow(
        received: valid.length,
        accepted: valid.length,
        meanCm: null,
        latestAt: latestAt,
        oldestAt: oldestAt,
      );
    }

    final sorted = valid.map((s) => s.valueCm).toList()..sort();
    final median = _median(sorted);
    final deviations = sorted.map((x) => (x - median).abs()).toList()..sort();
    final mad = _median(deviations);
    final threshold = math.max(2.0, 3.5 * 1.4826 * mad);
    final accepted = valid
        .where((sample) => (sample.valueCm - median).abs() <= threshold)
        .toList();
    return DistanceWindow(
      received: valid.length,
      accepted: accepted.length,
      meanCm: accepted.length < minAcceptedSamples
          ? null
          : accepted.map((s) => s.valueCm).reduce((a, b) => a + b) /
                accepted.length,
      latestAt: latestAt,
      oldestAt: oldestAt,
    );
  }

  static double _median(List<double> sorted) {
    final i = sorted.length ~/ 2;
    if (sorted.length.isOdd) return sorted[i];
    return (sorted[i - 1] + sorted[i]) / 2;
  }
}
