import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/mqtt/mqtt_connection_epoch.dart';

void main() {
  test('uma conexao iniciada e reconhecida como atual', () {
    final epoch = MqttConnectionEpoch();
    final active = epoch.begin();
    expect(epoch.isCurrent(active), isTrue);
  });

  test('logout invalida uma conexao ainda aguardando resposta', () {
    final epoch = MqttConnectionEpoch();
    final pending = epoch.begin();
    epoch.invalidate();
    expect(epoch.isCurrent(pending), isFalse);
  });

  test('reconectar nunca reativa callbacks da conexao antiga', () {
    final epoch = MqttConnectionEpoch();
    final first = epoch.begin();
    epoch.invalidate();
    final second = epoch.begin();
    expect(epoch.isCurrent(first), isFalse);
    expect(epoch.isCurrent(second), isTrue);
  });

  test('uma nova tentativa substitui continuacoes anteriores', () {
    final epoch = MqttConnectionEpoch();
    final old = epoch.begin();
    final current = epoch.begin();
    expect(epoch.isCurrent(old), isFalse);
    expect(epoch.isCurrent(current), isTrue);
  });
}
