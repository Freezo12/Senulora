import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/supabase/admin_operations_repository.dart';

void main() {
  test('usuario convidado nao precisa ter credencial MQTT para aparecer', () {
    final account = ManagedAccount.fromMap({
      'id': 'a', 'email': 'exemplo@dominio.com',
    });
    expect(account.email, 'exemplo@dominio.com');
    expect(account.mqttUsername, '');
  });
  test('conta existente apresenta o login MQTT sem senha', () {
    final account = ManagedAccount.fromMap({
      'id': 'b', 'email': 'outra@dominio.com', 'mqtt_username': 'mqtt_usuario_b',
    });
    expect(account.mqttUsername, 'mqtt_usuario_b');
  });
  test('sensor desativado permanece no cadastro administrativo', () {
    final sensor = ManagedSensor.fromMap({
      'id': 's1', 'display_name': 'Umidade',
      'topic_suffix': 'telemetria', 'is_active': false,
    });
    expect(sensor.active, false);
    expect(sensor.topicSuffix, 'telemetria');
  });
  test('sensor ativo e reconhecido como ativo', () {
    expect(ManagedSensor.fromMap({'is_active': true}).active, true);
  });
}
