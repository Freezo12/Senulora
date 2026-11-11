import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/reservoir/reservoir_math.dart';

typedef ReservoirDistanceLoader = Future<List<DistanceSample>> Function(
  String deviceId,
);

/// Coordena consulta periodica e media sem depender da tela ou do Supabase.
class ReservoirReadingsController extends ChangeNotifier {
  ReservoirReadingsController({
    required this.deviceId,
    required this.loadDistances,
    required this.geometry,
    DateTime Function()? clock,
    this.pollingInterval = const Duration(seconds: 3),
  }) : _clock = clock ?? _utcNow;

  final String deviceId;
  final ReservoirDistanceLoader loadDistances;
  final ReservoirGeometry? Function() geometry;
  final Duration pollingInterval;
  final DateTime Function() _clock;

  DistanceWindow? _window;
  String? _error;
  Timer? _timer;
  bool _polling = false;
  bool _disposed = false;

  DistanceWindow? get window => _window;
  String? get error => _error;

  static DateTime _utcNow() => DateTime.now().toUtc();

  /// A primeira consulta continua sendo iniciada pela pagina.
  void start() {
    if (_disposed || _timer != null) return;
    _timer = Timer.periodic(pollingInterval, (_) => refresh());
  }

  Future<void> refresh() async {
    if (_disposed || _polling) return;
    _polling = true;
    try {
      final readings = await loadDistances(deviceId);
      if (_disposed) return;
      _window = DistanceAverager.aggregate(
        readings,
        now: _clock(),
        geometry: geometry(),
      );
      _error = null;
      notifyListeners();
    } catch (e) {
      if (_disposed) return;
      _window = null;
      _error = 'Não foi possível atualizar as medições: $e';
      notifyListeners();
    } finally {
      _polling = false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
