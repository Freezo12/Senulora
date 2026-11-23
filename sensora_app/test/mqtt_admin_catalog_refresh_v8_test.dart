import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:sensora/core/models/sensor_definition.dart';
import 'package:sensora/core/mqtt/mqtt_credentials_repository.dart';
import 'package:sensora/core/mqtt/mqtt_runtime_credentials.dart';
import 'package:sensora/core/mqtt/mqtt_sensor_readings_store.dart';
import 'package:sensora/core/mqtt/mqtt_service.dart';
import 'package:sensora/core/supabase/sensor_registry_repository.dart';

SensorDefinition sensor(String id) => SensorDefinition(
  id: id,
  deviceId: 'device-$id',
  deviceName: 'ESP32 $id',
  roomName: 'Horta das Flores',
  mqttPrefix: 'horta-das-flores/esp32-$id',
  sensorType: 'soil_moisture',
  displayName: 'Umidade do Solo',
  unit: '%',
  topicSuffix: 'telemetria',
  telemetryKey: 'soil_moisture',
  iconKey: 'sensor',
  decimals: 1,
  sortOrder: 10,
);

class FakeRegistry extends SensorRegistryRepository {
  FakeRegistry() : super(client: SupabaseClient('https://example.supabase.co', 'anon-test-key'));

  Future<List<SensorDefinition>> Function()? loader;

  @override
  Future<List<SensorDefinition>> fetchActiveSensors() => loader!();
}

class FakeCredentials extends MqttCredentialsRepository {
  FakeCredentials() : super(client: SupabaseClient('https://example.supabase.co', 'anon-test-key'));

  @override
  Future<MqttRuntimeCredentials> fetch() async => throw StateError('Não deve obter credenciais durante refresh');
}

void main() {
  test('refresh carrega catálogo novo sem conexão MQTT nem senha', () async {
    final registry = FakeRegistry()..loader = () async => [sensor('solo')];
    final service = MqttService(
      credentialsRepository: FakeCredentials(),
      registryRepository: registry,
    );
    var events = 0;
    service.addListener(() => events++);
    await service.refreshSensorCatalog();
    expect(service.sensors, hasLength(1));
    expect(service.sensors.single.sensorType, 'soil_moisture');
    expect(service.valueFor(service.sensors.single), isNull);
    expect(service.connectionState, SensoraConnectionState.disconnected);
    expect(events, 1);
    service.dispose();
  });

  test('após desativação desaparece o card sem modificar histórico salvo', () async {
    final registry = FakeRegistry()..loader = () async => [sensor('solo')];
    final service = MqttService(
      credentialsRepository: FakeCredentials(),
      registryRepository: registry,
    );
    await service.refreshSensorCatalog();
    registry.loader = () async => [];
    await service.refreshSensorCatalog();
    expect(service.sensors, isEmpty);
    service.dispose();
  });

  test('resposta antiga do Supabase não sobrescreve cadastro mais novo', () async {
    final first = Completer<List<SensorDefinition>>();
    final second = Completer<List<SensorDefinition>>();
    var calls = 0;
    final registry = FakeRegistry()..loader = () => ++calls == 1 ? first.future : second.future;
    final service = MqttService(
      credentialsRepository: FakeCredentials(),
      registryRepository: registry,
    );
    final oldRequest = service.refreshSensorCatalog();
    final newRequest = service.refreshSensorCatalog();
    second.complete([sensor('solo')]);
    await newRequest;
    first.complete([sensor('antigo')]);
    await oldRequest;
    expect(service.sensors.map((s) => s.id), ['solo']);
    service.dispose();
  });

  test('resposta pendente de catálogo é descartada após troca de conta', () async {
    final pending = Completer<List<SensorDefinition>>();
    final registry = FakeRegistry()..loader = () => pending.future;
    final service = MqttService(
      credentialsRepository: FakeCredentials(),
      registryRepository: registry,
    );
    final future = service.refreshSensorCatalog();
    service.resetForAccountTransition();
    pending.complete([sensor('solo')]);
    await future;
    expect(service.sensors, isEmpty);
    service.dispose();
  });

  test('store preserva valores e histórico local após catálogo atualizado', () {
    final s = sensor('solo');
    final store = MqttSensorReadingsStore();
    store.installRegistry([s]);
    expect(store.addMessage(s.liveTopic, '{"soil_moisture":47.5}'), isTrue);
    store.installRegistry([s]);
    expect(store.valueFor(s), 47.5);
    expect(store.historyFor(s), hasLength(1));
    store.installRegistry([]);
    expect(store.valueFor(s), 47.5); // Não limpa dados em refresh/reconexão.
    store.clearForAccountTransition();
    expect(store.valueFor(s), isNull); // Logout limpa apenas a memória da conta.
  });

  test('icon_key genérico usa tipo soil_moisture', () {
    final s = sensor('solo');
    expect(s.icon, Icons.grass_outlined);
    expect(s.effectiveIconKey, 'soil_moisture');
  });
}
