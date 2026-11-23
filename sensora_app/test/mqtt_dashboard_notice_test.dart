import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/mqtt/mqtt_service.dart';
import 'package:sensora/features/dashboard/mqtt_dashboard_notice.dart';

void main() {
  group('Avisos de configuração MQTT no dashboard', () {
    test('broker conectado sem sensores mostra conta pronta (azul)', () {
      expect(
        dashboardMqttNotice(
          state: SensoraConnectionState.connected,
          hasSensors: false,
        ),
        DashboardMqttNotice.readyWithoutSensors,
      );
    });

    test('broker conectado com sensores nao mostra conta pronta', () {
      expect(
        dashboardMqttNotice(
          state: SensoraConnectionState.connected,
          hasSensors: true,
        ),
        DashboardMqttNotice.none,
      );
    });

    test('credenciais ausentes comprovadas usam aviso roxo', () {
      final notice = dashboardMqttNotice(
        state: SensoraConnectionState.configurationPending,
        hasSensors: false,
      );
      expect(notice, DashboardMqttNotice.setupPending);
      expect(isMqttInformativeNotice(notice), isTrue);
    });

    test('HTTP 400 inconclusivo nao e tratado como conta pronta', () {
      final notice = dashboardMqttNotice(
        state: SensoraConnectionState.configurationReview,
        hasSensors: false,
      );
      expect(notice, DashboardMqttNotice.setupReview);
      expect(isMqttInformativeNotice(notice), isTrue);
    });

    test('falha MQTT sem sensores usa aviso roxo sem afirmar causa', () {
      final notice = dashboardMqttNotice(
        state: SensoraConnectionState.error,
        hasSensors: false,
      );
      expect(notice, DashboardMqttNotice.connectionToReview);
      expect(isMqttInformativeNotice(notice), isTrue);
    });

    test('falha MQTT com sensores permanece erro real, nao aviso azul', () {
      final notice = dashboardMqttNotice(
        state: SensoraConnectionState.error,
        hasSensors: true,
      );
      expect(notice, DashboardMqttNotice.connectionUnavailable);
      expect(isMqttInformativeNotice(notice), isFalse);
    });

    test('durante conexao nao anuncia conta pronta', () {
      expect(
        dashboardMqttNotice(
          state: SensoraConnectionState.connecting,
          hasSensors: false,
        ),
        DashboardMqttNotice.none,
      );
    });
  });
}
