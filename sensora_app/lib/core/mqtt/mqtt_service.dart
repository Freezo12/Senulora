import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

import '../models/sensor_definition.dart';
import '../models/sensor_reading.dart';
import '../supabase/sensor_registry_repository.dart';
import 'mqtt_credentials_repository.dart';
import 'mqtt_payload_parser.dart';

enum SensoraConnectionState { disconnected, connecting, connected, error }

class MqttService extends ChangeNotifier {
  MqttService({
    required MqttCredentialsRepository credentialsRepository,
    required SensorRegistryRepository registryRepository,
  }) : _credentialsRepository = credentialsRepository,
       _registryRepository = registryRepository;

  final MqttCredentialsRepository _credentialsRepository;
  final SensorRegistryRepository _registryRepository;

  MqttServerClient? _client;
  StreamSubscription<List<MqttReceivedMessage<MqttMessage>>>?
  _updatesSubscription;

  SensoraConnectionState connectionState = SensoraConnectionState.disconnected;
  String? errorMessage;

  List<SensorDefinition> _sensors = const [];
  final Map<String, List<SensorDefinition>> _sensorByTopic = {};
  final Map<String, double> _values = {};
  final Map<String, DateTime> _updatedAt = {};
  final Map<String, List<SensorReading>> _memoryHistory = {};

  List<SensorDefinition> get sensors => _sensors;

  double? valueFor(SensorDefinition sensor) => _values[sensor.id];

  DateTime? updatedAtFor(SensorDefinition sensor) => _updatedAt[sensor.id];

  List<SensorReading> historyFor(SensorDefinition sensor) =>
      List.unmodifiable(_memoryHistory[sensor.id] ?? const []);

  Future<void> connect() async {
    if (connectionState == SensoraConnectionState.connecting ||
        connectionState == SensoraConnectionState.connected) {
      return;
    }

    connectionState = SensoraConnectionState.connecting;
    errorMessage = null;
    notifyListeners();

    try {
      final sensors = await _registryRepository.fetchActiveSensors();
      _installRegistry(sensors);

      final credentials = await _credentialsRepository.fetch();

      final suffix = DateTime.now().millisecondsSinceEpoch.toString();
      final clientId = 'sensora_${suffix.substring(suffix.length - 8)}';

      final client =
          MqttServerClient.withPort(
              credentials.host,
              clientId,
              credentials.port,
            )
            ..secure = true
            ..securityContext = SecurityContext.defaultContext
            ..keepAlivePeriod = 30
            ..connectTimeoutPeriod = 8000
            ..autoReconnect = true
            ..resubscribeOnAutoReconnect = true
            ..logging(on: false);

      client.connectionMessage = MqttConnectMessage()
          .withClientIdentifier(clientId)
          .startClean()
          .withWillQos(MqttQos.atMostOnce);

      client.onConnected = () {
        debugPrint(
          '[MQTT] Conectado a ${credentials.host}:${credentials.port}',
        );
        connectionState = SensoraConnectionState.connected;
        errorMessage = null;
        notifyListeners();
      };

      client.onDisconnected = () {
        debugPrint('[MQTT] Desconectado do broker');
        if (connectionState == SensoraConnectionState.error) return;
        connectionState = SensoraConnectionState.disconnected;
        notifyListeners();
      };

      client.onAutoReconnect = () {
        debugPrint('[MQTT] Tentando reconectar automaticamente...');
        connectionState = SensoraConnectionState.connecting;
        notifyListeners();
      };

      client.onAutoReconnected = () {
        debugPrint('[MQTT] Reconexão automática concluída');
        connectionState = SensoraConnectionState.connected;
        errorMessage = null;
        notifyListeners();
      };

      _client = client;

      debugPrint(
        '[MQTT] Conectando a ${credentials.host}:${credentials.port} '
        '(TLS, ${_sensors.length} sensores cadastrados)',
      );

      final status = await client.connect(
        credentials.username,
        credentials.password,
      );

      if (status?.state != MqttConnectionState.connected) {
        throw StateError(
          'EMQX recusou a conexão: '
          '${status?.returnCode ?? 'sem código de retorno'}',
        );
      }

      for (final topic in _sensorByTopic.keys) {
        client.subscribe(topic, MqttQos.atMostOnce);
        debugPrint('[MQTT] Subscribe: $topic');
      }

      await _updatesSubscription?.cancel();
      _updatesSubscription = client.updates?.listen(_handleMessages);

      connectionState = SensoraConnectionState.connected;
      notifyListeners();
    } catch (error) {
      debugPrint('[MQTT] Falha na conexão: $error');
      _client?.disconnect();
      _client = null;
      connectionState = SensoraConnectionState.error;
      errorMessage = _friendlyError(error);
      notifyListeners();
    }
  }

  void _installRegistry(List<SensorDefinition> sensors) {
    _sensors = List.unmodifiable(sensors);
    _sensorByTopic.clear();
    for (final sensor in sensors) {
      if (sensor.topicSuffix.isEmpty) continue;
      _sensorByTopic.putIfAbsent(sensor.liveTopic, () => []).add(sensor);
    }
    notifyListeners();
  }

  // Aceita tanto numeros simples nos topicos /temperatura, /umidade,
  // quanto JSON em /telemetria (ex.: {"distance": 42.7}).
  // A chave e definida individualmente em sensors.telemetry_key.
  void _handleMessages(List<MqttReceivedMessage<MqttMessage>> messages) {
    var changed = false;
    for (final event in messages) {
      final message = event.payload;
      if (message is! MqttPublishMessage) continue;
      final topicSensors = _sensorByTopic[event.topic];
      if (topicSensors == null || topicSensors.isEmpty) continue;
      final payload = MqttPublishPayload.bytesToStringAsString(
        message.payload.message,
      ).trim();

      final decoded = MqttPayloadParser.tryParse(payload);
      if (decoded == null) continue;

      for (final sensor in topicSensors) {
        final value = decoded.valueFor(sensor.telemetryKey);
        if (value == null) continue;
        final now = DateTime.now();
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
    }
    if (changed) notifyListeners();
  }

  String _friendlyError(Object error) {
    final raw = error.toString();
    if (raw.contains('mqtt-session')) {
      return 'Não foi possível obter a credencial MQTT desta conta. '
          'Verifique o provisionamento da v7. Detalhe: $raw';
    }
    if (raw.contains('sensors') || raw.contains('devices')) {
      return 'Não foi possível carregar o cadastro de dispositivos/sensores. '
          'Execute a migração multi-device da v7.3. Detalhe: $raw';
    }
    return 'Não foi possível conectar ao EMQX: $raw';
  }

  Future<void> reconnect() async {
    disconnect(notify: false);
    await connect();
  }

  void disconnect({bool notify = true}) {
    _updatesSubscription?.cancel();
    _updatesSubscription = null;
    _client?.disconnect();
    _client = null;
    connectionState = SensoraConnectionState.disconnected;
    if (notify) notifyListeners();
  }

  @override
  void dispose() {
    _updatesSubscription?.cancel();
    _client?.disconnect();
    super.dispose();
  }
}
