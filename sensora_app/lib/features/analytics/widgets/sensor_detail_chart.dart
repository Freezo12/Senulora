part of '../sensor_detail_page.dart';

class _SensorLineChart extends StatelessWidget {
  const _SensorLineChart({
    required this.sensor,
    required this.readings,
    required this.period,
    required this.bucketMinutes,
  });

  final SensorDefinition sensor;
  final List<SensorReading> readings;
  final Duration period;
  final int bucketMinutes;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final windowStart = now.subtract(period);
    final periodMinutes =
        period.inMilliseconds / Duration.millisecondsPerMinute;

    final visibleReadings =
        readings
            .where(
              (reading) =>
                  !reading.timestamp.isBefore(windowStart) &&
                  !reading.timestamp.isAfter(now),
            )
            .toList(growable: false)
          ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    if (visibleReadings.isEmpty) {
      return const Center(
        child: Text(
          'Ainda não há dados persistidos nesta janela.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
        ),
      );
    }

    final values = visibleReadings.map((item) => item.value).toList();
    final rawMin = values.reduce(math.min);
    final rawMax = values.reduce(math.max);
    final spread = (rawMax - rawMin).abs();
    final padding = spread < 0.5 ? 0.5 : spread * 0.12;

    final provisionalMin = rawMin - padding;
    final provisionalMax = rawMax + padding;
    final yInterval = _niceYInterval(provisionalMax - provisionalMin);
    final minY = (provisionalMin / yInterval).floor() * yInterval;
    var maxY = (provisionalMax / yInterval).ceil() * yInterval;
    if (maxY <= minY) {
      maxY = minY + yInterval * 4;
    }

    // Cada trecho contínuo é uma série separada: nenhum FlSpot.nullSpot.
    // Isso evita problemas de interpolação/NaN do fl_chart com gaps.
    final segments = splitHistorySegments<SensorReading>(
      visibleReadings,
      timestampOf: (reading) => reading.timestamp,
      bucketMinutes: bucketMinutes,
    );
    final lineBars = <LineChartBarData>[];
    final isolatedSpots = <FlSpot>[];
    for (final segment in segments) {
      final segmentSpots = <FlSpot>[
        for (final reading in segment)
          FlSpot(
            reading.timestamp.difference(windowStart).inMilliseconds /
                Duration.millisecondsPerMinute,
            reading.value,
          ),
      ];
      if (segmentSpots.length == 1) {
        isolatedSpots.add(segmentSpots.single);
        continue;
      }
      lineBars.add(
        LineChartBarData(
          spots: segmentSpots,
          isCurved: false,
          color: sensor.color,
          barWidth: 2.4,
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(
            show: true,
            color: sensor.color.withValues(alpha: 0.07),
          ),
        ),
      );
    }
    // Pontos isolados são desenhados juntos como marcadores; a linha é
    // praticamente invisível e o preenchimento fica desativado.
    if (isolatedSpots.isNotEmpty) {
      lineBars.add(
        LineChartBarData(
          spots: isolatedSpots,
          isCurved: false,
          color: sensor.color,
          barWidth: 0.01,
          dotData: const FlDotData(show: true),
          belowBarData: BarAreaData(show: false),
        ),
      );
    }

    final xInterval = _xIntervalMinutes(period);

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: periodMinutes,
        minY: minY,
        maxY: maxY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: true,
          horizontalInterval: yInterval,
          verticalInterval: xInterval,
          getDrawingHorizontalLine: (_) =>
              const FlLine(color: AppColors.border, strokeWidth: 1),
          getDrawingVerticalLine: (_) => FlLine(
            color: AppColors.border.withValues(alpha: 0.55),
            strokeWidth: 1,
            dashArray: period >= const Duration(days: 7) ? [4, 4] : null,
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 42,
              interval: yInterval,
              getTitlesWidget: (value, meta) => Text(
                _formatY(value, yInterval),
                style: const TextStyle(
                  fontSize: 9,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              interval: xInterval,
              getTitlesWidget: (value, meta) {
                if (value < -0.01 || value > periodMinutes + 0.01) {
                  return const SizedBox.shrink();
                }

                final time = windowStart.add(
                  Duration(
                    milliseconds: (value * Duration.millisecondsPerMinute)
                        .round(),
                  ),
                );

                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _axisLabel(time, period),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 8.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (touchedSpots) => touchedSpots.map((spot) {
              final time = windowStart.add(
                Duration(
                  milliseconds: (spot.x * Duration.millisecondsPerMinute)
                      .round(),
                ),
              );
              return LineTooltipItem(
                '${sensor.formatValue(spot.y)} ${sensor.unit}\n${_tooltipTime(time)}',
                TextStyle(
                  color: sensor.color,
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                ),
              );
            }).toList(),
          ),
        ),
        lineBarsData: lineBars,
      ),
      key: ValueKey('${sensor.id}-${period.inMinutes}'),
      duration: Duration.zero,
    );
  }

  double _xIntervalMinutes(Duration value) {
    if (value <= const Duration(hours: 1)) {
      return 15;
    }
    if (value <= const Duration(hours: 6)) {
      return 60;
    }
    if (value <= const Duration(hours: 24)) {
      return 240;
    }
    if (value <= const Duration(days: 7)) {
      return 1440;
    }
    return 7200; // 5 dias
  }

  double _niceYInterval(double range) {
    if (!range.isFinite || range <= 0) {
      return 0.5;
    }

    final rough = range / 4;
    final power = math
        .pow(10, (math.log(rough) / math.ln10).floor())
        .toDouble();
    final normalized = rough / power;

    final nice = normalized <= 1
        ? 1.0
        : normalized <= 2
        ? 2.0
        : normalized <= 2.5
        ? 2.5
        : normalized <= 5
        ? 5.0
        : 10.0;

    return nice * power;
  }

  String _formatY(double value, double interval) {
    if (interval < 0.1) {
      return value.toStringAsFixed(2).replaceAll('.', ',');
    }
    if (interval < 1) {
      return value.toStringAsFixed(1).replaceAll('.', ',');
    }
    return value.toStringAsFixed(0);
  }

  String _axisLabel(DateTime time, Duration selectedPeriod) {
    if (selectedPeriod >= const Duration(days: 7)) {
      final day = time.day.toString().padLeft(2, '0');
      final month = time.month.toString().padLeft(2, '0');
      return '$day/$month';
    }

    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  String _tooltipTime(DateTime time) {
    final day = time.day.toString().padLeft(2, '0');
    final month = time.month.toString().padLeft(2, '0');
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$day/$month $hour:$minute';
  }
}
