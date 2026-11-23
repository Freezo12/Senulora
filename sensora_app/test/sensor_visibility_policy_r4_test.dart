import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/models/sensor_visibility_policy.dart';

void main() {
  test('sem escopo explícito continua mostrando sensores legados', () {
    expect(SensorVisibilityPolicy.canShow({}, 'esp', 'temp'), isTrue);
  });
  test('viewer com apenas temperatura não vê umidade', () {
    final scopes = <String, Set<String>>{'esp': {'temp'}};
    expect(SensorVisibilityPolicy.canShow(scopes, 'esp', 'temp'), isTrue);
    expect(SensorVisibilityPolicy.canShow(scopes, 'esp', 'hum'), isFalse);
    expect(SensorVisibilityPolicy.canShow(scopes, 'outra', 'solo'), isTrue);
  });
  test('escopo explicitamente vazio não mostra sensores daquela ESP32', () {
    expect(SensorVisibilityPolicy.canShow({'esp': <String>{}}, 'esp', 'temp'), isFalse);
  });
}
