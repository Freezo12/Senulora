import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/models/sensor_definition.dart';
import 'package:sensora/core/mqtt/mqtt_sensor_readings_store.dart';

SensorDefinition makeSensor(String id, String device) => SensorDefinition(
  id: id,
  deviceId: device,
  deviceName: device,
  roomName: 'Area de teste',
  mqttPrefix: '$device/telemetria',
  sensorType: 'generic',
  displayName: id,
  unit: '',
  topicSuffix: 'leitura',
  telemetryKey: 'temperature',
  iconKey: 'sensor',
  decimals: 1,
  sortOrder: 0,
);

void main() {
  final sensorA = makeSensor('sensor-a', 'dispositivo-a');
  final sensorB = makeSensor('sensor-b', 'dispositivo-b');
  final date = DateTime.utc(2026, 11, 11, 19);

  test('transicao de conta apaga cadastro e dados MQTT em memoria', () {
    final store = MqttSensorReadingsStore();
    store.installRegistry([sensorA]);
    expect(
      store.addMessage(sensorA.liveTopic, '31', timestamp: date),
      isTrue,
    );
    expect(store.valueFor(sensorA), 31);
    expect(store.updatedAtFor(sensorA), date);
    expect(store.historyFor(sensorA), hasLength(1));

    store.clearForAccountTransition();

    expect(store.sensors, isEmpty);
    expect(store.topics, isEmpty);
    expect(store.valueFor(sensorA), isNull);
    expect(store.updatedAtFor(sensorA), isNull);
    expect(store.historyFor(sensorA), isEmpty);
  });

  test('uma mensagem atrasada da conta anterior e ignorada', () {
    final store = MqttSensorReadingsStore();
    store.installRegistry([sensorA]);
    store.clearForAccountTransition();
    expect(store.addMessage(sensorA.liveTopic, '30'), isFalse);
    expect(store.valueFor(sensorA), isNull);
  });

  test('conta seguinte inicia limpa e recebe apenas seus sensores', () {
    final store = MqttSensorReadingsStore();
    store.installRegistry([sensorA]);
    store.addMessage(sensorA.liveTopic, '30');
    store.clearForAccountTransition();
    store.installRegistry([sensorB]);

    expect(store.sensors, [sensorB]);
    expect(store.valueFor(sensorA), isNull);
    expect(store.valueFor(sensorB), isNull);
    expect(store.addMessage(sensorA.liveTopic, '31'), isFalse);
    expect(store.addMessage(sensorB.liveTopic, '27'), isTrue);
    expect(store.valueFor(sensorB), 27);
  });

  test('mesmo ID de sensor nao herda leitura da sessao anterior', () {
    final sensorInNewAccount = makeSensor('sensor-a', 'dispositivo-b');
    final store = MqttSensorReadingsStore();
    store.installRegistry([sensorA]);
    store.addMessage(sensorA.liveTopic, '30');
    store.clearForAccountTransition();
    store.installRegistry([sensorInNewAccount]);

    expect(store.valueFor(sensorInNewAccount), isNull);
    expect(store.historyFor(sensorInNewAccount), isEmpty);
  });

  test('atualizar cadastro sem mudar conta preserva historico', () {
    final store = MqttSensorReadingsStore();
    store.installRegistry([sensorA]);
    store.addMessage(sensorA.liveTopic, '30', timestamp: date);
    store.installRegistry([sensorA, sensorB]);

    expect(store.valueFor(sensorA), 30);
    expect(store.historyFor(sensorA), hasLength(1));
  });

  test('limpeza de sessao pode ser repetida sem efeitos colaterais', () {
    final store = MqttSensorReadingsStore();
    store.installRegistry([sensorA]);
    store.clearForAccountTransition();
    store.clearForAccountTransition();

    expect(store.sensors, isEmpty);
    expect(store.topics, isEmpty);
    expect(store.historyFor(sensorA), isEmpty);
  });
}
