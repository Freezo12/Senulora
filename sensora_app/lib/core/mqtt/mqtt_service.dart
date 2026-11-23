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
import 'mqtt_credentials_error.dart';
import 'mqtt_sensor_readings_store.dart';

enum SensoraConnectionState {
  disconnected,
  connecting,
  connected,
  configurationPending,
  configurationReview,
  error,
}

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

  // Impede respostas antigas do Supabase de sobrescreverem um catálogo
  // mais recente (ou de outra sessão após logout/reconexão).
  int _catalogRequest = 0;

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
      final catalogRequest = ++_catalogRequest;
      final sensors = await _registryRepository.fetchActiveSensors();
      if (!_connectionEpoch.isCurrent(epoch)) return;
      // Uma atualização mais nova do catálogo pode ter ocorrido enquanto
      // a conexão aguardava o Supabase; nesse caso não a sobrescrevemos.
      if (catalogRequest == _catalogRequest) {
        _readings.installRegistry(sensors);
        notifyListeners();
      }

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
        if (connectionState == SensoraConnectionState.error ||
            connectionState == SensoraConnectionState.configurationPending ||
            connectionState == SensoraConnectionState.configurationReview) {
          return;
        }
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
      // Registra somente a categoria, nunca senhas ou corpo da resposta.
      debugPrint('[MQTT] Falha na conexão (${error.runtimeType})');
      _client?.disconnect();
      _client = null;
      if (error is MqttCredentialsNotConfiguredException) {
        connectionState = SensoraConnectionState.configurationPending;
      } else if (error is MqttCredentialsRequestException &&
          error.status == 400) {
        // Um 400 isolado nao comprova ausencia de credenciais.
        connectionState = SensoraConnectionState.configurationReview;
      } else {
        connectionState = SensoraConnectionState.error;
      }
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

  /// Atualiza os cards de Visão Geral/Análises SEM reiniciar a sessão MQTT.
  /// Usa apenas sensores de dispositivos ativos e autorizados no Supabase.
  /// Dados históricos e leituras em memória são mantidos por sensor.id.
  Future<void> refreshSensorCatalog() async {
    final request = ++_catalogRequest;
    final sensors = await _registryRepository.fetchActiveSensors();
    if (request != _catalogRequest) return; // logout ou pedido mais recente

    final before = _readings.topics.toSet();
    _readings.installRegistry(sensors);
    final after = _readings.topics.toSet();

    final client = _client;
    if (client != null &&
        client.connectionStatus?.state == MqttConnectionState.connected) {
      for (final topic in before.difference(after)) {
        try {
          client.unsubscribe(topic);
          debugPrint('[MQTT] Unsubscribe: $topic');
        } catch (error) {
          debugPrint('[MQTT] Falha ao cancelar tópico $topic: $error');
        }
      }
      for (final topic in after.difference(before)) {
        try {
          client.subscribe(topic, MqttQos.atMostOnce);
          debugPrint('[MQTT] Subscribe (cadastro atualizado): $topic');
        } catch (error) {
          debugPrint('[MQTT] Falha ao assinar tópico $topic: $error');
        }
      }
    }
    notifyListeners();
  }

  String _friendlyError(Object error) {
    if (error is MqttCredentialsNotConfiguredException) {
      return 'Conexão MQTT ainda não configurada. Sua conta está ativa, '
          'mas as credenciais do broker ainda não foram vinculadas. '
          'Solicite ao administrador a configuração no EMQX e no Senulora. '
          'Você pode continuar utilizando as funções disponíveis.';
    }
    if (error is MqttCredentialsMissingSessionException) {
      return 'Não foi possível verificar sua sessão. Entre na conta novamente.';
    }
    if (error is MqttCredentialsInvalidResponseException) {
      return 'O servidor retornou uma configuração MQTT incompleta. '
          'Solicite ao administrador uma revisão das credenciais.';
    }
    if (error is MqttCredentialsRequestException) {
      if (error.status == 400) {
        return 'Não foi possível disponibilizar o MQTT para esta conta. '
            'Se ela é nova, verifique com o administrador se as credenciais '
            'já foram vinculadas no EMQX e no Senulora. '
            'Você pode continuar usando as funções disponíveis.';
      }
      if (error.status == 401) {
        return 'Sua sessão não foi autorizada para obter credenciais MQTT. '
            'Entre novamente na conta.';
      }
      if (error.status == 403) {
        return 'Sua conta não tem autorização para obter credenciais MQTT. '
            'Solicite a revisão das permissões ao administrador.';
      }
      if (error.status == 429 || error.status >= 500 || error.status <= 0) {
        return 'O serviço de credenciais MQTT está temporariamente indisponível. '
            'Tente novamente mais tarde.';
      }
      return 'Não foi possível verificar a configuração MQTT da sua conta. '
          'Tente novamente ou contate o administrador.';
    }
    if (error is SocketException || error is TimeoutException) {
      return 'Não foi possível conectar ao broker MQTT. '
          'Verifique sua conexão com a internet e tente novamente.';
    }
    return 'A conexão MQTT não pôde ser iniciada. '
        'Tente novamente ou solicite uma verificação ao administrador.';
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
    _catalogRequest++; // ignora fetch de catálogo em voo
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
    _catalogRequest++;
    _connectionEpoch.invalidate();
    _updatesSubscription?.cancel();
    _client?.disconnect();
    super.dispose();
  }
}
