import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/models/sensor_definition.dart';
import 'package:sensora/core/mqtt/mqtt_sensor_readings_store.dart';

SensorDefinition sensor({
  required String id,
  required String topicSuffix,
  required String telemetryKey,
}) {
  return SensorDefinition(
    id: id,
    deviceId: 'esp32-1',
    deviceName: 'ESP32',
    roomName: 'Horta',
    mqttPrefix: 'horta-das-flores/sensor-temperatura',
    sensorType: 'generic',
    displayName: id,
    unit: '',
    topicSuffix: topicSuffix,
    telemetryKey: telemetryKey,
    iconKey: 'sensor',
    decimals: 1,
    sortOrder: 0,
  );
}

void main() {
  final timestamp = DateTime.utc(2026, 11, 11, 12);
  final temperature = sensor(
    id: 'temp',
    topicSuffix: 'telemetria',
    telemetryKey: 'temperature',
  );
  final humidity = sensor(
    id: 'humid',
    topicSuffix: 'telemetria',
    telemetryKey: 'humidity',
  );

  test('instala cadastro e assina uma vez cada topico compartilhado', () {
    final store = MqttSensorReadingsStore();
    store.installRegistry([temperature, humidity]);
    expect(store.topics.toList(), [temperature.liveTopic]);
    expect(store.sensors.length, 2);
  });

  test('mensagem JSON atualiza apenas sensores que possuem a chave', () {
    final store = MqttSensorReadingsStore();
    store.installRegistry([temperature, humidity]);
    expect(
      store.addMessage(
        temperature.liveTopic,
        '{"temperature": 22.3, "humidity": "55,4"}',
        timestamp: timestamp,
      ),
      isTrue,
    );
    expect(store.valueFor(temperature), 22.3);
    expect(store.valueFor(humidity), 55.4);
    expect(store.updatedAtFor(humidity), timestamp);
  });

  test('topico nao cadastrado nao altera as leituras', () {
    final store = MqttSensorReadingsStore();
    store.installRegistry([temperature]);
    expect(store.addMessage('outro/topico', '55'), isFalse);
    expect(store.valueFor(temperature), isNull);
  });

  test('chave ausente e JSON invalido sao ignorados', () {
    final store = MqttSensorReadingsStore();
    store.installRegistry([temperature]);
    expect(
      store.addMessage(temperature.liveTopic, '{"humidity": 42}'),
      isFalse,
    );
    expect(store.addMessage(temperature.liveTopic, '{"temperature":'), isFalse);
    expect(store.historyFor(temperature), isEmpty);
  });

  test('topico individual com virgula continua valido', () {
    final individual = sensor(
      id: 'single',
      topicSuffix: 'temperatura',
      telemetryKey: 'temperature',
    );
    final store = MqttSensorReadingsStore();
    store.installRegistry([individual]);
    expect(store.addMessage(individual.liveTopic, ' 25,4 '), isTrue);
    expect(store.valueFor(individual), 25.4);
  });

  test('cada sensor mantem historico com limite de 500 entradas', () {
    final store = MqttSensorReadingsStore();
    store.installRegistry([temperature]);
    for (var i = 0; i < 510; i++) {
      store.addMessage(temperature.liveTopic, '$i', timestamp: timestamp);
    }
    final history = store.historyFor(temperature);
    expect(history.length, 500);
    expect(history.first.value, 10);
    expect(history.last.value, 509);
  });

  test('trocar cadastro nao apaga o historico, como na versao anterior', () {
    final store = MqttSensorReadingsStore();
    store.installRegistry([temperature]);
    store.addMessage(temperature.liveTopic, '21', timestamp: timestamp);
    store.installRegistry([humidity]);
    expect(store.valueFor(temperature), 21);
    expect(store.historyFor(temperature), hasLength(1));
    expect(store.topics.toList(), [humidity.liveTopic]);
  });

  test('sensor sem sufixo MQTT nao recebe inscricao', () {
    final withoutTopic = sensor(
      id: 'incompleto',
      topicSuffix: '',
      telemetryKey: 'temperature',
    );
    final store = MqttSensorReadingsStore();
    store.installRegistry([withoutTopic]);
    expect(store.topics, isEmpty);
    expect(store.addMessage(withoutTopic.liveTopic, '21'), isFalse);
  });

  test('historico entregue ao widget nao pode ser modificado', () {
    final store = MqttSensorReadingsStore();
    store.installRegistry([temperature]);
    store.addMessage(temperature.liveTopic, '21');
    final readings = store.historyFor(temperature);
    expect(() => readings.clear(), throwsUnsupportedError);
  });
}
