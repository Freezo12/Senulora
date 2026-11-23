import 'package:supabase_flutter/supabase_flutter.dart';

/// Um cadastro arquivado nao participa do catalogo ativo, mas continua no
/// banco para preservar a identidade historica (device_id + sensor_type).
class LifecycleSensor {
  const LifecycleSensor({
    required this.id,
    required this.sensorType,
    required this.name,
    required this.topicSuffix,
    required this.active,
  });

  final String id;
  final String sensorType;
  final String name;
  final String topicSuffix;
  final bool active;

  factory LifecycleSensor.fromMap(Map<String, dynamic> row) {
    return LifecycleSensor(
      id: row['id']?.toString() ?? '',
      sensorType: row['sensor_type']?.toString() ?? '',
      name: row['display_name']?.toString() ?? '',
      topicSuffix: row['topic_suffix']?.toString() ?? '',
      active: row['is_active'] == true,
    );
  }

  Map<String, dynamic> toAdminMap() => <String, dynamic>{
    'id': id,
    'sensor_type': sensorType,
    'display_name': name,
    'topic_suffix': topicSuffix,
    'is_active': active,
  };
}

class SensorLifecycleRepository {
  SensorLifecycleRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<List<LifecycleSensor>> listManageable(String deviceId) async {
    final raw = await _client.rpc(
      'senulora_managed_sensor_list',
      params: {'p_device_id': deviceId},
    );
    if (raw is! List) throw const FormatException('Lista de sensores invalida.');
    return List<LifecycleSensor>.unmodifiable(raw.map((entry) {
      if (entry is! Map) {
        throw const FormatException('Sensor retornado com formato invalido.');
      }
      final sensor = LifecycleSensor.fromMap(Map<String, dynamic>.from(entry));
      if (sensor.id.isEmpty || sensor.sensorType.isEmpty) {
        throw const FormatException('Sensor retornado sem ID ou tipo.');
      }
      return sensor;
    }));
  }

  Future<Map<String, dynamic>> archive({
    required String deviceId,
    required String sensorId,
    required String expectedSensorType,
  }) async {
    final raw = await _client.rpc(
      'senulora_archive_sensor',
      params: {
        'p_device_id': deviceId,
        'p_sensor_id': sensorId,
        'p_expected_sensor_type': expectedSensorType,
        'p_confirmation': 'REMOVER SENSOR',
      },
    );
    if (raw is! Map) {
      throw const FormatException('Resposta inesperada ao remover sensor.');
    }
    final result = Map<String, dynamic>.from(raw);
    if (result['ok'] != true) {
      throw StateError('O Supabase nao confirmou a remocao do sensor.');
    }
    return result;
  }
}
