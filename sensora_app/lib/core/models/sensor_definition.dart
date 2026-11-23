import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

class SensorDefinition {
  const SensorDefinition({
    required this.id,
    required this.deviceId,
    required this.deviceName,
    required this.roomName,
    required this.mqttPrefix,
    required this.sensorType,
    required this.displayName,
    required this.unit,
    required this.topicSuffix,
    required this.telemetryKey,
    required this.iconKey,
    required this.decimals,
    required this.sortOrder,
  });

  final String id;
  final String deviceId;
  final String deviceName;
  final String roomName;
  final String mqttPrefix;
  final String sensorType;
  final String displayName;
  final String unit;
  final String topicSuffix;
  final String telemetryKey;
  final String iconKey;
  final int decimals;
  final int sortOrder;

  String get liveTopic => '$mqttPrefix/$topicSuffix';
  String get telemetryTopic => '$mqttPrefix/telemetria';

  String formatValue(double value) => value.toStringAsFixed(decimals);

  // Cadastros antigos usam icon_key='sensor'. Nesses casos, o tipo do
  // sensor fornece o ícone e a cor sem exigir atualização no Supabase.
  String get effectiveIconKey =>
      iconKey.isEmpty || iconKey == 'sensor' ? sensorType : iconKey;

  IconData get icon => switch (effectiveIconKey) {
    'temperature' || 'thermostat' => Icons.thermostat_outlined,
    'humidity' || 'water_drop' => Icons.water_drop_outlined,
    'air_quality' || 'air' => Icons.air_outlined,
    'pressure' || 'speed' => Icons.speed_outlined,
    'co2' => Icons.cloud_outlined,
    'light' || 'lux' => Icons.light_mode_outlined,
    'water' || 'reservoir' => Icons.water_outlined,
    'soil' || 'soil_moisture' => Icons.grass_outlined,
    'noise' => Icons.graphic_eq_outlined,
    _ => Icons.sensors_outlined,
  };

  Color get color => switch (effectiveIconKey) {
    'humidity' || 'water_drop' || 'water' || 'reservoir' => AppColors.blue,
    'air_quality' ||
    'air' ||
    'co2' ||
    'soil' ||
    'soil_moisture' => AppColors.green,
    'pressure' || 'speed' || 'light' || 'lux' || 'noise' => AppColors.orange,
    _ => AppColors.primary,
  };

  Color get softColor => switch (effectiveIconKey) {
    'humidity' || 'water_drop' || 'water' || 'reservoir' => AppColors.blueSoft,
    'air_quality' ||
    'air' ||
    'co2' ||
    'soil' ||
    'soil_moisture' => AppColors.greenSoft,
    'pressure' ||
    'speed' ||
    'light' ||
    'lux' ||
    'noise' => AppColors.orangeSoft,
    _ => AppColors.primarySoft,
  };
}
