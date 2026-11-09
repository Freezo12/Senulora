import '../config/environment_config.dart';

/// Configuração MQTT usada apenas em desenvolvimento.
/// Em produção as credenciais são obtidas em runtime pela Edge Function
/// `mqtt-session` e não ficam compiladas no APK/AAB.
abstract final class MqttConfig {
  static String get host => SensoraEnvironmentConfig.devMqttHost;
  static int get port => SensoraEnvironmentConfig.devMqttPort;
  static String get username => SensoraEnvironmentConfig.devMqttUsername;
  static String get password => SensoraEnvironmentConfig.devMqttPassword;
  static String get prefix => SensoraEnvironmentConfig.devMqttPrefix;
}
