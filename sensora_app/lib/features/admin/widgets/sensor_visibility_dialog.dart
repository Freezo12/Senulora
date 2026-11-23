import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/sensor_lifecycle_repository.dart';

/// A seleção visual de sensores de um viewer é independente das ACLs EMQX.
/// A RPC valida platform_admins no servidor.
class SensorVisibilityDialog extends StatefulWidget {
  const SensorVisibilityDialog({
    super.key,
    required this.deviceId,
    required this.userId,
    required this.userLabel,
  });

  final String deviceId;
  final String userId;
  final String userLabel;

  @override
  State<SensorVisibilityDialog> createState() => _SensorVisibilityDialogState();
}

class _SensorVisibilityDialogState extends State<SensorVisibilityDialog> {
  bool _busy = true;
  bool _restricted = false;
  String? _error;
  List<Map<String, dynamic>> _sensors = [];
  final Set<String> _selected = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final raw = await Supabase.instance.client.rpc(
        'senulora_admin_sensor_scope',
        params: {
          'p_device_id': widget.deviceId,
          'p_user_id': widget.userId,
        },
      );
      if (raw is! Map) throw StateError('Resposta inválida do Supabase.');
      var sensors = (raw['sensors'] as List? ?? []).whereType<Map>()
          .map((v) => Map<String, dynamic>.from(v)).toList();
      try {
        final manageable = await SensorLifecycleRepository().listManageable(
          widget.deviceId,
        );
        final visibleIds = manageable.map((s) => s.id).toSet();
        sensors = sensors
            .where((sensor) => visibleIds.contains(sensor['id']?.toString()))
            .toList();
      } catch (_) {
        // Sem a RPC da etapa 4, preservar o comportamento anterior.
      }
      if (!mounted) return;
      setState(() {
        _sensors = sensors;
        _restricted = raw['restricted'] == true;
        _selected.addAll((raw['allowed_sensor_ids'] as List? ?? [])
            .map((id) => id.toString()));
        _busy = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = 'Falha ao consultar sensores: $error';
          _busy = false;
        });
      }
    }
  }

  Future<void> _save() async {
    setState(() { _busy = true; _error = null; });
    try {
      await Supabase.instance.client.rpc(
        'senulora_admin_set_sensor_scope',
        params: {
          'p_device_id': widget.deviceId,
          'p_user_id': widget.userId,
          'p_restricted': _restricted,
          'p_sensor_ids': _restricted ? _selected.toList() : <String>[],
        },
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _error = 'Falha ao salvar: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Sensores visíveis para viewer'),
    content: SizedBox(
      width: 450,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.userLabel),
            const SizedBox(height: 8),
            const Text('Esta seleção controla quais cards o aplicativo exibe. '
                'Ela não muda as ACLs do EMQX nem as permissões históricas '
                'no Supabase.', style: TextStyle(fontSize: 12)),
            if (_busy) const LinearProgressIndicator(),
            if (_error != null) Text(_error!,
                style: const TextStyle(color: Colors.red)),
            SwitchListTile(
              title: const Text('Limitar a sensores selecionados'),
              subtitle: const Text('Desligado: todos os sensores deste dispositivo'),
              value: _restricted,
              onChanged: _busy ? null : (v) => setState(() => _restricted = v),
            ),
            for (final sensor in _sensors)
              CheckboxListTile(
                title: Text(sensor['display_name']?.toString() ?? 'Sensor'),
                subtitle: Text(sensor['topic_suffix']?.toString() ?? ''),
                value: _selected.contains(sensor['id']?.toString()),
                onChanged: _busy || !_restricted ? null : (v) {
                  final id = sensor['id']?.toString() ?? '';
                  setState(() {
                    if (v == true) { _selected.add(id); }
                    else { _selected.remove(id); }
                  });
                },
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(onPressed: _busy ? null : () => Navigator.pop(context),
        child: const Text('Cancelar')),
      FilledButton(onPressed: _busy ? null : _save,
        child: const Text('Salvar visibilidade')),
    ],
  );
}
