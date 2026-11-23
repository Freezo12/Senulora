import 'package:supabase_flutter/supabase_flutter.dart';

/// Operacoes administrativas privilegiadas, executadas SOMENTE no servidor.
/// Nenhuma chave de servico do Supabase ou EMQX e armazenada no cliente.
class AdminOperationsRepository {
  AdminOperationsRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<Map<String, dynamic>> execute(Map<String, dynamic> body) async {
    final result = await _client.functions.invoke(
      'senulora-admin-operations',
      body: body,
    );
    if (result.status < 200 || result.status >= 300) {
      final detail = result.data is Map
          ? (result.data as Map)['error']?.toString() ?? 'erro_desconhecido'
          : 'resposta_invalida';
      throw StateError('Operação não concluída (HTTP ${result.status}): $detail');
    }
    if (result.data is! Map) {
      throw StateError('Resposta administrativa inválida.');
    }
    final data = Map<String, dynamic>.from(result.data as Map);
    if (data['ok'] != true) {
      throw StateError('Operação administrativa não confirmada.');
    }
    return data;
  }

  Future<List<ManagedAccount>> searchUsers(String query) async {
    final result = await execute({'action': 'search_users', 'query': query.trim()});
    final users = result['users'];
    if (users is! List) return const [];
    return users.whereType<Map>().map((row) => ManagedAccount.fromMap(
      Map<String, dynamic>.from(row),
    )).toList(growable: false);
  }

  Future<Map<String, dynamic>> inviteUser(String email) =>
      execute({'action': 'invite_user', 'email': email.trim()});

  Future<Map<String, dynamic>> bindMqtt({
    required String userId,
    required String host,
    required int port,
    required String username,
    required String password,
  }) => execute({
    'action': 'bind_mqtt',
    'user_id': userId,
    'host': host.trim(),
    'port': port,
    'username': username.trim(),
    'password': password,
    'ack_emqx_created': true,
  });

  Future<Map<String, dynamic>> registerDevice({
    required String initialUserId,
    required String roomName,
    required String roomSlug,
    required String deviceName,
    required String mqttPrefix,
    required List<Map<String, dynamic>> sensors,
  }) => execute({
    'action': 'create_device',
    'initial_user_id': initialUserId,
    'room_name': roomName.trim(),
    'room_slug': roomSlug.trim(),
    'device_name': deviceName.trim(),
    'mqtt_prefix': mqttPrefix.trim(),
    'sensors': sensors,
  });

  /// As duas RPCs conferem public.platform_admins NO SERVIDOR.
  /// Não carregam senhas, alteram donos, acessos ou apagam histórico.
  Future<Map<String, dynamic>> deviceConfiguration(String deviceId) async {
    final result = await _client.rpc(
      'senulora_admin_device_config',
      params: {'p_device_id': deviceId},
    );
    if (result is! Map) {
      throw StateError('Resposta inválida ao consultar a configuração da ESP32.');
    }
    return Map<String, dynamic>.from(result);
  }

  Future<Map<String, dynamic>> updateDeviceConfiguration({
    required String deviceId,
    required String expectedPrefix,
    required String name,
    required String mqttPrefix,
    required List<Map<String, dynamic>> sensors,
  }) async {
    final result = await _client.rpc(
      'senulora_admin_update_device_config',
      params: {
        'p_device_id': deviceId,
        'p_expected_prefix': expectedPrefix,
        'p_name': name.trim(),
        'p_mqtt_prefix': mqttPrefix.trim(),
        'p_sensors': sensors,
      },
    );
    if (result is! Map) {
      throw StateError('Resposta inválida ao salvar a configuração da ESP32.');
    }
    final data = Map<String, dynamic>.from(result);
    if (data['ok'] != true) {
      throw StateError('A atualização não foi confirmada pelo Supabase.');
    }
    return data;
  }

  Future<Map<String, dynamic>> addSensors(String deviceId,
          List<Map<String, dynamic>> sensors) =>
      execute({'action': 'add_sensors', 'device_id': deviceId, 'sensors': sensors});

  Future<List<ManagedSensor>> sensors(String deviceId) async {
    final result = await execute({'action': 'list_sensors', 'device_id': deviceId});
    final rows = result['sensors'];
    if (rows is! List) return const [];
    return rows.whereType<Map>().map((row) => ManagedSensor.fromMap(
      Map<String, dynamic>.from(row),
    )).toList(growable: false);
  }

  Future<Map<String, dynamic>> setDeviceActive(String id, bool active) =>
      execute({
        'action': 'set_device_active',
        'device_id': id,
        'is_active': active,
        'ack_emqx_configured': active,
      });

  Future<Map<String, dynamic>> setSensorActive(String id, bool active) =>
      execute({'action': 'set_sensor_active', 'sensor_id': id, 'is_active': active});

  /// Usar somente DEPOIS de o operador revogar MQTT/ACL no EMQX.
  Future<Map<String, dynamic>> deleteUserAfterManualRevocation(String id) =>
      execute({
        'action': 'delete_user',
        'user_id': id,
        'ack_emqx_revoked': true,
        'confirmation': 'EXCLUIR_CONTA',
      });
}

class ManagedAccount {
  const ManagedAccount({
    required this.id,
    required this.email,
    required this.mqttUsername,
  });
  final String id;
  final String email;
  final String mqttUsername;

  factory ManagedAccount.fromMap(Map<String, dynamic> map) => ManagedAccount(
    id: map['id']?.toString() ?? '',
    email: map['email']?.toString() ?? '',
    mqttUsername: map['mqtt_username']?.toString() ?? '',
  );
}

class ManagedSensor {
  const ManagedSensor({
    required this.id,
    required this.name,
    required this.topicSuffix,
    required this.active,
  });
  final String id;
  final String name;
  final String topicSuffix;
  final bool active;

  factory ManagedSensor.fromMap(Map<String, dynamic> map) => ManagedSensor(
    id: map['id']?.toString() ?? '',
    name: map['display_name']?.toString() ?? 'Sensor',
    topicSuffix: map['topic_suffix']?.toString() ?? '',
    active: map['is_active'] == true,
  );
}
