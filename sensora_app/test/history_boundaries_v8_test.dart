import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/analytics/history_gap_policy.dart';

void main() {
  final start = DateTime.utc(2026, 11, 11, 8);

  test('lacuna inicia somente apos tres buckets completos', () {
    expect(hasHistoryGap(start, start.add(const Duration(minutes: 15)), 5), isFalse);
    expect(hasHistoryGap(start, start.add(const Duration(minutes: 15, seconds: 1)), 5), isTrue);
  });

  test('bucket nulo ou negativo e rejeitado', () {
    expect(() => hasHistoryGap(start, start, 0), throwsArgumentError);
    expect(() => hasHistoryGap(start, start, -1), throwsArgumentError);
    expect(
      () => splitHistorySegments<DateTime>(
        [start],
        timestampOf: (date) => date,
        bucketMinutes: 0,
      ),
      throwsArgumentError,
    );
  });

  test('segmentacao preserva pontos e ordem sem inventar leituras', () {
    final readings = [
      start,
      start.add(const Duration(minutes: 5)),
      start.add(const Duration(hours: 9)),
      start.add(const Duration(hours: 9, minutes: 5)),
    ];
    final parts = splitHistorySegments<DateTime>(
      readings,
      timestampOf: (date) => date,
      bucketMinutes: 5,
    );
    expect(parts.map((part) => part.length).toList(), [2, 2]);
    expect(parts.expand((part) => part).toList(), readings);
  });

  test('uma unica leitura forma um unico segmento', () {
    final parts = splitHistorySegments<DateTime>(
      [start],
      timestampOf: (date) => date,
      bucketMinutes: 30,
    );
    expect(parts.length, 1);
    expect(parts.single.single, start);
  });
}
