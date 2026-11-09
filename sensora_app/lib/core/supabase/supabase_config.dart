import '../config/environment_config.dart';

class SensoraSupabaseConfig {
  const SensoraSupabaseConfig._();

  static String get url => SensoraEnvironmentConfig.supabaseUrl;
  static String get publishableKey =>
      SensoraEnvironmentConfig.supabasePublishableKey;
}
