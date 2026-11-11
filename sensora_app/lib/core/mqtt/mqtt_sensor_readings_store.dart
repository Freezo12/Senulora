import '../models/sensor_definition.dart';
import '../models/sensor_reading.dart';
import 'mqtt_payload_parser.dart';

/// Guarda a lista de sensores e as ultimas leituras MQTT na memoria.
/// Nao realiza conexoes de rede e nao depende de estado de autenticacao.
class MqttSensorReadingsStore {
  List<SensorDefinition> _sensors = const [];
  final Map<String, List<SensorDefinition>> _sensorByTopic = {};
  final Map<String, double> _values = {};
  final Map<String, DateTime> _updatedAt = {};
  final Map<String, List<SensorReading>> _memoryHistory = {};

  List<SensorDefinition> get sensors => _sensors;
  Iterable<String> get topics => _sensorByTopic.keys;

  double? valueFor(SensorDefinition sensor) => _values[sensor.id];

  DateTime? updatedAtFor(SensorDefinition sensor) => _updatedAt[sensor.id];

  List<SensorReading> historyFor(SensorDefinition sensor) =>
      List.unmodifiable(_memoryHistory[sensor.id] ?? const []);

  /// Mantem o mesmo comportamento da v8: trocar o cadastro nao apaga o
  /// historico temporario, os valores recentes nem os timestamps anteriores.
  void installRegistry(List<SensorDefinition> sensors) {
    _sensors = List.unmodifiable(sensors);
    _sensorByTopic.clear();
    for (final sensor in sensors) {
      if (sensor.topicSuffix.isEmpty) continue;
      _sensorByTopic.putIfAbsent(sensor.liveTopic, () => []).add(sensor);
    }
  }

  /// Apaga dados locais quando a identidade autenticada muda.
  /// Uma reconexao de rede nao deve chamar este metodo: os dados continuam
  /// disponiveis durante interrupcoes temporarias do broker.
  void clearForAccountTransition() {
    _sensors = const [];
    _sensorByTopic.clear();
    _values.clear();
    _updatedAt.clear();
    _memoryHistory.clear();
  }

  /// Retorna true apenas quando alguma leitura valida for registrada.
  bool addMessage(String topic, String payload, {DateTime? timestamp}) {
    final topicSensors = _sensorByTopic[topic];
    if (topicSensors == null || topicSensors.isEmpty) return false;

    final decoded = MqttPayloadParser.tryParse(payload.trim());
    if (decoded == null) return false;

    var changed = false;
    for (final sensor in topicSensors) {
      final value = decoded.valueFor(sensor.telemetryKey);
      if (value == null) continue;
      final now = timestamp ?? DateTime.now();
      _values[sensor.id] = value;
      _updatedAt[sensor.id] = now;
      final history = _memoryHistory.putIfAbsent(sensor.id, () => []);
      history.add(SensorReading(value: value, timestamp: now));
      const maxPoints = 500;
      if (history.length > maxPoints) {
        history.removeRange(0, history.length - maxPoints);
      }
      changed = true;
    }
    return changed;
  }
}
