import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'core/config/environment_config.dart';
import 'core/supabase/supabase_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SensoraEnvironmentConfig.validate();

  await Supabase.initialize(
    url: SensoraSupabaseConfig.url,
    publishableKey: SensoraSupabaseConfig.publishableKey,
  );

  runApp(const SensoraApp());
}
