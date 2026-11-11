/// Invalida continuacoes assincronas de conexoes MQTT antigas.
///
/// Depois de logout, desconexao ou dispose, qualquer connect() anterior
/// que terminar uma operacao de rede deve descartar seu resultado.
class MqttConnectionEpoch {
  int _value = 0;

  int begin() => ++_value;

  bool isCurrent(int epoch) => epoch == _value;

  void invalidate() {
    _value++;
  }
}
