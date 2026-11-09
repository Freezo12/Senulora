part of '../sensor_detail_page.dart';

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.unit,
    required this.decimals,
  });

  final String label;
  final double? value;
  final String unit;
  final int decimals;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value == null ? '--' : '${value!.toStringAsFixed(decimals)} $unit',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryCoverage extends StatelessWidget {
  const _HistoryCoverage({
    required this.readings,
    required this.period,
    required this.bucketMinutes,
  });

  final List<SensorReading> readings;
  final Duration period;
  final int bucketMinutes;

  @override
  Widget build(BuildContext context) {
    if (readings.isEmpty) {
      return const SizedBox.shrink();
    }

    final now = DateTime.now();
    final windowStart = now.subtract(period);
    final bucketMs = bucketMinutes * Duration.millisecondsPerMinute;
    final totalBuckets = (period.inMilliseconds / bucketMs).ceil();
    final occupiedBuckets = <int>{
      for (final reading in readings)
        if (!reading.timestamp.isBefore(windowStart) &&
            !reading.timestamp.isAfter(now))
          (reading.timestamp.difference(windowStart).inMilliseconds ~/
              bucketMs),
    };
    final count = occupiedBuckets.length.clamp(0, totalBuckets);
    final fraction = totalBuckets == 0 ? 0.0 : count / totalBuckets;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.history_rounded,
                size: 16,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'Cobertura real: $count de $totalBuckets intervalos',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Text(
                '${(fraction * 100).round()}%',
                style: const TextStyle(
                  fontSize: 10,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              minHeight: 5,
              value: fraction,
              backgroundColor: AppColors.border.withValues(alpha: 0.45),
              color: AppColors.primary,
            ),
          ),
          if (fraction < 0.995) ...[
            const SizedBox(height: 7),
            const Text(
              'Períodos sem leituras aparecem como lacunas, inclusive entre '
              'duas medições existentes. Não há valores estimados.',
              style: TextStyle(
                fontSize: 10,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HistorySummary extends StatelessWidget {
  const _HistorySummary({
    required this.snapshot,
    required this.period,
    required this.displayedPoints,
  });

  final SensorHistorySnapshot snapshot;
  final Duration period;
  final int displayedPoints;

  @override
  Widget build(BuildContext context) {
    if (snapshot.sampleCount == 0) {
      return const Text(
        'O valor atual vem do MQTT. Assim que houver histórico no Supabase, os dados persistidos aparecem aqui.',
        style: TextStyle(
          fontSize: 11,
          color: AppColors.textSecondary,
          height: 1.45,
        ),
      );
    }

    final bucket = snapshot.bucketMinutes == 1
        ? '1 minuto'
        : '${snapshot.bucketMinutes} minutos';

    return Text(
      '${snapshot.sampleCount} leitura(s) persistida(s) no período. '
      'O gráfico agrupa o histórico em médias de $bucket para exibir '
      '$displayedPoints ponto(s) com boa performance. Mínimo, média e máximo '
      'são calculados sobre todas as leituras do período.',
      style: const TextStyle(
        fontSize: 11,
        color: AppColors.textSecondary,
        height: 1.45,
      ),
    );
  }
}

class _Stats {
  const _Stats({this.min, this.max, this.avg});

  final double? min;
  final double? max;
  final double? avg;
}
