import 'package:flutter/material.dart';

import '../../../core/supabase/sensor_lifecycle_repository.dart';

import '../../../core/supabase/admin_operations_repository.dart';

/// Edita o cadastro existente; não recria dispositivo ou sensor.
/// A verificação de platform_admins é feita novamente pelas RPCs do servidor.
class DeviceConfigurationDialog extends StatefulWidget {
  const DeviceConfigurationDialog({
    super.key,
    required this.repository,
    required this.deviceId,
  });

  final AdminOperationsRepository repository;
  final String deviceId;

  @override
  State<DeviceConfigurationDialog> createState() =>
      _DeviceConfigurationDialogState();
}

class _SensorFieldGroup {
  _SensorFieldGroup(Map<String, dynamic> data)
      : id = data['id']?.toString() ?? '',
        sensorType = data['sensor_type']?.toString() ?? '',
        oldSuffix = data['topic_suffix']?.toString() ?? '',
        name = TextEditingController(text: data['display_name']?.toString() ?? ''),
        unit = TextEditingController(text: data['unit']?.toString() ?? ''),
        suffix = TextEditingController(text: data['topic_suffix']?.toString() ?? ''),
        key = TextEditingController(text: data['telemetry_key']?.toString() ?? '');

  final String id;
  final String sensorType;
  final String oldSuffix;
  final TextEditingController name;
  final TextEditingController unit;
  final TextEditingController suffix;
  final TextEditingController key;

  Map<String, dynamic> toMap() => {
    'id': id,
    'display_name': name.text.trim(),
    'unit': unit.text.trim(),
    'topic_suffix': suffix.text.trim(),
    'telemetry_key': key.text.trim(),
  };

  void dispose() {
    name.dispose();
    unit.dispose();
    suffix.dispose();
    key.dispose();
  }
}

class _DeviceConfigurationDialogState extends State<DeviceConfigurationDialog> {
  final _deviceName = TextEditingController();
  final _mqttPrefix = TextEditingController();
  List<_SensorFieldGroup> _sensors = [];
  Set<String>? _visibleSensorIds;
  String _oldPrefix = '';
  String? _error;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final config = await widget.repository.deviceConfiguration(widget.deviceId);
      final rawDevice = config['device'];
      if (rawDevice is! Map) throw StateError('Dispositivo não encontrado.');
      final device = Map<String, dynamic>.from(rawDevice);
      final rawSensors = config['sensors'];
      final sensors = <_SensorFieldGroup>[];
      if (rawSensors is List) {
        for (final raw in rawSensors) {
          if (raw is Map) {
            sensors.add(_SensorFieldGroup(Map<String, dynamic>.from(raw)));
          }
        }
      }
      // A configuracao antiga inclui todos os sensores. Ocultamos os
      // arquivados na interface, mas os mantemos no payload para preservar
      // a compatibilidade com a RPC de edicao existente.
      Set<String>? visibleSensorIds;
      try {
        final managed = await SensorLifecycleRepository().listManageable(
          widget.deviceId,
        );
        visibleSensorIds = managed.map((s) => s.id).toSet();
      } catch (_) {
        // Sem o novo SQL, mantemos a tela anterior inteiramente funcional.
      }
      if (!mounted) {
        for (final sensor in sensors) { sensor.dispose(); }
        return;
      }
      setState(() {
        _visibleSensorIds = visibleSensorIds;
        _deviceName.text = device['name']?.toString() ?? '';
        _oldPrefix = device['mqtt_prefix']?.toString() ?? '';
        _mqttPrefix.text = _oldPrefix;
        _sensors = sensors;
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = 'Não foi possível carregar a configuração. $error';
          _loading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _deviceName.dispose();
    _mqttPrefix.dispose();
    for (final sensor in _sensors) { sensor.dispose(); }
    super.dispose();
  }

  Widget _field(String title, TextEditingController controller) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(
      controller: controller,
      decoration: InputDecoration(
        labelText: title,
        isDense: true,
        border: const OutlineInputBorder(),
      ),
    ),
  );

  String? _validate() {
    final name = _deviceName.text.trim();
    final prefix = _mqttPrefix.text.trim();
    if (name.isEmpty || name.length > 120) {
      return 'Informe o nome da ESP32 (até 120 caracteres).';
    }
    if (prefix.length > 160 ||
        !RegExp(r'^[a-z0-9][a-z0-9_-]*(/[a-z0-9][a-z0-9_-]*)*$').hasMatch(prefix)) {
      return 'Prefixo inválido. Use letras minúsculas, números, - e /.';
    }
    final seenSuffixes = <String>{};
    final seenKeys = <String>{};
    for (final sensor in _sensors) {
      final display = sensor.name.text.trim();
      final unit = sensor.unit.text.trim();
      final suffix = sensor.suffix.text.trim();
      final key = sensor.key.text.trim();
      if (display.isEmpty || display.length > 120 || unit.length > 16 ||
          suffix.length > 80 || key.length > 80) {
        return 'Confira nome, unidade, sufixo e chave de ${sensor.sensorType}.';
      }
      if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(suffix)) {
        return 'Sufixo inválido para ${sensor.sensorType}.';
      }
      if (!RegExp(r'^[A-Za-z][A-Za-z0-9_]*$').hasMatch(key)) {
        return 'Chave JSON inválida para ${sensor.sensorType}.';
      }
      if (!seenSuffixes.add(suffix) || !seenKeys.add(key)) {
        return 'Cada sensor deve ter sufixo e chave JSON exclusivos nesta ESP32.';
      }
    }
    return null;
  }

  Future<void> _save() async {
    final validation = _validate();
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    final newPrefix = _mqttPrefix.text.trim();
    final topicChanged = newPrefix != _oldPrefix ||
        _sensors.any((s) => s.oldSuffix != s.suffix.text.trim());
    if (topicChanged) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Alterar tópicos MQTT?'),
          content: const Text(
            'O Senulora não altera automaticamente o firmware nem as ACLs '
            'do EMQX. Após salvar, atualize o tópico publicado pela ESP32, '
            'o ALLOW Publish e os ALLOW Subscribe dos usuários autorizados. '
            'Confira também o sistema de ingestão do histórico. '
            'Até essa migração, novas leituras podem parar de aparecer. '
            'Dispositivo, sensores e histórico existentes serão preservados.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Entendi, salvar'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() { _saving = true; _error = null; });
    try {
      final result = await widget.repository.updateDeviceConfiguration(
        deviceId: widget.deviceId,
        expectedPrefix: _oldPrefix,
        name: _deviceName.text,
        mqttPrefix: _mqttPrefix.text,
        sensors: _sensors.map((s) => s.toMap()).toList(),
      );
      if (mounted) Navigator.pop(context, result);
    } catch (error) {
      if (mounted) {
        setState(() => _error =
            'Falha ao salvar (nenhum cadastro deve ser recriado): $error');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Configurar ESP32 existente'),
      content: SizedBox(
        width: 500,
        child: _loading
            ? const SizedBox(
                height: 90,
                child: Center(child: CircularProgressIndicator()),
              )
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_error != null) ...[
                      Text(_error!, style: const TextStyle(color: Colors.red)),
                      const SizedBox(height: 12),
                    ],
                    if (_oldPrefix.isNotEmpty) ...[
                      _field('Nome do dispositivo', _deviceName),
                      _field('Prefixo MQTT', _mqttPrefix),
                      const Text(
                        'O ID, o ambiente, o manager, as permissões e o '
                        'histórico não serão alterados.',
                        style: TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 14),
                      const Text('Sensores já cadastrados',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 5),
                      for (final sensor in _sensors) ...[
                        if (_visibleSensorIds == null ||
                            _visibleSensorIds!.contains(sensor.id)) ...[
                        Text('Tipo: ${sensor.sensorType} (não alterável)',
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        _field('Nome visível', sensor.name),
                        _field('Unidade', sensor.unit),
                        _field('Sufixo MQTT', sensor.suffix),
                        _field('Chave JSON da telemetria', sensor.key),
                        const Divider(height: 22),
                        ],
                      ],
                      const Text(
                        'Para cadastrar outro tipo físico de medição na '
                        'mesma ESP32, use “Adicionar sensor”, fora desta janela.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving || _loading || _oldPrefix.isEmpty ? null : _save,
          child: Text(_saving ? 'Salvando...' : 'Salvar configuração'),
        ),
      ],
    );
  }
}
