import 'dart:convert';

/// Interpreta uma publicacao MQTT ja convertida em texto.
///
/// Mantem a compatibilidade com valores simples (ex.: "23,5") e com
/// mensagens JSON em /telemetria (ex.: {"distance": 42.7}).
/// Os nomes dos campos JSON continuam definidos por telemetry_key.
final class MqttPayloadParser {
  MqttPayloadParser._(this._payload, this._fields);

  final String _payload;
  final Map<String, dynamic>? _fields;

  /// Retorna null somente quando a mensagem aparenta ser JSON mas e invalida.
  static MqttPayloadParser? tryParse(String payload) {
    Map<String, dynamic>? fields;
    if (payload.startsWith('{')) {
      try {
        final parsed = jsonDecode(payload);
        if (parsed is Map<String, dynamic>) fields = parsed;
      } catch (_) {
        return null;
      }
    }
    return MqttPayloadParser._(payload, fields);
  }

  double? valueFor(String telemetryKey) {
    final raw = _fields == null ? _payload : _fields[telemetryKey];
    final value = raw is num
        ? raw.toDouble()
        : double.tryParse(raw?.toString().replaceAll(',', '.') ?? '');
    if (value == null || !value.isFinite) return null;
    return value;
  }
}
