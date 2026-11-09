import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/models/sensor_reading.dart';

void main() {
  test('SensorReading mantém valor e timestamp', () {
    final timestamp = DateTime(2026, 11, 1, 12, 30);
    final reading = SensorReading(value: 26.5, timestamp: timestamp);

    expect(reading.value, 26.5);
    expect(reading.timestamp, timestamp);
  });
}
