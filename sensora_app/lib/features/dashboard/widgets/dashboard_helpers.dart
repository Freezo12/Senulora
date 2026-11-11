part of '../dashboard_page.dart';

class _ConnectionError extends StatelessWidget {
  const _ConnectionError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFEEEE),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: AppColors.danger, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 11, color: AppColors.danger),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Tentar novamente')),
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
