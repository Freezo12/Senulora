import 'package:flutter/material.dart';

/// Transferencia GLOBAL: nao altera papeis de device_access, MQTT ou sensores.
/// A autorizacao definitiva e feita pela RPC no PostgreSQL.
class AdminTransferCard extends StatefulWidget {
  const AdminTransferCard({
    super.key,
    required this.onTransfer,
    required this.onTransferred,
  });

  final Future<void> Function(String email, String confirmation) onTransfer;
  final VoidCallback onTransferred;

  @override
  State<AdminTransferCard> createState() => _AdminTransferCardState();
}

class _AdminTransferCardState extends State<AdminTransferCard> {
  final _emailController = TextEditingController();
  final _confirmationController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _confirmationController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final email = _emailController.text.trim();
    final confirmation = _confirmationController.text.trim();
    final approved = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Confirmar transferência global?'),
            content: Text(
              'A administração GLOBAL será transferida para $email. '
              'Sua conta perderá imediatamente o acesso ao painel Admin. '
              'Isso NÃO altera os papéis Manager/Viewer nem apaga dispositivos. '
              'Confirme apenas se a outra pessoa já consegue entrar no Senulora.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Transferir administração'),
              ),
            ],
          ),
        ) ??
        false;
    if (!mounted || !approved) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onTransfer(email, confirmation);
      if (!mounted) {
        return;
      }
      widget.onTransferred();
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Transferência não concluída: $error');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.admin_panel_settings_outlined),
        title: const Text('Transferir administração global'),
        subtitle: const Text('Somente para transferência definitiva do cargo.'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
        children: [
          const Text(
            'A conta de destino precisa existir e ter o e-mail confirmado. '
            'Esta operação retira o cargo de administrador da conta atual; '
            'não altera as credenciais MQTT nem os acessos a ESP32.',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 12),
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _emailController,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                    labelText: 'E-mail do novo administrador',
                  ),
                  keyboardType: TextInputType.emailAddress,
                  validator: (text) {
                    final value = text?.trim() ?? '';
                    if (!value.contains('@') || !value.split('@').last.contains('.')) {
                      return 'Informe um e-mail válido.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _confirmationController,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                    labelText: 'Digite TRANSFERIR ADMIN para confirmar',
                  ),
                  validator: (text) => text?.trim() == 'TRANSFERIR ADMIN'
                      ? null
                      : 'Digite TRANSFERIR ADMIN exatamente.',
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _busy ? null : _submit,
                  icon: const Icon(Icons.swap_horiz),
                  label: const Text('Iniciar transferência'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
