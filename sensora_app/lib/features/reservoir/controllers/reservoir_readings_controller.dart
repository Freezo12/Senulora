import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/reservoir/reservoir_math.dart';

typedef ReservoirDistanceLoader = Future<List<DistanceSample>> Function(
  String deviceId,
);

/// Calcula o nível sob demanda, sem iniciar polling na tela do reservatório.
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
  // Conservado para compatibilidade com testes/integrações anteriores.
  final Duration pollingInterval;
  final DateTime Function() _clock;

  DistanceWindow? _window;
  String? _error;
  Timer? _timer;
  bool _polling = false;
  bool _disposed = false;
  bool _hasRequested = false;
  int _generation = 0;

  DistanceWindow? get window => _window;
  String? get error => _error;
  bool get isLoading => _polling;
  bool get hasRequested => _hasRequested;

  static DateTime _utcNow() => DateTime.now().toUtc();

  /// API legada: a ReservoirPage não chama start(), portanto não há polling.
  void start() {
    if (_disposed || _timer != null) return;
    _timer = Timer.periodic(pollingInterval, (_) => refresh());
  }

  /// Descarta resultado antigo quando as dimensões do reservatório mudam.
  void clear() {
    if (_disposed) return;
    _generation++;
    _window = null;
    _error = null;
    _hasRequested = false;
    notifyListeners();
  }

  /// Executado pelo botão de cálculo. Uma única consulta por toque.
  Future<void> refresh() async {
    if (_disposed || _polling) return;
    final generation = ++_generation;
    final currentGeometry = geometry();
    _polling = true;
    _hasRequested = true;
    _window = null;
    _error = null;
    // Os testes e consumidores legados esperam UMA notificacao por consulta.
    // A nova tela atualiza o estado de carregamento por setState no botao.
    try {
      final readings = await loadDistances(deviceId);
      if (_disposed || generation != _generation) return;
      _window = DistanceAverager.aggregateLatest(
        readings,
        now: _clock(),
        geometry: currentGeometry,
      );
    } catch (error) {
      if (_disposed || generation != _generation) return;
      _window = null;
      // Preserva a causa tecnica para diagnostico e testes anteriores.
      // A pagina converte esse erro em mensagem amigavel para o usuario.
      _error = 'Não foi possível atualizar as medições: $error';
    } finally {
      _polling = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
