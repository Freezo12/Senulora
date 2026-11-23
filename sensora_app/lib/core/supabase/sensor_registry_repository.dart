import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/sensor_definition.dart';
import '../models/sensor_visibility_policy.dart';
import 'supabase_value_parser.dart';

class SensorRegistryRepository {
  SensorRegistryRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  // Visibilidade visual explícita escolhida pelo admin no Supabase.
  // Não substitui as ACLs MQTT nem as políticas RLS do histórico.
  Future<Map<String, Set<String>>> _viewerSensorScopes() async {
    dynamic result;
    try {
      result = await _client.rpc('senulora_my_sensor_scopes');
    } on PostgrestException catch (error) {
      // Compatibilidade com o período anterior à instalação do SQL R4.
      if (error.code == 'PGRST202') return const {};
      rethrow;
    }
    if (result is! Map) {
      throw StateError('Resposta inválida da restrição de sensores.');
    }
    final scopes = <String, Set<String>>{};
    for (final entry in result.entries) {
      if (entry.value is! List) {
        throw StateError('Lista inválida de sensores visíveis.');
      }
      scopes[entry.key.toString()] =
          (entry.value as List).map((id) => id.toString()).toSet();
    }
    return scopes;
  }

  Future<List<SensorDefinition>> fetchActiveSensors() async {
    final scopes = await _viewerSensorScopes();
    final rawDevices = await _client
        .from('devices')
        .select('id, name, mqtt_prefix, room_id, is_active, rooms(name)')
        .eq('is_active', true);

    final devices = <String, _DeviceMeta>{};
    for (final raw in rawDevices) {
      final row = Map<String, dynamic>.from(raw);
      final id = row['id']?.toString() ?? '';
      if (id.isEmpty) continue;

      final roomRaw = row['rooms'];
      String roomName = 'Ambiente';
      if (roomRaw is Map) {
        roomName = roomRaw['name']?.toString() ?? roomName;
      } else if (roomRaw is List &&
          roomRaw.isNotEmpty &&
          roomRaw.first is Map) {
        roomName = (roomRaw.first as Map)['name']?.toString() ?? roomName;
      }

      devices[id] = _DeviceMeta(
        name: row['name']?.toString() ?? 'Dispositivo',
        roomName: roomName,
        mqttPrefix: row['mqtt_prefix']?.toString() ?? '',
      );
    }

    if (devices.isEmpty) {
      return const [];
    }

    final rawSensors = await _client
        .from('sensors')
        .select(
          'id, device_id, sensor_type, display_name, unit, topic_suffix, '
          'telemetry_key, icon_key, decimals, sort_order, is_active',
        )
        .eq('is_active', true)
        .order('sort_order')
        .order('display_name');

    final sensors = <SensorDefinition>[];

    for (final raw in rawSensors) {
      final row = Map<String, dynamic>.from(raw);
      final deviceId = row['device_id']?.toString() ?? '';
      final device = devices[deviceId];
      if (device == null || device.mqttPrefix.isEmpty) continue;
      if (!SensorVisibilityPolicy.canShow(
          scopes, deviceId, row['id']?.toString() ?? '')) {
        continue;
      }

      sensors.add(
        SensorDefinition(
          id: row['id']?.toString() ?? '',
          deviceId: deviceId,
          deviceName: device.name,
          roomName: device.roomName,
          mqttPrefix: device.mqttPrefix,
          sensorType: row['sensor_type']?.toString() ?? 'sensor',
          displayName: row['display_name']?.toString() ?? 'Sensor',
          unit: row['unit']?.toString() ?? '',
          topicSuffix: row['topic_suffix']?.toString() ?? '',
          telemetryKey: row['telemetry_key']?.toString() ?? '',
          iconKey: row['icon_key']?.toString() ?? 'sensor',
          decimals: SupabaseValueParser.asInt(row['decimals']) ?? 1,
          sortOrder: SupabaseValueParser.asInt(row['sort_order']) ?? 0,
        ),
      );
    }

    sensors.sort((a, b) {
      final roomCompare = a.roomName.compareTo(b.roomName);
      if (roomCompare != 0) return roomCompare;
      final deviceCompare = a.deviceName.compareTo(b.deviceName);
      if (deviceCompare != 0) return deviceCompare;
      final sortCompare = a.sortOrder.compareTo(b.sortOrder);
      if (sortCompare != 0) return sortCompare;
      return a.displayName.compareTo(b.displayName);
    });

    return List.unmodifiable(sensors);
  }

}

class _DeviceMeta {
  const _DeviceMeta({
    required this.name,
    required this.roomName,
    required this.mqttPrefix,
  });

  final String name;
  final String roomName;
  final String mqttPrefix;
}
