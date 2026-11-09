import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/sensor_definition.dart';
import '../models/sensor_reading.dart';
import 'supabase_value_parser.dart';

class SensorHistorySnapshot {
  const SensorHistorySnapshot({
    this.readings = const [],
    this.minValue,
    this.avgValue,
    this.maxValue,
    this.sampleCount = 0,
    this.bucketMinutes = 1,
  });

  final List<SensorReading> readings;
  final double? minValue;
  final double? avgValue;
  final double? maxValue;
  final int sampleCount;
  final int bucketMinutes;

  bool get hasData => readings.isNotEmpty;
}

class SensorHistoryRepository {
  SensorHistoryRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<SensorHistorySnapshot> fetchHistory({
    required SensorDefinition sensor,
    required Duration period,
  }) async {
    final bucketMinutes = _bucketMinutesFor(period);

    dynamic result;
    try {
      result = await _client.rpc(
        'sensor_history',
        params: {
          'p_device_id': sensor.deviceId,
          'p_sensor_type': sensor.sensorType,
          'p_period_minutes': period.inMinutes,
          'p_bucket_minutes': bucketMinutes,
        },
      );
    } on PostgrestException catch (error) {
      if (error.code == 'PGRST202' ||
          error.message.toLowerCase().contains('sensor_history')) {
        throw StateError(
          'A função sensor_history ainda não existe no Supabase. '
          'Execute o SQL da v6 antes de usar os gráficos.',
        );
      }
      rethrow;
    }

    if (result is! List) {
      return SensorHistorySnapshot(bucketMinutes: bucketMinutes);
    }

    final readings = <SensorReading>[];
    double? minValue;
    double? avgValue;
    double? maxValue;
    var sampleCount = 0;

    for (final rawRow in result) {
      if (rawRow is! Map) continue;

      final row = Map<String, dynamic>.from(rawRow);
      final rawValue = row['value'];
      final rawTime = row['measured_at'];

      if (rawValue is num && rawTime is String) {
        readings.add(
          SensorReading(
            value: rawValue.toDouble(),
            timestamp: DateTime.parse(rawTime).toLocal(),
          ),
        );
      }

      minValue ??= SupabaseValueParser.asDouble(row['min_value']);
      avgValue ??= SupabaseValueParser.asDouble(row['avg_value']);
      maxValue ??= SupabaseValueParser.asDouble(row['max_value']);
      sampleCount = SupabaseValueParser.asInt(row['sample_count']) ?? sampleCount;
    }

    return SensorHistorySnapshot(
      readings: List.unmodifiable(readings),
      minValue: minValue,
      avgValue: avgValue,
      maxValue: maxValue,
      sampleCount: sampleCount,
      bucketMinutes: bucketMinutes,
    );
  }

  int _bucketMinutesFor(Duration period) {
    if (period <= const Duration(hours: 6)) return 1;
    if (period <= const Duration(hours: 24)) return 5;
    if (period <= const Duration(days: 7)) return 30;
    return 120;
  }

  // Mantido para compatibilidade com o fluxo de logout da v7.1.1.
  void clearDeviceCache() {}
}
