import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/reservoir/reservoir_math.dart';

/// UI de resumo do reservatorio extraida sem alterar a arvore visual.
class ReservoirSummaryCard extends StatelessWidget {
  const ReservoirSummaryCard({
    super.key,
    required this.estimate,
    required this.data,
  });

  final ReservoirEstimate? estimate;
  final DistanceWindow? data;

  @override
  Widget build(BuildContext context) {
    final currentEstimate = estimate;
    final count = data?.accepted ?? 0;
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
          if (currentEstimate == null) ...[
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
            Text('Amostras usadas: $count de ${data!.received} válidas'),
          ],
        ],
      ),
    );
  }

}
