part of '../dashboard_page.dart';

/// Exibido somente depois de a conta autenticar no EMQX sem sensores liberados.
/// Ser "Online" nao concede acesso a nenhum topico alem dos autorizados.
class _ReadyNoSensorsCard extends StatelessWidget {
  const _ReadyNoSensorsCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.blueSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.blue.withValues(alpha: 0.20)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: AppColors.blue),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sua conta está pronta!',
                  style: TextStyle(
                    color: AppColors.blue,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 7),
                Text(
                  'Você ainda não possui sensores disponíveis. '
                  'Solicite ao administrador acesso a um dispositivo '
                  'para começar a acompanhar suas medições.',
                  style: TextStyle(
                    color: AppColors.blue,
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptySensorsCard extends StatelessWidget {
  const _EmptySensorsCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.sensors_off_outlined, color: AppColors.textSecondary),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Nenhum sensor ativo está disponível para esta conta. '
              'Solicite ao administrador acesso a um dispositivo e, '
              'se necessário, as credenciais MQTT.',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _ProfileAction { account, reconnect, logout }

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.mqttService,
    required this.userEmail,
    required this.onLogout,
    required this.onDeleteAccount,
  });

  final MqttService mqttService;
  final String userEmail;
  final Future<void> Function() onLogout;
  final Future<void> Function() onDeleteAccount;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: AppColors.textPrimary,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.sensors, color: Colors.white, size: 20),
        ),
        const SizedBox(width: 10),
        const Text(
          'Senulora',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        const Spacer(),
        _ConnectionChip(mqttService: mqttService),
        const SizedBox(width: 8),
        PopupMenuButton<_ProfileAction>(
          tooltip: 'Conta',
          position: PopupMenuPosition.under,
          onSelected: (action) async {
            switch (action) {
              case _ProfileAction.account:
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AccountPage(
                      userEmail: userEmail,
                      onDeleteAccount: onDeleteAccount,
                    ),
                  ),
                );
                break;
              case _ProfileAction.reconnect:
                await mqttService.reconnect();
                if (!context.mounted) {
                  return;
                }
                final message = switch (mqttService.connectionState) {
                  SensoraConnectionState.connected =>
                    'Conexão MQTT restabelecida.',
                  SensoraConnectionState.configurationPending =>
                    'As credenciais MQTT ainda não estão configuradas.',
                  SensoraConnectionState.configurationReview =>
                    'A configuração MQTT desta conta precisa ser verificada.',
                  SensoraConnectionState.error =>
                    'A conexão MQTT ainda não está disponível.',
                  _ => 'Verificação da conexão MQTT concluída.',
                };
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(message)),
                );
                break;
              case _ProfileAction.logout:
                final shouldLogout = await _confirmLogout(context);
                if (shouldLogout) {
                  await onLogout();
                }
                break;
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem<_ProfileAction>(
              enabled: false,
              child: SizedBox(
                width: 210,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _displayNameFromEmail(userEmail),
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      userEmail,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const PopupMenuDivider(),
            const PopupMenuItem<_ProfileAction>(
              value: _ProfileAction.account,
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.person_outline_rounded),
                title: Text('Minha conta'),
              ),
            ),
            const PopupMenuItem<_ProfileAction>(
              value: _ProfileAction.reconnect,
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.refresh_rounded),
                title: Text('Reconectar MQTT'),
              ),
            ),
            const PopupMenuItem<_ProfileAction>(
              value: _ProfileAction.logout,
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.logout_rounded),
                title: Text('Sair'),
              ),
            ),
          ],
          child: CircleAvatar(
            radius: 18,
            backgroundColor: AppColors.primarySoft,
            child: Text(
              _initialsFromEmail(userEmail),
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
                fontSize: 11,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ConnectionChip extends StatelessWidget {
  const _ConnectionChip({required this.mqttService});

  final MqttService mqttService;

  @override
  Widget build(BuildContext context) {
    final state = mqttService.connectionState;
    final (label, color) = switch (state) {
      SensoraConnectionState.connected => ('Online', AppColors.green),
      SensoraConnectionState.connecting => ('Conectando', AppColors.orange),
      SensoraConnectionState.configurationPending => (
        'Pendente',
        AppColors.primary,
      ),
      SensoraConnectionState.configurationReview => (
        'Verificar',
        AppColors.primary,
      ),
      // Sem sensores, nao classificar como erro definitivo de permissao:
      // a causa pode ser uma verificacao de configuracao incompleta.
      SensoraConnectionState.error => mqttService.sensors.isEmpty
          ? ('Verificar', AppColors.primary)
          : ('Erro', AppColors.danger),
      SensoraConnectionState.disconnected => (
        'Offline',
        AppColors.textSecondary,
      ),
    };

    final canReconnect =
        state == SensoraConnectionState.error ||
        state == SensoraConnectionState.configurationPending ||
        state == SensoraConnectionState.configurationReview ||
        state == SensoraConnectionState.disconnected;

    return Tooltip(
      message: state == SensoraConnectionState.configurationPending
          ? 'Credenciais MQTT pendentes. Toque para verificar novamente.'
          : state == SensoraConnectionState.configurationReview
          ? 'Configuração MQTT precisa de revisão. Toque para tentar novamente.'
          : canReconnect
          ? 'Toque para reconectar'
          : label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: canReconnect ? mqttService.reconnect : null,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (canReconnect) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.refresh_rounded, size: 12, color: color),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
