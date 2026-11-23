import 'dart:async';
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/models/sensor_reading.dart';
import '../../core/analytics/history_gap_policy.dart';
import '../../core/models/sensor_definition.dart';
import '../../core/mqtt/mqtt_service.dart';
import '../../core/supabase/sensor_history_repository.dart';
import '../reservoir/reservoir_page.dart';

part 'widgets/sensor_detail_controls.dart';
part 'widgets/sensor_detail_chart.dart';
part 'widgets/sensor_detail_statistics.dart';

class SensorDetailPage extends StatefulWidget {
  const SensorDetailPage({
    super.key,
    required this.mqttService,
    required this.historyRepository,
    required this.sensor,
  });

  final MqttService mqttService;
  final SensorHistoryRepository historyRepository;
  final SensorDefinition sensor;

  @override
  State<SensorDetailPage> createState() => _SensorDetailPageState();
}

class _SensorDetailPageState extends State<SensorDetailPage> {
  Duration _period = const Duration(hours: 24);
  SensorHistorySnapshot _database = const SensorHistorySnapshot();
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  // Garante que uma resposta antiga não sobrescreva a janela escolhida.
  int _historyRequestId = 0;

  Future<void> _loadHistory() async {
    final requestId = ++_historyRequestId;
    final periodToLoad = _period;
    setState(() {
      _loading = true;
      _error = null;
      // Não reutilizar pontos de 1h como se fossem pontos de 24h ou 30d.
      _database = const SensorHistorySnapshot();
    });

    try {
      final snapshot = await widget.historyRepository
          .fetchHistory(sensor: widget.sensor, period: periodToLoad)
          .timeout(const Duration(seconds: 20));
      if (!mounted || requestId != _historyRequestId) {
        return;
      }
      setState(() => _database = snapshot);
    } on TimeoutException {
      if (!mounted || requestId != _historyRequestId) {
        return;
      }
      setState(
        () => _error =
            'A consulta ao Supabase demorou mais de 20 segundos. '
            'Confira a conexão e tente novamente.',
      );
    } catch (error) {
      if (!mounted || requestId != _historyRequestId) {
        return;
      }
      setState(
        () => _error = error.toString().replaceFirst('StateError: ', ''),
      );
    } finally {
      if (mounted && requestId == _historyRequestId) {
        setState(() => _loading = false);
      }
    }
  }

  List<SensorReading> _chartHistory() {
    // A linha histórica representa somente dados persistidos no Supabase.
    // O valor "agora" continua vindo do MQTT, mas pontos de 10 segundos não
    // são misturados com o histórico de 1 min / 5 min / 30 min / 2 h.
    return _database.readings;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.sensor.displayName),
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        actions: [
          if (widget.sensor.sensorType == 'distance')
            IconButton(
              tooltip: 'Volume do reservatório',
              icon: const Icon(Icons.water_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ReservoirPage(sensor: widget.sensor),
                ),
              ),
            ),
          IconButton(
            tooltip: 'Atualizar histórico',
            onPressed: _loading ? null : _loadHistory,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: widget.mqttService,
        builder: (context, _) {
          final history = _chartHistory();
          final current =
              widget.mqttService.valueFor(widget.sensor) ??
              (history.isEmpty ? null : history.last.value);
          final stats = _displayStats(history);

          return RefreshIndicator(
            onRefresh: _loadHistory,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [
                const Text(
                  'ANÁLISE DO SENSOR',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.6,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '${widget.sensor.roomName} · ${widget.sensor.deviceName}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      current == null
                          ? '--'
                          : widget.sensor.formatValue(current),
                      style: const TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Text(
                        widget.sensor.unit,
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                    const Spacer(),
                    _SourceBadge(
                      hasDatabaseData: _database.hasData,
                      loading: _loading,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _PeriodSelector(
                  value: _period,
                  enabled: !_loading,
                  onChanged: (value) {
                    setState(() => _period = value);
                    _loadHistory();
                  },
                ),
                const SizedBox(height: 18),
                Container(
                  height: 310,
                  padding: const EdgeInsets.fromLTRB(12, 20, 14, 12),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: _loading && history.isEmpty
                      ? const Center(child: CircularProgressIndicator())
                      : history.isEmpty
                      ? _EmptyChart(error: _error, onRetry: _loadHistory)
                      : _SensorLineChart(
                          sensor: widget.sensor,
                          readings: history,
                          period: _period,
                          bucketMinutes: _database.bucketMinutes,
                        ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  _HistoryError(message: _error!, onRetry: _loadHistory),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        label: 'Mínimo',
                        value: stats.min,
                        unit: widget.sensor.unit,
                        decimals: widget.sensor.decimals,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatCard(
                        label: 'Média',
                        value: stats.avg,
                        unit: widget.sensor.unit,
                        decimals: widget.sensor.decimals,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatCard(
                        label: 'Máximo',
                        value: stats.max,
                        unit: widget.sensor.unit,
                        decimals: widget.sensor.decimals,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _HistoryCoverage(
                  readings: history,
                  period: _period,
                  bucketMinutes: _database.bucketMinutes,
                ),
                const SizedBox(height: 10),
                _HistorySummary(
                  snapshot: _database,
                  period: _period,
                  displayedPoints: history.length,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  _Stats _displayStats(List<SensorReading> history) {
    if (_database.sampleCount > 0) {
      return _Stats(
        min: _database.minValue,
        avg: _database.avgValue,
        max: _database.maxValue,
      );
    }
    return _stats(history);
  }

  _Stats _stats(List<SensorReading> readings) {
    if (readings.isEmpty) {
      return const _Stats();
    }
    final values = readings.map((reading) => reading.value).toList();
    final min = values.reduce(math.min);
    final max = values.reduce(math.max);
    final avg = values.reduce((a, b) => a + b) / values.length;
    return _Stats(min: min, max: max, avg: avg);
  }
}
