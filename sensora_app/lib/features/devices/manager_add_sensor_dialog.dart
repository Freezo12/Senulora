import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Apenas managers do dispositivo (ou admins globais) passam na RPC.
class ManagerAddSensorDialog extends StatefulWidget {
  const ManagerAddSensorDialog({
    super.key,
    required this.deviceId,
    required this.deviceName,
    required this.mqttPrefix,
  });

  final String deviceId;
  final String deviceName;
  final String mqttPrefix;

  @override
  State<ManagerAddSensorDialog> createState() => _ManagerAddSensorDialogState();
}

class _ManagerAddSensorDialogState extends State<ManagerAddSensorDialog> {
  final _type = TextEditingController();
  final _name = TextEditingController();
  final _unit = TextEditingController();
  final _suffix = TextEditingController(text: 'telemetria');
  final _key = TextEditingController();
  bool _ack = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _type.dispose(); _name.dispose(); _unit.dispose();
    _suffix.dispose(); _key.dispose();
    super.dispose();
  }

  Widget _field(String title, TextEditingController controller) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: controller,
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            isDense: true,
            labelText: title,
          ),
        ),
      );

  Future<void> _save() async {
    if (!_ack) return;
    final type = _type.text.trim();
    final suffix = _suffix.text.trim();
    final key = _key.text.trim();
    if (!RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(type) ||
        _name.text.trim().isEmpty ||
        !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(suffix) ||
        !RegExp(r'^[a-zA-Z][a-zA-Z0-9_]*$').hasMatch(key)) {
      setState(() => _error = 'Confira tipo, nome, sufixo e chave JSON.');
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      await Supabase.instance.client.rpc(
        'senulora_manager_add_sensor',
        params: {
          'p_device_id': widget.deviceId,
          'p_sensor_type': type,
          'p_display_name': _name.text.trim(),
          'p_unit': _unit.text.trim(),
          'p_topic_suffix': suffix,
          'p_telemetry_key': key,
          'p_ack_external_config': true,
        },
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => _error = 'Sensor não cadastrado: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Adicionar sensor à minha ESP32'),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.deviceName),
            const SizedBox(height: 5),
            Text('Prefixo: ${widget.mqttPrefix}',
                style: const TextStyle(fontSize: 12)),
            const SizedBox(height: 14),
            _field('Tipo (ex.: soil_moisture)', _type),
            _field('Nome visível do sensor', _name),
            _field('Unidade (ex.: %, °C, cm)', _unit),
            _field('Sufixo MQTT (ex.: telemetria)', _suffix),
            _field('Chave no JSON (ex.: soil_moisture)', _key),
            const Text('Um novo sensor é uma nova medição na mesma ESP32. '
                'Não cria uma nova placa nem configura automaticamente seu '
                'firmware, o broker ou o histórico.',
                style: TextStyle(fontSize: 12)),
            CheckboxListTile(
              value: _ack,
              contentPadding: EdgeInsets.zero,
              onChanged: _busy ? null : (v) => setState(() => _ack = v ?? false),
              title: const Text('Entendi que preciso ajustar firmware e ACLs do EMQX'),
            ),
            if (_error != null) Text(_error!,
                style: const TextStyle(color: Colors.red)),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Cancelar')),
      FilledButton(onPressed: _busy || !_ack ? null : _save,
          child: const Text('Cadastrar sensor')),
    ],
  );
}
