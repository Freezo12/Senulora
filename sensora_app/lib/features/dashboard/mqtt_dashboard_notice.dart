import '../../core/mqtt/mqtt_service.dart';

/// Politica visual da Visao Geral. Nunca infere credenciais ausentes a partir
/// de um HTTP 400 generico: somente o estado confirmado pelo servico e usado.
enum DashboardMqttNotice {
  none,
  setupPending,
  setupReview,
  connectionUnavailable,
  connectionToReview,
  readyWithoutSensors,
}

DashboardMqttNotice dashboardMqttNotice({
  required SensoraConnectionState state,
  required bool hasSensors,
}) {
  if (!hasSensors && state == SensoraConnectionState.connected) {
    return DashboardMqttNotice.readyWithoutSensors;
  }
  return switch (state) {
    SensoraConnectionState.configurationPending =>
      DashboardMqttNotice.setupPending,
    SensoraConnectionState.configurationReview =>
      DashboardMqttNotice.setupReview,
    SensoraConnectionState.error => hasSensors
        ? DashboardMqttNotice.connectionUnavailable
        : DashboardMqttNotice.connectionToReview,
    _ => DashboardMqttNotice.none,
  };
}

bool isMqttIssueNotice(DashboardMqttNotice notice) =>
    notice == DashboardMqttNotice.setupPending ||
    notice == DashboardMqttNotice.setupReview ||
    notice == DashboardMqttNotice.connectionUnavailable ||
    notice == DashboardMqttNotice.connectionToReview;

bool isMqttInformativeNotice(DashboardMqttNotice notice) =>
    notice == DashboardMqttNotice.setupPending ||
    notice == DashboardMqttNotice.setupReview ||
    notice == DashboardMqttNotice.connectionToReview;
