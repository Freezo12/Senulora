import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

import '../models/sensor_definition.dart';
import '../models/sensor_reading.dart';
import '../supabase/sensor_registry_repository.dart';
import 'mqtt_connection_epoch.dart';
import 'mqtt_credentials_repository.dart';
import 'mqtt_sensor_readings_store.dart';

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

  final MqttSensorReadingsStore _readings = MqttSensorReadingsStore();
  final MqttConnectionEpoch _connectionEpoch = MqttConnectionEpoch();

  List<SensorDefinition> get sensors => _readings.sensors;

  double? valueFor(SensorDefinition sensor) => _readings.valueFor(sensor);

  DateTime? updatedAtFor(SensorDefinition sensor) =>
      _readings.updatedAtFor(sensor);

  List<SensorReading> historyFor(SensorDefinition sensor) =>
      _readings.historyFor(sensor);

  Future<void> connect() async {
    if (connectionState == SensoraConnectionState.connecting ||
        connectionState == SensoraConnectionState.connected) {
      return;
    }

    final epoch = _connectionEpoch.begin();
    connectionState = SensoraConnectionState.connecting;
    errorMessage = null;
    notifyListeners();

    try {
      final sensors = await _registryRepository.fetchActiveSensors();
      if (!_connectionEpoch.isCurrent(epoch)) return;
      _readings.installRegistry(sensors);
      notifyListeners();

      final credentials = await _credentialsRepository.fetch();
      if (!_connectionEpoch.isCurrent(epoch)) return;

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
        if (!_connectionEpoch.isCurrent(epoch)) return;
        debugPrint(
          '[MQTT] Conectado a ${credentials.host}:${credentials.port}',
        );
        connectionState = SensoraConnectionState.connected;
        errorMessage = null;
        notifyListeners();
      };

      client.onDisconnected = () {
        if (!_connectionEpoch.isCurrent(epoch)) return;
        debugPrint('[MQTT] Desconectado do broker');
        if (connectionState == SensoraConnectionState.error) return;
        connectionState = SensoraConnectionState.disconnected;
        notifyListeners();
      };

      client.onAutoReconnect = () {
        if (!_connectionEpoch.isCurrent(epoch)) return;
        debugPrint('[MQTT] Tentando reconectar automaticamente...');
        connectionState = SensoraConnectionState.connecting;
        notifyListeners();
      };

      client.onAutoReconnected = () {
        if (!_connectionEpoch.isCurrent(epoch)) return;
        debugPrint('[MQTT] Reconexão automática concluída');
        connectionState = SensoraConnectionState.connected;
        errorMessage = null;
        notifyListeners();
      };

      _client = client;

      debugPrint(
        '[MQTT] Conectando a ${credentials.host}:${credentials.port} '
        '(TLS, ${_readings.sensors.length} sensores cadastrados)',
      );

      final status = await client.connect(
        credentials.username,
        credentials.password,
      );
      if (!_connectionEpoch.isCurrent(epoch)) {
        client.disconnect();
        return;
      }

      if (status?.state != MqttConnectionState.connected) {
        throw StateError(
          'EMQX recusou a conexão: '
          '${status?.returnCode ?? 'sem código de retorno'}',
        );
      }

      for (final topic in _readings.topics) {
        client.subscribe(topic, MqttQos.atMostOnce);
        debugPrint('[MQTT] Subscribe: $topic');
      }

      await _updatesSubscription?.cancel();
      if (!_connectionEpoch.isCurrent(epoch)) {
        client.disconnect();
        return;
      }
      _updatesSubscription = client.updates?.listen((messages) {
        if (_connectionEpoch.isCurrent(epoch)) _handleMessages(messages);
      });

      connectionState = SensoraConnectionState.connected;
      notifyListeners();
    } catch (error) {
      if (!_connectionEpoch.isCurrent(epoch)) return;
      debugPrint('[MQTT] Falha na conexão: $error');
      _client?.disconnect();
      _client = null;
      connectionState = SensoraConnectionState.error;
      errorMessage = _friendlyError(error);
      notifyListeners();
    }
  }

  // Somente adapta o formato de transporte do mqtt_client para o store.
  void _handleMessages(List<MqttReceivedMessage<MqttMessage>> messages) {
    var changed = false;
    for (final event in messages) {
      final message = event.payload;
      if (message is! MqttPublishMessage) continue;
      final payload = MqttPublishPayload.bytesToStringAsString(
        message.payload.message,
      );
      if (_readings.addMessage(event.topic, payload)) changed = true;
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

  /// Separa a sessao MQTT de uma conta da seguinte.
  /// Mantem [disconnect] inalterado para reconexoes de rede.
  void resetForAccountTransition({bool notify = true}) {
    disconnect(notify: false);
    _readings.clearForAccountTransition();
    errorMessage = null;
    if (notify) notifyListeners();
  }

  void disconnect({bool notify = true}) {
    _connectionEpoch.invalidate();
    _updatesSubscription?.cancel();
    _updatesSubscription = null;
    _client?.disconnect();
    _client = null;
    connectionState = SensoraConnectionState.disconnected;
    if (notify) notifyListeners();
  }

  @override
  void dispose() {
    _connectionEpoch.invalidate();
    _updatesSubscription?.cancel();
    _client?.disconnect();
    super.dispose();
  }
}
