import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../models/reservoir_readings_preview.dart';

/// Prévia dos horários ANTES do botão de cálculo; não calcula volume.
class ReservoirReadingsPreviewCard extends StatelessWidget {
  const ReservoirReadingsPreviewCard({
    super.key,
    required this.preview,
    required this.loading,
    required this.error,
    required this.onRefresh,
  });

  final ReservoirReadingsPreview? preview;
  final bool loading;
  final String? error;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final l10n = MaterialLocalizations.of(context);
    String dateTimeLabel(DateTime at) {
      final local = at.toLocal();
      return '${l10n.formatShortDate(local)} às '
          '${l10n.formatTimeOfDay(TimeOfDay.fromDateTime(local), alwaysUse24HourFormat: true)}';
    }
    final ready = preview?.hasTenRecentReadings(DateTime.now()) ?? false;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'VERIFICAR LEITURAS ANTES DE CALCULAR',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Atualizar horários das leituras',
                onPressed: loading ? null : onRefresh,
                icon: loading
                    ? const SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_outlined),
              ),
            ],
          ),
          if (error != null) ...[
            const Text(
              'Não foi possível verificar as datas. Atualize para tentar novamente.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ] else if (preview == null) ...[
            const Text('Verificando as últimas leituras do Supabase...'),
          ] else ...[
            Text(
              'Leituras encontradas: ${preview!.count} de 10',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            if (preview!.oldestAt != null)
              Text('Mais antiga: ${dateTimeLabel(preview!.oldestAt!)}')
            else
              const Text('Nenhuma medição de distância armazenada.'),
            if (preview!.latestAt != null)
              Text('Mais recente: ${dateTimeLabel(preview!.latestAt!)}'),
            const SizedBox(height: 6),
            Text(
              ready
                  ? '10 leituras registradas nos últimos 30 minutos. '
                    'Os valores serão validados no cálculo.'
                  : 'Ainda não há 10 leituras recentes. Mantenha a ESP32 '
                    'ligada e transmitindo por cerca de 10 minutos; '
                    'depois toque em atualizar.',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 6),
            Text(
              'Conferido em: ${dateTimeLabel(preview!.checkedAt)}',
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
