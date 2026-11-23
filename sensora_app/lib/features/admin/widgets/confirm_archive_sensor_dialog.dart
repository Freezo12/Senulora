import 'package:flutter/material.dart';

/// Confirmacao destrutiva sem apagar linhas de sensor_readings.
class ConfirmArchiveSensorDialog extends StatefulWidget {
  const ConfirmArchiveSensorDialog({
    super.key,
    required this.sensorName,
    required this.sensorType,
    required this.deviceName,
  });

  final String sensorName;
  final String sensorType;
  final String deviceName;

  @override
  State<ConfirmArchiveSensorDialog> createState() =>
      _ConfirmArchiveSensorDialogState();
}

class _ConfirmArchiveSensorDialogState
    extends State<ConfirmArchiveSensorDialog> {
  bool _confirmed = false;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Remover sensor do Senulora?'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Sensor: ${widget.sensorName} (${widget.sensorType})'),
          Text('Dispositivo: ${widget.deviceName}'),
          const SizedBox(height: 12),
          const Text(
            'O sensor sera arquivado e deixara de aparecer na Visao Geral, '
            'nas Analises e na lista de sensores ativos. As medicoes antigas '
            'permanecerao armazenadas no Supabase. Esta acao NAO altera o '
            'firmware, a publicacao MQTT nem as ACLs do EMQX.',
          ),
          const SizedBox(height: 10),
          const Text(
            'Para evitar misturar historicos, o tipo, sufixo e chave JSON '
            'deste cadastro continuarao reservados. Nao sera possivel '
            'recadastra-los como um sensor novo nesta ESP32.',
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _confirmed,
            onChanged: (v) => setState(() => _confirmed = v ?? false),
            title: const Text('Entendi e vou revisar o EMQX manualmente.'),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: _confirmed ? () => Navigator.pop(context, true) : null,
        child: const Text('Remover sensor'),
      ),
    ],
  );
}
