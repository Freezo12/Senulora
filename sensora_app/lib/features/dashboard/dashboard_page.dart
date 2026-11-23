import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/models/sensor_definition.dart';
import '../../core/mqtt/mqtt_service.dart';
import '../../core/supabase/sensor_history_repository.dart';
import 'mqtt_dashboard_notice.dart';
import '../account/account_page.dart';
import '../analytics/sensor_detail_page.dart';

part 'widgets/dashboard_header.dart';
part 'widgets/sensor_card.dart';
part 'widgets/dashboard_helpers.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({
    super.key,
    required this.mqttService,
    required this.historyRepository,
    required this.userEmail,
    required this.onLogout,
    required this.onDeleteAccount,
  });

  final MqttService mqttService;
  final SensorHistoryRepository historyRepository;
  final String userEmail;
  final Future<void> Function() onLogout;
  final Future<void> Function() onDeleteAccount;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AnimatedBuilder(
        animation: mqttService,
        builder: (context, _) {
          final sensors = mqttService.sensors;
          final notice = dashboardMqttNotice(
            state: mqttService.connectionState,
            hasSensors: sensors.isNotEmpty,
          );
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _TopBar(
                        mqttService: mqttService,
                        userEmail: userEmail,
                        onLogout: onLogout,
                        onDeleteAccount: onDeleteAccount,
                      ),
                      const SizedBox(height: 34),
                      const Text(
                        'VISÃO GERAL',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 10,
                          letterSpacing: 1.6,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '${_greetingForNow()}, ${_displayNameFromEmail(userEmail)}.',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Veja o que está acontecendo nos seus espaços.',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                      if (isMqttIssueNotice(notice)) ...[
                        const SizedBox(height: 16),
                        _ConnectionError(
                          message: mqttService.errorMessage ??
                              'Não foi possível verificar a conexão MQTT.',
                          onRetry: mqttService.reconnect,
                          // Sem sensores, a orientação é informativa (roxa),
                          // sem declarar que um erro 400 prova falta de acesso.
                          informative: isMqttInformativeNotice(notice),
                          headline: switch (notice) {
                            DashboardMqttNotice.setupPending =>
                              'Conexão MQTT pendente',
                            DashboardMqttNotice.setupReview ||
                            DashboardMqttNotice.connectionToReview =>
                              'Acesso MQTT a verificar',
                            _ => 'Conexão MQTT indisponível',
                          },
                        ),
                      ],
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
              if (notice == DashboardMqttNotice.readyWithoutSensors)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: _ReadyNoSensorsCard(),
                  ),
                )
              else if (sensors.isEmpty && !isMqttIssueNotice(notice))
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: _EmptySensorsCard(),
                  ),
                )
              else if (sensors.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  sliver: SliverGrid(
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final sensor = sensors[index];
                      return SensorCard(
                        sensor: sensor,
                        value: mqttService.valueFor(sensor),
                        updatedAt: mqttService.updatedAtFor(sensor),
                        onTap: () => _openDetail(context, sensor),
                      );
                    }, childCount: sensors.length),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 0.90,
                        ),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          );
        },
      ),
    );
  }

  void _openDetail(BuildContext context, SensorDefinition sensor) {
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
