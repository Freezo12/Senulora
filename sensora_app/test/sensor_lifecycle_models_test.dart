import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/supabase/sensor_lifecycle_repository.dart';

void main() {
  test('interpreta sensor ativo sem perder a identidade historica', () {
    final sensor = LifecycleSensor.fromMap({
      'id': 'sensor-1',
      'sensor_type': 'temperature',
      'display_name': 'Temperatura',
      'topic_suffix': 'temperatura',
      'is_active': true,
    });
    expect(sensor.id, 'sensor-1');
    expect(sensor.sensorType, 'temperature');
    expect(sensor.active, isTrue);
    expect(sensor.toAdminMap()['topic_suffix'], 'temperatura');
  });

  test('sensor temporariamente desativado nao e removido', () {
    final sensor = LifecycleSensor.fromMap({
      'id': 'sensor-2',
      'sensor_type': 'humidity',
      'display_name': 'Umidade',
      'topic_suffix': 'umidade',
      'is_active': false,
    });
    expect(sensor.active, isFalse);
    expect(sensor.sensorType, 'humidity');
  });
}
