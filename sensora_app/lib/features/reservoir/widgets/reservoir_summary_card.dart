import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/reservoir/reservoir_math.dart';

/// Exibe o resultado da última consulta manual, sem fazer requisições.
class ReservoirSummaryCard extends StatelessWidget {
  const ReservoirSummaryCard({
    super.key,
    required this.estimate,
    required this.data,
    this.hasRequested,
    this.loading = false,
  });

  final ReservoirEstimate? estimate;
  final DistanceWindow? data;

  /// null preserva o contrato anterior do componente (compatibilidade com
  /// telas/testes existentes). Na nova ReservoirPage, false significa
  /// "ainda nao solicitou", e true significa "consulta ja solicitada".
  final bool? hasRequested;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final currentEstimate = estimate;
    final legacyMode = hasRequested == null;
    final count = data?.accepted ?? 0;
    final latestAt = data?.latestAt?.toLocal();
    final oldestAt = data?.oldestAt?.toLocal();
    final stale = latestAt != null &&
        DateTime.now().difference(latestAt) > const Duration(minutes: 30);
    final oldestStale = oldestAt != null &&
        DateTime.now().difference(oldestAt) > const Duration(minutes: 30);
    final l10n = MaterialLocalizations.of(context);
    String? timestampLabel(DateTime? at) => at == null
        ? null
        : '${l10n.formatShortDate(at)} às '
              '${l10n.formatTimeOfDay(TimeOfDay.fromDateTime(at), alwaysUse24HourFormat: true)}';
    final timeLabel = timestampLabel(latestAt);
    final oldestTimeLabel = timestampLabel(oldestAt);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ÁGUA NO RESERVATÓRIO',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 11,
              color: AppColors.primary,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 12),
          if (loading) ...[
            const Text('Consultando as 10 últimas leituras...'),
          ] else if (hasRequested == false) ...[
            const Text(
              'Pronto para calcular',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            const Text(
              'Toque em “Calcular nível do reservatório” para usar '
              'as 10 últimas medições salvas no Supabase.',
            ),
          ] else if (currentEstimate == null) ...[
            if (legacyMode) ...[
              // Contrato de exibição legado mantido para os componentes/testes
              // existentes. A nova tela usa hasRequested explicitamente.
              const Text(
                'Aguardando medições suficientes',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Text(
                '$count de ${DistanceAverager.minSamples} amostras válidas '
                'na janela de 15 segundos.',
              ),
              const SizedBox(height: 8),
              const Text(
                'Se a ESP32 publicar menos de 10 vezes em 15 segundos, '
                'não será possível calcular uma média confiável.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ] else ...[
              const Text(
                'Medições insuficientes',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Text(
                'Foram encontradas $count de ${DistanceAverager.minSamples} '
                'leituras válidas necessárias. Aguarde novas medições '
                'registradas no histórico e tente novamente.',
              ),
            ],
          ] else ...[
            Text(
              '${currentEstimate.volumeLiters.toStringAsFixed(1)} L',
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
            ),
            Text('${currentEstimate.percent.toStringAsFixed(1)}% da capacidade'),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: currentEstimate.percent / 100,
              minHeight: 10,
            ),
            const SizedBox(height: 12),
            Text(
              'Capacidade estimada: ${currentEstimate.capacityLiters.toStringAsFixed(1)} L',
            ),
            Text(
              'Altura da água: ${currentEstimate.waterHeightCm.toStringAsFixed(1)} cm',
            ),
            Text(
              'Distância média: ${currentEstimate.distanceCm.toStringAsFixed(1)} cm',
            ),
            if (legacyMode)
              Text('Amostras usadas: $count de ${data!.received} válidas')
            else
              Text(
                'Amostras na média: $count de ${data!.received} leituras válidas',
              ),
          ],
          if (hasRequested == true && !loading &&
              (timeLabel != null || oldestTimeLabel != null)) ...[
            const SizedBox(height: 12),
            if (timeLabel != null)
              Text(
                'Última medição registrada: $timeLabel',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            if (oldestTimeLabel != null) ...[
              const SizedBox(height: 4),
              Text(
                'Leitura mais antiga consultada: $oldestTimeLabel',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ],
            if (stale) ...[
              const SizedBox(height: 8),
              const Text(
                'Atenção: as últimas leituras são antigas. '
                'O resultado é uma estimativa histórica, não o nível atual.',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ] else if (oldestStale) ...[
              const SizedBox(height: 8),
              const Text(
                'Atenção: a média inclui medições com mais de 30 minutos. '
                'Mantenha a ESP32 transmitindo e calcule novamente para '
                'obter uma estimativa mais atual.',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
