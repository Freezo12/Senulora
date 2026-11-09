part of '../sensor_detail_page.dart';

class _PeriodSelector extends StatelessWidget {
  const _PeriodSelector({
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final Duration value;
  final bool enabled;
  final ValueChanged<Duration> onChanged;

  static const periods = <(Duration, String)>[
    (Duration(hours: 1), '1h'),
    (Duration(hours: 6), '6h'),
    (Duration(hours: 24), '24h'),
    (Duration(days: 7), '7d'),
    (Duration(days: 30), '30d'),
  ];

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final period in periods)
          ChoiceChip(
            label: Text(period.$2),
            selected: value == period.$1,
            onSelected: enabled
                ? (selected) {
                    if (selected) {
                      onChanged(period.$1);
                    }
                  }
                : null,
          ),
      ],
    );
  }
}

class _SourceBadge extends StatelessWidget {
  const _SourceBadge({required this.hasDatabaseData, required this.loading});

  final bool hasDatabaseData;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final label = loading
        ? 'Carregando'
        : hasDatabaseData
        ? 'Supabase + MQTT'
        : 'MQTT';
    final color = hasDatabaseData ? AppColors.green : AppColors.primary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: 9,
        ),
      ),
    );
  }
}

class _EmptyChart extends StatelessWidget {
  const _EmptyChart({required this.error, required this.onRetry});

  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              error == null
                  ? Icons.query_stats_outlined
                  : Icons.cloud_off_outlined,
              color: AppColors.textSecondary,
              size: 30,
            ),
            const SizedBox(height: 10),
            Text(
              error == null
                  ? 'Ainda não há leituras persistidas neste período.'
                  : 'O histórico do Supabase ainda não está disponível.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: onRetry,
              child: const Text('Tentar novamente'),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryError extends StatelessWidget {
  const _HistoryError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4E8),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: AppColors.orange, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 11,
                height: 1.4,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Recarregar')),
        ],
      ),
    );
  }
}
