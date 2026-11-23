/// Decide quais cards uma conta viewer recebe no Flutter.
/// A configuração vem de RPC autenticada, mas NÃO substitui segurança RLS
/// do histórico ou ACLs de MQTT.
class SensorVisibilityPolicy {
  const SensorVisibilityPolicy._();

  static bool canShow(
    Map<String, Set<String>> scopes,
    String deviceId,
    String sensorId,
  ) {
    final allowed = scopes[deviceId];
    return allowed == null || allowed.contains(sensorId);
  }
}
