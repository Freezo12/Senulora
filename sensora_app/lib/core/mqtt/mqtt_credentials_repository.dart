import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/environment_config.dart';
import 'mqtt_config.dart';
import 'mqtt_credentials_error.dart';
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
      throw const MqttCredentialsMissingSessionException();
    }

    // O Supabase lança FunctionException automaticamente para HTTP não-2xx.
    // Mantemos o teste de status para compatibilidade com clientes distintos.
    late final FunctionResponse response;
    try {
      response = await _client.functions.invoke(
        'mqtt-session',
        body: const <String, dynamic>{},
      );
    } on FunctionException catch (error) {
      throw MqttCredentialsError.fromHttp(error.status, error.details);
    }

    if (response.status < 200 || response.status >= 300) {
      throw MqttCredentialsError.fromHttp(response.status, response.data);
    }

    final raw = response.data;
    if (raw is! Map) {
      throw const MqttCredentialsInvalidResponseException();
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
      throw const MqttCredentialsInvalidResponseException();
    }

    return MqttRuntimeCredentials(
      host: host,
      port: port,
      username: username,
      password: password,
    );
  }
}
