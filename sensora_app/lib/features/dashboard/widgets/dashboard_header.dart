part of '../dashboard_page.dart';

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
              'Nenhum sensor ativo está cadastrado para esta conta. '
              'Use o processo de provisionamento da v7.3 e depois toque em '
              'Reconectar MQTT.',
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
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Reconexão MQTT solicitada.')),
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
      SensoraConnectionState.error => ('Erro', AppColors.danger),
      SensoraConnectionState.disconnected => (
        'Offline',
        AppColors.textSecondary,
      ),
    };

    final canReconnect =
        state == SensoraConnectionState.error ||
        state == SensoraConnectionState.disconnected;

    return Tooltip(
      message: canReconnect ? 'Toque para reconectar' : label,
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
