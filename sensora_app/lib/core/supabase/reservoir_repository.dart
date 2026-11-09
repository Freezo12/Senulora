import 'package:supabase_flutter/supabase_flutter.dart';

import '../reservoir/reservoir_math.dart';

class ReservoirRepository {
  ReservoirRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<ReservoirGeometry?> getGeometry(String deviceId) async {
    final result = await _client
        .from('reservoir_configs')
        .select(
          'shape, height_cm, sensor_to_bottom_cm, width_cm, length_cm, '
          'diameter_cm, bottom_diameter_cm, top_diameter_cm, cone_tip_up',
        )
        .eq('device_id', deviceId)
        .maybeSingle();
    if (result == null) return null;
    final shape = ReservoirShape.values.byName(result['shape'] as String);
    return ReservoirGeometry(
      shape: shape,
      heightCm: (result['height_cm'] as num).toDouble(),
      sensorToBottomCm: (result['sensor_to_bottom_cm'] as num).toDouble(),
      widthCm: (result['width_cm'] as num?)?.toDouble(),
      lengthCm: (result['length_cm'] as num?)?.toDouble(),
      diameterCm: (result['diameter_cm'] as num?)?.toDouble(),
      bottomDiameterCm: (result['bottom_diameter_cm'] as num?)?.toDouble(),
      topDiameterCm: (result['top_diameter_cm'] as num?)?.toDouble(),
      coneTipUp: result['cone_tip_up'] == true,
    );
  }

  Future<bool> canManage(String deviceId) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return false;
    final result = await _client
        .from('device_access')
        .select('role')
        .eq('device_id', deviceId)
        .eq('user_id', uid)
        .maybeSingle();
    return result?['role'] == 'manager';
  }

  Future<void> saveGeometry(String deviceId, ReservoirGeometry geometry) async {
    if (!geometry.isValid) throw ArgumentError('Dimensoes invalidas');
    await _client.from('reservoir_configs').upsert({
      'device_id': deviceId,
      'shape': geometry.shape.name,
      'height_cm': geometry.heightCm,
      'sensor_to_bottom_cm': geometry.sensorToBottomCm,
      'width_cm': geometry.widthCm,
      'length_cm': geometry.lengthCm,
      'diameter_cm': geometry.diameterCm,
      'bottom_diameter_cm': geometry.bottomDiameterCm,
      'top_diameter_cm': geometry.topDiameterCm,
      'cone_tip_up': geometry.coneTipUp,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'device_id');
  }

  Future<List<DistanceSample>> getRecentDistances(String deviceId) async {
    final now = DateTime.now().toUtc();
    final since = now.subtract(DistanceAverager.window);
    final rows = await _client
        .from('sensor_readings')
        .select('value, measured_at')
        .eq('device_id', deviceId)
        .eq('sensor_type', 'distance')
        .gte('measured_at', since.toIso8601String())
        .lte('measured_at', now.toIso8601String())
        .order('measured_at', ascending: false)
        .limit(100);
    return rows.map((row) {
      return DistanceSample(
        valueCm: (row['value'] as num).toDouble(),
        measuredAt: DateTime.parse(row['measured_at'] as String).toUtc(),
      );
    }).toList();
  }
}
