import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/app_colors.dart';
import '../../core/supabase/platform_access_repository.dart';
import 'widgets/admin_operations_panel.dart';
import 'widgets/change_device_role_dialog.dart';
import 'widgets/admin_transfer_card.dart';
import 'widgets/sensor_visibility_dialog.dart';

part 'widgets/admin_acl_card.dart';

/// Administração global: UI apenas. A autorização real fica na Edge Function.
class AdminAccessPage extends StatefulWidget {
  const AdminAccessPage({
    super.key,
    required this.repository,
    this.onCatalogChanged,
  });
  final PlatformAccessRepository repository;
  final Future<void> Function()? onCatalogChanged;

  @override
  State<AdminAccessPage> createState() => _AdminAccessPageState();
}

class _AdminAccessPageState extends State<AdminAccessPage> {
  final _searchController = TextEditingController();
  List<AdminDevice> _devices = const [];
  List<AdminAccess> _access = const [];
  List<AdminUser> _results = const [];
  AdminDevice? _selectedDevice;
  EmqxManualAction? _manualAction;
  String _role = 'viewer';
  String? _error;
  bool _busy = false;
  bool _adminTransferred = false;

  @override
  void initState() {
    super.initState();
    _loadDevices();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() work) async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await work();
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  /// A alteração no banco também atualiza MQTT e cards da sessão ativa.
  Future<void> _refreshAfterCatalogChange() async {
    await _loadDevices();
    await widget.onCatalogChanged?.call();
  }

  Future<void> _loadDevices() => _run(() async {
    final devices = await widget.repository.devices();
    if (!mounted) {
      return;
    }
    setState(() {
      _devices = devices;
      // Reassocia o mesmo ID ao objeto recém-buscado. Assim, nome/prefixo
      // editados são refletidos no seletor sem perder a seleção atual.
      final selectedId = _selectedDevice?.id;
      _selectedDevice = devices.isEmpty
          ? null
          : devices.firstWhere(
              (d) => d.id == selectedId,
              orElse: () => devices.first,
            );
    });
    if (_selectedDevice != null) {
      final access = await widget.repository.accessFor(_selectedDevice!.id);
      if (mounted) {
        setState(() => _access = access);
      }
    }
  });

  Future<void> _configureViewerSensors(AdminUser user) async {
    final device = _selectedDevice;
    if (device == null || _busy) return;
    final updated = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => SensorVisibilityDialog(
        deviceId: device.id,
        userId: user.id,
        userLabel: user.email.isEmpty ? user.id : user.email,
      ),
    );
    if (updated == true && mounted) {
      await widget.onCatalogChanged?.call();
    }
  }

  Future<void> _selectDevice(AdminDevice device) => _run(() async {
    final access = await widget.repository.accessFor(device.id);
    if (!mounted) {
      return;
    }
    setState(() {
      _selectedDevice = device;
      _access = access;
      _results = const [];
      _manualAction = null;
    });
  });

  Future<void> _search() => _run(() async {
    final term = _searchController.text.trim();
    if (term.length < 2) {
      if (mounted) {
        setState(
          () => _error =
              'Digite ao menos 2 caracteres do e-mail ou usuário EMQX.',
        );
      }
      return;
    }
    final users = await widget.repository.findCredentialedUsers(term);
    if (mounted) {
      setState(() => _results = users);
    }
  });

  Future<void> _changeExistingRole(AdminAccess entry) async {
    final device = _selectedDevice;
    if (device == null || _busy) {
      return;
    }

    final newRole = await showDialog<String>(
      context: context,
      builder: (dialogContext) => ChangeDeviceRoleDialog(
        userLabel: entry.user.email.isEmpty ? entry.user.id : entry.user.email,
        deviceName: device.name,
        currentRole: entry.role,
      ),
    );
    if (!mounted || newRole == null || newRole == entry.role) {
      return;
    }

    await _run(() async {
      final review = await widget.repository.changeExistingRole(
        deviceId: device.id,
        access: entry,
        newRole: newRole,
      );
      final refreshedAccess = await widget.repository.accessFor(device.id);
      if (mounted) {
        setState(() {
          _access = refreshedAccess;
          _manualAction = review;
        });
      }
      // Recarrega catálogos e assinaturas relevantes, sem supor que a
      // atualização das ACLs do broker foi automática.
      await widget.onCatalogChanged?.call();
    });
  }

  Future<void> _updateAccess(String action, AdminUser user) async {
    final device = _selectedDevice;
    if (device == null) {
      return;
    }
    if (action == 'revoke') {
      final confirmed =
          await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Revogar acesso?'),
              content: Text(
                'Remover o acesso de ${user.email} ao dispositivo ${device.name}? '
                'Você também precisará remover a ACL correspondente no EMQX.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Revogar'),
                ),
              ],
            ),
          ) ??
          false;
      if (!confirmed || !mounted) {
        return;
      }
    }
    await _run(() async {
      final update = await widget.repository.changeAccess(
        action: action,
        deviceId: device.id,
        userId: user.id,
        role: _role,
      );
      final access = await widget.repository.accessFor(device.id);
      if (mounted) {
        setState(() {
          _access = access;
          _manualAction = update;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_adminTransferred) {
      return const SafeArea(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Administração global transferida com sucesso. '
              'Sua conta deixou de ser administradora global. '
              'Saia do aplicativo e entre com a conta do novo administrador.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    final device = _selectedDevice;
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Administração', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 7),
          const Text(
            'Controle global de acesso a dispositivos. A ACL de tempo real no EMQX continua manual.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 18),
          AdminTransferCard(
            onTransfer: (email, confirmation) =>
                widget.repository.transferGlobalAdmin(
                  targetEmail: email,
                  confirmation: confirmation,
                ),
            onTransferred: () {
              if (mounted) {
                setState(() => _adminTransferred = true);
              }
            },
          ),
          const SizedBox(height: 12),
          AdminOperationsPanel(
            selectedDeviceId: device?.id,
            selectedDeviceName: device?.name,
            onCatalogChanged: _refreshAfterCatalogChange,
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  key: ValueKey<String?>(device?.id),
                  initialValue: device?.id,
                  isExpanded: true,
                  selectedItemBuilder: (context) => _devices
                      .map(
                        (d) => Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            d.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  decoration: const InputDecoration(labelText: 'Dispositivo'),
                  items: _devices
                      .map(
                        (d) => DropdownMenuItem(
                          value: d.id,
                          child: Text(
                            '${d.name} · ${d.prefix}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: _busy
                      ? null
                      : (id) {
                          for (final d in _devices) {
                            if (d.id == id) {
                              _selectDevice(d);
                              break;
                            }
                          }
                        },
                ),
              ),
              IconButton(
                onPressed: _busy ? null : _loadDevices,
                tooltip: 'Atualizar',
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_busy) const LinearProgressIndicator(),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: AppColors.danger)),
          ],
          if (device != null) ...[
            const SizedBox(height: 18),
            Text(
              'Acessos atuais',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (_access.isEmpty)
              const Text('Nenhum usuário autorizado para este dispositivo.'),
            for (final entry in _access)
              Card(
                child: ListTile(
                  title: Text(
                    entry.user.email.isEmpty ? entry.user.id : entry.user.email,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${entry.user.mqttUsername} · ${entry.role}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (entry.role == 'viewer')
                        IconButton(
                          tooltip: 'Escolher sensores visíveis deste viewer',
                          icon: const Icon(Icons.visibility_outlined),
                          onPressed: _busy
                              ? null : () => _configureViewerSensors(entry.user),
                        ),
                      PopupMenuButton<String>(
                        tooltip: 'Ações deste acesso',
                        enabled: !_busy,
                        onSelected: (action) {
                          if (action == 'role') {
                            _changeExistingRole(entry);
                          } else if (action == 'revoke') {
                            _updateAccess('revoke', entry.user);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'role',
                            child: Text('Alterar Manager / Viewer'),
                          ),
                          PopupMenuItem(
                            value: 'revoke',
                            child: Text('Revogar acesso'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 20),
            Text(
              'Conceder acesso',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            const Text(
              'Busque pelo e-mail da conta ou username MQTT já credenciado no EMQX.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) {
                if (!_busy) _search();
              },
              decoration: InputDecoration(
                hintText: 'E-mail ou usuário EMQX',
                suffixIcon: IconButton(
                  onPressed: _busy ? null : _search,
                  tooltip: 'Pesquisar',
                  icon: const Icon(Icons.search_rounded),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'Papel no dispositivo: ',
                  style: TextStyle(fontSize: 12),
                ),
                DropdownButton<String>(
                  value: _role,
                  items: const [
                    DropdownMenuItem(value: 'viewer', child: Text('Viewer')),
                    DropdownMenuItem(value: 'manager', child: Text('Manager')),
                  ],
                  onChanged: _busy
                      ? null
                      : (value) {
                          if (value != null) setState(() => _role = value);
                        },
                ),
              ],
            ),
            if (_results.isEmpty)
              const Text(
                'Nenhum resultado selecionado. Busque uma conta para conceder acesso.',
                style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
              ),
            for (final user in _results)
              Card(
                child: ListTile(
                  title: Text(user.email, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(user.mqttUsername, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: TextButton(
                    onPressed: _busy
                        ? null
                        : () => _updateAccess('grant', user),
                    child: const Text('Permitir'),
                  ),
                ),
              ),
            if (_manualAction != null) ...[
              const SizedBox(height: 15),
              _AdminAclCard(action: _manualAction!),
            ],
          ] else if (!_busy) ...[
            const SizedBox(height: 18),
            const Text(
              'Não há dispositivos cadastrados ou a lista não pôde ser carregada.',
            ),
          ],
        ],
      ),
    );
  }
}
