import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/environment_config.dart';
import 'mqtt_config.dart';
import 'mqtt_runtime_credentials.dart';

class MqttCredentialsRepository {
  MqttCredentialsRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<MqttRuntimeCredentials> fetch() async {
    if (!SensoraEnvironmentConfig.isProduction &&
        MqttConfig.username.trim().isNotEmpty &&
        MqttConfig.password.isNotEmpty) {
      return MqttRuntimeCredentials(
        host: MqttConfig.host,
        port: MqttConfig.port,
        username: MqttConfig.username.trim(),
        password: MqttConfig.password,
      );
    }

    if (_client.auth.currentSession == null) {
      throw StateError(
        'Sessão Supabase inexistente para obter credencial MQTT.',
      );
    }

    final response = await _client.functions.invoke(
      'mqtt-session',
      body: const <String, dynamic>{},
    );

    if (response.status < 200 || response.status >= 300) {
      throw StateError(
        'mqtt-session retornou HTTP ${response.status}: ${response.data}',
      );
    }

    final raw = response.data;
    if (raw is! Map) {
      throw StateError('Resposta inválida da função mqtt-session.');
    }

    final data = Map<String, dynamic>.from(raw);
    final host = data['host']?.toString().trim() ?? '';
    final username = data['username']?.toString().trim() ?? '';
    final password = data['password']?.toString() ?? '';
    final portRaw = data['port'];
    final port = portRaw is num
        ? portRaw.toInt()
        : int.tryParse(portRaw?.toString() ?? '');

    if (host.isEmpty || username.isEmpty || password.isEmpty || port == null) {
      throw StateError('Credencial MQTT incompleta retornada pelo servidor.');
    }

    return MqttRuntimeCredentials(
      host: host,
      port: port,
      username: username,
      password: password,
    );
  }
}
