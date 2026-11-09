import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme/app_colors.dart';

class DeviceRolesPage extends StatefulWidget {
  const DeviceRolesPage({super.key});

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

  Future<List<Map<String, dynamic>>> _fetch() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return [];
    final result = await client
        .from('device_access')
        .select('role, devices(name, mqtt_prefix, is_active)')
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
                        child: ListTile(
                          leading: const Icon(Icons.sensors_outlined),
                          title: Text(
                            (row['devices'] as Map?)?['name']?.toString() ??
                                'Dispositivo',
                          ),
                          subtitle: Text(
                            (row['devices'] as Map?)?['mqtt_prefix']
                                    ?.toString() ??
                                '',
                          ),
                          trailing: Chip(
                            label: Text(
                              row['role'] == 'manager' ? 'Manager' : 'Viewer',
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            const Text(
              'Manager: pode administrar sensores por meio do processo administrativo. '
              'Viewer: somente visualização. Nenhum desses papéis dá acesso global à plataforma.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
