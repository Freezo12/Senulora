import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/models/sensor_definition.dart';
import 'package:sensora/core/supabase/platform_access_repository.dart';

void main() {
  SensorDefinition makeSensor({
    required String prefix,
    required String suffix,
    required String telemetryKey,
    int decimals = 1,
  }) => SensorDefinition(
    id: 'sensor-test',
    deviceId: 'device-test',
    deviceName: 'ESP32 de teste',
    roomName: 'Horta das Flores',
    mqttPrefix: prefix,
    sensorType: 'distance',
    displayName: 'Distancia',
    unit: 'cm',
    topicSuffix: suffix,
    telemetryKey: telemetryKey,
    iconKey: 'sensor',
    decimals: decimals,
    sortOrder: 10,
  );

  group('Topicos MQTT cadastrados', () {
    test('prefixo de ultrassom resulta em topico de telemetria correto', () {
      final sensor = makeSensor(
        prefix: 'horta-das-flores/sensor-ultrason',
        suffix: 'telemetria',
        telemetryKey: 'distance',
      );
      expect(sensor.liveTopic, 'horta-das-flores/sensor-ultrason/telemetria');
      expect(sensor.telemetryTopic, 'horta-das-flores/sensor-ultrason/telemetria');
      expect(sensor.telemetryKey, 'distance');
    });

    test('prefixo da temperatura conserva os topicos distintos', () {
      final sensor = makeSensor(
        prefix: 'horta-das-flores/sensor-temperatura',
        suffix: 'temperatura',
        telemetryKey: 'temperature',
      );
      expect(sensor.liveTopic, 'horta-das-flores/sensor-temperatura/temperatura');
      expect(sensor.telemetryTopic, 'horta-das-flores/sensor-temperatura/telemetria');
      expect(sensor.formatValue(26.26), '26.3');
    });
  });

  group('Contratos de resposta administrativa', () {
    test('papel manager e dados do usuario sao interpretados', () {
      final access = AdminAccess.fromMap({
        'user_id': 'user-123',
        'email': 'teste@example.com',
        'mqtt_username': 'mqtt_123',
        'role': 'manager',
      });
      expect(access.role, 'manager');
      expect(access.user.id, 'user-123');
      expect(access.user.mqttUsername, 'mqtt_123');
    });

    test('papel nao informado continua com o default viewer', () {
      final access = AdminAccess.fromMap({'user_id': 'user-123'});
      expect(access.role, 'viewer');
      expect(access.user.email, '');
    });

    test('dispositivo administrativo conserva nome e prefixo MQTT', () {
      final device = AdminDevice.fromMap({
        'id': 'dev-1',
        'name': 'ESP32 Ultrason',
        'mqtt_prefix': 'horta-das-flores/sensor-ultrason',
      });
      expect(device.name, 'ESP32 Ultrason');
      expect(device.prefix, 'horta-das-flores/sensor-ultrason');
    });
  });
}
