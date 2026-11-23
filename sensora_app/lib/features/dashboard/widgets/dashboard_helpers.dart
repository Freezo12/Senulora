part of '../dashboard_page.dart';

class _ConnectionError extends StatelessWidget {
  const _ConnectionError({
    required this.message,
    required this.onRetry,
    required this.headline,
    this.informative = false,
  });

  final String message;
  final String headline;
  final VoidCallback onRetry;
  final bool informative;

  @override
  Widget build(BuildContext context) {
    final color = informative ? AppColors.primary : AppColors.danger;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: informative ? AppColors.primarySoft : const Color(0xFFFFEEEE),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                informative ? Icons.info_outline : Icons.error_outline,
                color: color,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  headline,
                  style: TextStyle(
                    color: color,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(message, style: TextStyle(fontSize: 12, color: color)),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: onRetry,
              child: Text(informative ? 'Verificar novamente' : 'Tentar novamente'),
            ),
          ),
        ],
      ),
    );
  }
}

String _updatedLabel(DateTime? time) {
  if (time == null) {
    return 'Aguardando dados';
  }
  final seconds = DateTime.now().difference(time).inSeconds;
  if (seconds < 10) {
    return 'Atualizado agora';
  }
  if (seconds < 60) {
    return 'Há $seconds s';
  }
  final minutes = seconds ~/ 60;
  return 'Há $minutes min';
}

Future<bool> _confirmLogout(BuildContext context) async {
  return await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Sair da Senulora?'),
          content: const Text(
            'A conexão MQTT será encerrada e sua sessão do Supabase será finalizada. O histórico dos sensores não será apagado.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Sair'),
            ),
          ],
        ),
      ) ??
      false;
}

String _displayNameFromEmail(String email) {
  final localPart = email.split('@').first.trim();
  if (localPart.isEmpty) {
    return 'Usuário';
  }

  final firstPart = localPart.split(RegExp(r'[._-]+')).first;
  if (firstPart.isEmpty) {
    return 'Usuário';
  }

  return '${firstPart[0].toUpperCase()}${firstPart.substring(1).toLowerCase()}';
}

String _initialsFromEmail(String email) {
  final name = _displayNameFromEmail(email);
  if (name == 'Usuário') {
    return 'US';
  }
  return name.length == 1 ? name : name.substring(0, 2).toUpperCase();
}

String _greetingForNow() {
  final hour = DateTime.now().hour;
  if (hour < 12) {
    return 'Bom dia';
  }
  if (hour < 18) {
    return 'Boa tarde';
  }
  return 'Boa noite';
}
