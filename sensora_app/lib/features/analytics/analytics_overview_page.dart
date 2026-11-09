import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/models/sensor_definition.dart';
import '../../core/mqtt/mqtt_service.dart';
import '../../core/supabase/sensor_history_repository.dart';
import 'sensor_detail_page.dart';

part 'widgets/analytics_card.dart';

class AnalyticsOverviewPage extends StatelessWidget {
  const AnalyticsOverviewPage({
    super.key,
    required this.mqttService,
    required this.historyRepository,
  });

  final MqttService mqttService;
  final SensorHistoryRepository historyRepository;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AnimatedBuilder(
        animation: mqttService,
        builder: (context, _) {
          final sensors = mqttService.sensors;

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            children: [
              const Text(
                'DESEMPENHO AMBIENTAL',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.6,
                ),
              ),
              const SizedBox(height: 12),
              Text('Análises', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
              const Text(
                'Cada sensor cadastrado ganha automaticamente sua própria análise histórica.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 24),
              if (sensors.isEmpty)
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Text(
                    'Nenhum sensor ativo está cadastrado nesta conta.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                )
              else
                for (var i = 0; i < sensors.length; i++) ...[
                  _AnalyticsCard(
                    sensor: sensors[i],
                    value: mqttService.valueFor(sensors[i]),
                    onTap: () => _open(context, sensors[i]),
                  ),
                  if (i != sensors.length - 1) const SizedBox(height: 12),
                ],
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.hub_outlined,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'v7.3: dispositivos e sensores vêm do cadastro no Supabase. '
                        'Adicionar um novo tipo de sensor não exige uma nova tela de gráfico.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.5,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _open(BuildContext context, SensorDefinition sensor) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SensorDetailPage(
          mqttService: mqttService,
          historyRepository: historyRepository,
          sensor: sensor,
        ),
      ),
    );
  }
}
