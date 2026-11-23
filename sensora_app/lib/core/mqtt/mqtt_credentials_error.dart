/// Falhas da Edge Function `mqtt-session` tratadas sem expor dados sensiveis.
///
/// Apenas codigos EXPLICITOS do backend indicam ausencia de credenciais.
/// Um HTTP 400 isolado nao prova falta de provisionamento.
class MqttCredentialsNotConfiguredException implements Exception {
  const MqttCredentialsNotConfiguredException();
}

class MqttCredentialsRequestException implements Exception {
  const MqttCredentialsRequestException(this.status);

  final int status;
}

class MqttCredentialsInvalidResponseException implements Exception {
  const MqttCredentialsInvalidResponseException();
}

class MqttCredentialsMissingSessionException implements Exception {
  const MqttCredentialsMissingSessionException();
}

/// Interpreta apenas a categoria do erro, nunca retorna corpo/segredos da API.
class MqttCredentialsError {
  const MqttCredentialsError._();

  static Exception fromHttp(int status, Object? body) {
    if ((status == 400 || status == 404) &&
        _indicatesMissingCredentials(body)) {
      return const MqttCredentialsNotConfiguredException();
    }
    return MqttCredentialsRequestException(status);
  }

  static bool _indicatesMissingCredentials(Object? body) {
    if (body is! Map) return false;

    // A API pode fornecer um codigo em `error`, `code` ou `error_code`.
    // Nao interpretamos mensagens genericas como "Bad Request".
    final values = [body['code'], body['error_code'], body['error']];
    for (final value in values) {
      if (value is! String) continue;
      final code = value.trim().toLowerCase().replaceAll('-', '_');
      if (_missingCodes.contains(code)) return true;
    }
    return false;
  }

  static const _missingCodes = <String>{
    'mqtt_credentials_missing',
    'mqtt_credential_missing',
    'mqtt_credentials_not_found',
    'mqtt_credential_not_found',
    'mqtt_credentials_not_configured',
    'mqtt_not_configured',
    'mqtt_not_provisioned',
    'mqtt_session_not_configured',
    'mqtt_session_missing',
    'mqtt_binding_not_found',
    'mqtt_credentials_not_linked',
    'mqtt_not_linked',
    'no_mqtt_credentials',
  };
}
