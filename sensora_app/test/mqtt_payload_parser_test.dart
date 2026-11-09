import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/mqtt/mqtt_payload_parser.dart';

void main() {
  test('topico individual continua aceitando numero simples', () {
    final message = MqttPayloadParser.tryParse('23.5')!;
    expect(message.valueFor('temperature'), 23.5);
  });

  test('mantem suporte a decimal com virgula', () {
    final message = MqttPayloadParser.tryParse('42,7')!;
    expect(message.valueFor('distance'), 42.7);
  });

  test('telemetria JSON aceita campos de sensores distintos', () {
    final message = MqttPayloadParser.tryParse(
      '{"temperature": 25.1, "humidity": 54, "distance": 31.6}',
    )!;
    expect(message.valueFor('temperature'), 25.1);
    expect(message.valueFor('humidity'), 54);
    expect(message.valueFor('distance'), 31.6);
  });

  test('JSON com numero expresso em string segue aceito', () {
    final message = MqttPayloadParser.tryParse('{"distance": "30,4"}')!;
    expect(message.valueFor('distance'), 30.4);
  });

  test('chave de telemetria ausente nao gera medicao', () {
    final message = MqttPayloadParser.tryParse('{"temperature": 25.1}')!;
    expect(message.valueFor('distance'), isNull);
  });

  test('JSON malformado e descartado', () {
    expect(MqttPayloadParser.tryParse('{"distance": 30'), isNull);
  });

  test('NaN e infinito nao sao aceitos', () {
    expect(MqttPayloadParser.tryParse('NaN')!.valueFor('distance'), isNull);
    expect(MqttPayloadParser.tryParse('Infinity')!.valueFor('distance'), isNull);
  });

  test('texto nao numerico nao gera medicao', () {
    expect(MqttPayloadParser.tryParse('offline')!.valueFor('distance'), isNull);
  });
}
