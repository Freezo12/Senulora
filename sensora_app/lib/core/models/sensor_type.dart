import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

// Um único tipo centraliza nome, unidade, cor e ícone de cada sensor.
enum SensorType { temperature, humidity }

extension SensorTypeUi on SensorType {
  String get databaseValue => switch (this) {
    SensorType.temperature => 'temperature',
    SensorType.humidity => 'humidity',
  };
  String get label => switch (this) {
    SensorType.temperature => 'Temperatura',
    SensorType.humidity => 'Umidade',
  };

  String get unit => switch (this) {
    SensorType.temperature => '°C',
    SensorType.humidity => '%',
  };

  IconData get icon => switch (this) {
    SensorType.temperature => Icons.thermostat_outlined,
    SensorType.humidity => Icons.water_drop_outlined,
  };

  Color get color => switch (this) {
    SensorType.temperature => AppColors.primary,
    SensorType.humidity => AppColors.blue,
  };

  Color get softColor => switch (this) {
    SensorType.temperature => AppColors.primarySoft,
    SensorType.humidity => AppColors.blueSoft,
  };
}
