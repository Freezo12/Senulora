part of '../admin_access_page.dart';

/// Instrucoes de ACL manual mantidas identicas a implementacao anterior.
class _AdminAclCard extends StatelessWidget {
  const _AdminAclCard({required this.action});

  final EmqxManualAction action;

  @override
  Widget build(BuildContext context) {
    final isRoleChange = action.action == 'role_change';
    final instruction = isRoleChange
        ? 'REVISAR ACLs MQTT (Subscribe / Publish)'
        : action.action == 'grant'
            ? 'ADICIONAR ALLOW Subscribe'
            : 'REMOVER ALLOW Subscribe';
    final topicsText = action.topics.join('\n');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.info_outline_rounded, color: AppColors.orange),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Etapa obrigatória no EMQX',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              isRoleChange
                  ? 'O papel foi alterado no Supabase. As permissões MQTT não '
                    'foram alteradas automaticamente; revise no EMQX os tópicos '
                    'de Subscribe e eventuais permissões de Publish.'
                  : 'A permissão no Supabase foi ${action.action == 'grant' ? 'concedida' : 'revogada'}. '
                    'Ainda falta atualizar manualmente a ACL do broker.',
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 8),
            Text(
              'Usuário MQTT: ${action.username.isEmpty ? '(sem credencial ativa)' : action.username}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 7),
            Text(
              instruction,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
            ),
            SelectableText(
              topicsText.isEmpty ? '(nenhum sensor ativo)' : topicsText,
              style: const TextStyle(fontSize: 12),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () =>
                    Clipboard.setData(ClipboardData(text: topicsText)),
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('Copiar tópicos'),
              ),
            ),
            if (isRoleChange)
              const Text(
                'Caso o usuário tenha sido rebaixado para Viewer, ele não pode '
                'manter privilégios MQTT indevidos. Verifique também eventuais '
                'restrições por sensor e sessões MQTT existentes.',
                style: TextStyle(fontSize: 12, color: AppColors.danger),
              ),
            if (action.action == 'revoke')
              const Text(
                'Desconecte a sessão MQTT existente para a revogação entrar em vigor imediatamente.',
                style: TextStyle(fontSize: 12, color: AppColors.danger),
              ),
          ],
        ),
      ),
    );
  }
}
