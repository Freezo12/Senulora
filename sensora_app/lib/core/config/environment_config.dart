enum SensoraEnvironment { dev, prod }

abstract final class SensoraEnvironmentConfig {
  static const _rawEnvironment = String.fromEnvironment(
    'SENSORA_ENV',
    defaultValue: 'dev',
  );

  static SensoraEnvironment get environment =>
      _rawEnvironment.toLowerCase() == 'prod'
      ? SensoraEnvironment.prod
      : SensoraEnvironment.dev;

  static bool get isProduction => environment == SensoraEnvironment.prod;

  // Projeto atual usado como DEV para não quebrar o fluxo que já funciona.
  static const _devSupabaseUrl = 'https://zagsfawrizzwxmxiehpf.supabase.co';
  static const _devSupabasePublishableKey =
      'sb_publishable_o5O_tSM0ZxHR4EBwWu-CAg_hJlFpcWi';

  static const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const _supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  static String get supabaseUrl {
    if (_supabaseUrl.isNotEmpty) {
      return _supabaseUrl;
    }
    if (isProduction) {
      throw StateError(
        'SUPABASE_URL é obrigatório em produção. Use '
        '--dart-define-from-file=env/prod.json.',
      );
    }
    return _devSupabaseUrl;
  }

  static String get supabasePublishableKey {
    if (_supabasePublishableKey.isNotEmpty) {
      return _supabasePublishableKey;
    }
    if (isProduction) {
      throw StateError(
        'SUPABASE_PUBLISHABLE_KEY é obrigatório em produção. Use '
        '--dart-define-from-file=env/prod.json.',
      );
    }
    return _devSupabasePublishableKey;
  }

  // Somente DEV. Em produção o app busca credenciais por usuário na
  // Edge Function mqtt-session.
  static const devMqttHost = String.fromEnvironment(
    'MQTT_HOST',
    defaultValue: 'x111e181.ala.us-east-1.emqxsl.com',
  );
  static const devMqttPortRaw = String.fromEnvironment(
    'MQTT_PORT',
    defaultValue: '8883',
  );
  static const devMqttUsername = String.fromEnvironment('MQTT_USERNAME');
  static const devMqttPassword = String.fromEnvironment('MQTT_PASSWORD');
  static const devMqttPrefix = String.fromEnvironment(
    'MQTT_PREFIX',
    defaultValue: 'quarto',
  );

  static int get devMqttPort => int.tryParse(devMqttPortRaw) ?? 8883;

  static void validate() {
    // Acessar os getters já força a validação de PROD.
    supabaseUrl;
    supabasePublishableKey;
  }
}
