import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/mqtt/mqtt_credentials_error.dart';

void main() {
  group('Classificação segura de erro mqtt-session', () {
    test('400 com codigo explicito indica configuracao pendente', () {
      final error = MqttCredentialsError.fromHttp(
        400,
        {'error': 'mqtt_credentials_not_found'},
      );
      expect(error, isA<MqttCredentialsNotConfiguredException>());
    });

    test('404 com codigo explicito indica configuracao pendente', () {
      final error = MqttCredentialsError.fromHttp(
        404,
        {'code': 'mqtt-not-provisioned'},
      );
      expect(error, isA<MqttCredentialsNotConfiguredException>());
    });

    test('400 generico NAO comprova falta de credenciais', () {
      final error = MqttCredentialsError.fromHttp(
        400,
        {'error': 'invalid_request'},
      );
      expect(error, isA<MqttCredentialsRequestException>());
      expect((error as MqttCredentialsRequestException).status, 400);
    });

    test('403 nao e confundido com configuracao pendente', () {
      final error = MqttCredentialsError.fromHttp(
        403,
        {'error': 'mqtt_credentials_not_found'},
      );
      expect(error, isA<MqttCredentialsRequestException>());
      expect((error as MqttCredentialsRequestException).status, 403);
    });

    test('500 nao e confundido com configuracao pendente', () {
      final error = MqttCredentialsError.fromHttp(
        500,
        {'error': 'mqtt_credentials_not_found'},
      );
      expect(error, isA<MqttCredentialsRequestException>());
      expect((error as MqttCredentialsRequestException).status, 500);
    });

    test('mensagem generica nao e interpretada como codigo', () {
      final error = MqttCredentialsError.fromHttp(
        400,
        {'message': 'Bad Request'},
      );
      expect(error, isA<MqttCredentialsRequestException>());
    });
  });
}
