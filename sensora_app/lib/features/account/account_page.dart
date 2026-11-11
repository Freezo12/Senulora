import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/config/environment_config.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({
    super.key,
    required this.userEmail,
    required this.onDeleteAccount,
  });

  final String userEmail;
  final Future<void> Function() onDeleteAccount;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  bool _deleting = false;

  @override
  Widget build(BuildContext context) {
    final env = SensoraEnvironmentConfig.isProduction ? 'Produção' : 'Dev';

    return Scaffold(
      appBar: AppBar(title: const Text('Minha conta')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Conta Senulora',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
                ),
                const SizedBox(height: 12),
                Text(
                  widget.userEmail,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 8),
                Text(
                  'Ambiente: $env',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          const Text(
            'ZONA DE RISCO',
            style: TextStyle(
              color: AppColors.danger,
              fontSize: 10,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF4F4),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFFFD4D4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Excluir minha conta',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.danger,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'A exclusão remove sua conta, seus acessos aos dispositivos '
                  'e sua credencial MQTT. Ambientes, dispositivos, sensores e '
                  'histórico permanecem armazenados no Senulora.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.danger,
                  ),
                  onPressed: _deleting ? null : _confirmDelete,
                  icon: _deleting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.delete_outline_rounded),
                  label: Text(_deleting ? 'Excluindo...' : 'Excluir conta'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete() async {
    // O diálogo mantém seu próprio valor; não cria um TextEditingController
    // que possa ser descartado enquanto a animação de saída ainda está ativa.
    var confirmation = '';

    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Excluir conta permanentemente?'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Essa ação não pode ser desfeita. Digite EXCLUIR para confirmar.',
                ),
                const SizedBox(height: 14),
                TextField(
                  onChanged: (value) => confirmation = value,
                  autofocus: true,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(hintText: 'EXCLUIR'),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.danger,
                ),
                onPressed: () => Navigator.of(
                  dialogContext,
                ).pop(confirmation.trim().toUpperCase() == 'EXCLUIR'),
                child: const Text('Excluir definitivamente'),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirmed || !mounted) {
      return;
    }

    setState(() => _deleting = true);
    try {
      await widget.onDeleteAccount();
      if (!mounted) {
        return;
      }
      // A rota é substituída pelo controlador de autenticação no app.dart.
      // Não faça um segundo popUntil aqui.
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _deleting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível excluir a conta: $error')),
      );
    }
  }
}
