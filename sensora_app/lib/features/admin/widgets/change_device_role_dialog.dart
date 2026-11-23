import 'package:flutter/material.dart';

/// A seleção altera APENAS o papel no dispositivo atual.
/// As ACLs de EMQX continuam sendo administradas separadamente.
class ChangeDeviceRoleDialog extends StatefulWidget {
  const ChangeDeviceRoleDialog({
    super.key,
    required this.userLabel,
    required this.deviceName,
    required this.currentRole,
  });

  final String userLabel;
  final String deviceName;
  final String currentRole;

  @override
  State<ChangeDeviceRoleDialog> createState() => _ChangeDeviceRoleDialogState();
}

class _ChangeDeviceRoleDialogState extends State<ChangeDeviceRoleDialog> {
  late String _selectedRole;

  @override
  void initState() {
    super.initState();
    _selectedRole = widget.currentRole;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Alterar papel no dispositivo'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.userLabel,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text('ESP32: ${widget.deviceName}'),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _selectedRole,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Novo papel'),
              items: const [
                DropdownMenuItem(value: 'manager', child: Text('Manager')),
                DropdownMenuItem(value: 'viewer', child: Text('Viewer')),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() => _selectedRole = value);
                }
              },
            ),
            const SizedBox(height: 14),
            Text(
              _selectedRole == 'manager'
                  ? 'O usuário poderá gerenciar sensores desta ESP32. '
                    'O papel de administrador global não será alterado.'
                  : 'O usuário ficará somente com visualização. '
                    'Sem restrição individual, poderá ver todos os sensores '
                    'desta ESP32; você poderá limitá-los pelo ícone de olho.',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 10),
            const Text(
              'Depois de salvar, revise manualmente as ACLs desse usuário no '
              'EMQX. O Supabase não modifica automaticamente o broker.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _selectedRole == widget.currentRole
              ? null
              : () => Navigator.pop(context, _selectedRole),
          child: const Text('Salvar alteração'),
        ),
      ],
    );
  }
}
