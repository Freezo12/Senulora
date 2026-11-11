import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/mqtt/mqtt_payload_parser.dart';

void main() {
  group('Contrato MQTT: valores individuais', () {
    test('numero decimal em texto permanece aceito', () {
      final payload = MqttPayloadParser.tryParse('26.4');
      expect(payload, isNotNull);
      expect(payload!.valueFor('temperature'), 26.4);
    });

    test('numeros com virgula e negativos continuam convertidos', () {
      final payload = MqttPayloadParser.tryParse('-2,5')!;
      expect(payload.valueFor('temperature'), -2.5);
    });

    test('texto e valores nao finitos nao produzem leituras', () {
      for (final input in ['sem dados', '', 'NaN', 'Infinity', '-Infinity']) {
        expect(MqttPayloadParser.tryParse(input)!.valueFor('distance'), isNull);
      }
    });
  });

  group('Contrato MQTT: JSON de telemetria', () {
    test('uma mensagem pode conter mais de um sensor', () {
      final payload = MqttPayloadParser.tryParse(
        '{"temperature": 24, "humidity": "54,5", "distance": 31.2}',
      )!;
      expect(payload.valueFor('temperature'), 24.0);
      expect(payload.valueFor('humidity'), 54.5);
      expect(payload.valueFor('distance'), 31.2);
    });

    test('telemetry_key ausente nao usa o valor de outro sensor', () {
      final payload = MqttPayloadParser.tryParse('{"temperature": 28}')!;
      expect(payload.valueFor('distance'), isNull);
    });

    test('JSON malformado e descartado por inteiro', () {
      expect(MqttPayloadParser.tryParse('{"distance":'), isNull);
    });

    test('booleano e null nao viram valores numericos', () {
      final payload = MqttPayloadParser.tryParse(
        '{"distance": true, "temperature": null}',
      )!;
      expect(payload.valueFor('distance'), isNull);
      expect(payload.valueFor('temperature'), isNull);
    });
  });
}
