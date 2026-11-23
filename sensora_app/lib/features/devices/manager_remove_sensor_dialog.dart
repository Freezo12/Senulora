import 'package:flutter/material.dart';

import '../../core/supabase/sensor_lifecycle_repository.dart';
import '../admin/widgets/confirm_archive_sensor_dialog.dart';

/// Managers podem arquivar sensores apenas das suas proprias ESP32.
/// O servidor revalida o device_access (nao confia no papel da interface).
class ManagerRemoveSensorDialog extends StatefulWidget {
  const ManagerRemoveSensorDialog({
    super.key,
    required this.deviceId,
    required this.deviceName,
  });

  final String deviceId;
  final String deviceName;

  @override
  State<ManagerRemoveSensorDialog> createState() =>
      _ManagerRemoveSensorDialogState();
}

class _ManagerRemoveSensorDialogState
    extends State<ManagerRemoveSensorDialog> {
  final _repository = SensorLifecycleRepository();
  late Future<List<LifecycleSensor>> _future;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _future = _repository.listManageable(widget.deviceId);
  }

  Future<void> _remove(LifecycleSensor sensor) async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => ConfirmArchiveSensorDialog(
        sensorName: sensor.name,
        sensorType: sensor.sensorType,
        deviceName: widget.deviceName,
      ),
    ) ?? false;
    if (!confirmed || !mounted) return;
    setState(() { _busy = true; _error = null; });
    try {
      await _repository.archive(
        deviceId: widget.deviceId,
        sensorId: sensor.id,
        expectedSensorType: sensor.sensorType,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => _error = 'Remocao nao realizada: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Remover sensor da ESP32'),
    content: SizedBox(
      width: 460,
      child: FutureBuilder<List<LifecycleSensor>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const SizedBox(
              height: 90,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError) {
            return Text('Nao foi possivel listar sensores: ${snapshot.error}');
          }
          final sensors = snapshot.data ?? const [];
          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_error != null)
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                if (_busy) const LinearProgressIndicator(),
                if (sensors.isEmpty)
                  const Text('Nenhum sensor cadastrado nesta ESP32.'),
                for (final sensor in sensors)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(sensor.name),
                    subtitle: Text(
                      '${sensor.sensorType} · ${sensor.topicSuffix}',
                    ),
                    trailing: IconButton(
                      tooltip: 'Remover ${sensor.name}',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: _busy ? null : () => _remove(sensor),
                    ),
                  ),
                const Text(
                  'Ao remover, o historico continua salvo. Firmware e ACLs '
                  'MQTT precisam ser revisados manualmente.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          );
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.pop(context, false),
        child: const Text('Fechar'),
      ),
    ],
  );
}
