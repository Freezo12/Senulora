import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme/app_colors.dart';
import 'manager_add_sensor_dialog.dart';
import 'manager_remove_sensor_dialog.dart';

class DeviceRolesPage extends StatefulWidget {
  const DeviceRolesPage({super.key, this.onCatalogChanged});

  final Future<void> Function()? onCatalogChanged;

  @override
  State<DeviceRolesPage> createState() => _DeviceRolesPageState();
}

class _DeviceRolesPageState extends State<DeviceRolesPage> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    _future = _fetch();
    if (mounted) setState(() {});
  }

  Future<void> _addSensor(Map<String, dynamic> row) async {
    final device = row['devices'];
    if (row['role'] != 'manager' || device is! Map) return;
    final id = device['id']?.toString();
    if (id == null || id.isEmpty) return;
    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ManagerAddSensorDialog(
        deviceId: id,
        deviceName: device['name']?.toString() ?? 'ESP32',
        mqttPrefix: device['mqtt_prefix']?.toString() ?? '',
      ),
    );
    if (changed != true || !mounted) return;
    try {
      await widget.onCatalogChanged?.call();
      if (mounted) _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sensor criado; falha ao atualizar cards: $error')),
        );
      }
    }
  }

  Future<void> _removeSensor(Map<String, dynamic> row) async {
    final device = row['devices'];
    if (row['role'] != 'manager' || device is! Map) return;
    final id = device['id']?.toString();
    if (id == null || id.isEmpty) return;
    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ManagerRemoveSensorDialog(
        deviceId: id,
        deviceName: device['name']?.toString() ?? 'ESP32',
      ),
    );
    if (changed != true || !mounted) return;
    try {
      await widget.onCatalogChanged?.call();
      if (mounted) _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(
            'Sensor removido; falha ao atualizar os cards: $error',
          )),
        );
      }
    }
  }

  Future<List<Map<String, dynamic>>> _fetch() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return [];
    final result = await client
        .from('device_access')
        .select('role, devices(id, name, mqtt_prefix, is_active)')
        .eq('user_id', user.id)
        .order('created_at');
    return result.map((item) => Map<String, dynamic>.from(item)).toList();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async {
          _refresh();
          await _future;
        },
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Meus dispositivos',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text(
              'As permissões são individuais por dispositivo.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 18),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  );
                }
                if (snapshot.hasError) {
                  return Text(
                    'Não foi possível carregar seus dispositivos: ${snapshot.error}',
                  );
                }
                final rows = snapshot.data ?? const [];
                if (rows.isEmpty) {
                  return const Text(
                    'Nenhuma ESP32 foi compartilhada com esta conta.',
                  );
                }
                return Column(
                  children: [
                    for (final row in rows)
                      Card(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ListTile(
                              leading: const Icon(Icons.sensors_outlined),
                              title: Text(
                                (row['devices'] as Map?)?['name']?.toString() ??
                                    'Dispositivo',
                              ),
                              subtitle: Text(
                                '${(row['devices'] as Map?)?['mqtt_prefix']?.toString() ?? ''}'
                                '\n${(row['devices'] as Map?)?['is_active'] == true ? 'Ativo' : 'Inativo — sem cards de leitura'}',
                              ),
                              isThreeLine: true,
                              trailing: Chip(
                                label: Text(
                                  row['role'] == 'manager' ? 'Manager' : 'Viewer',
                                ),
                              ),
                            ),
                            if (row['role'] == 'manager')
                              Wrap(
                                alignment: WrapAlignment.end,
                                spacing: 4,
                                children: [
                                  TextButton.icon(
                                    onPressed: () => _addSensor(row),
                                    icon: const Icon(Icons.add_circle_outline),
                                    label: const Text('Adicionar sensor'),
                                  ),
                                  TextButton.icon(
                                    onPressed: () => _removeSensor(row),
                                    icon: const Icon(Icons.delete_outline),
                                    label: const Text('Remover sensor'),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            const Text(
              'Manager: pode adicionar e remover sensores da própria ESP32; não pode cadastrar '
              'outra placa nem conceder acessos globais. Viewer: visualização '
              'dos sensores liberados pelo administrador. As ACLs do EMQX '
              'continuam configuradas separadamente.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
