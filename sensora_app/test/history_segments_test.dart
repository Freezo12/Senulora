import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/analytics/history_gap_policy.dart';

void main() {
  test('24h: desliga por horas e separa sem inventar pontos', () {
    final start = DateTime.utc(2026, 11, 3, 8);
    final samples = [
      start,
      start.add(const Duration(minutes: 5)),
      start.add(const Duration(hours: 18)),
      start.add(const Duration(hours: 18, minutes: 5)),
    ];
    final parts = splitHistorySegments<DateTime>(
      samples,
      timestampOf: (t) => t,
      bucketMinutes: 5,
    );
    expect(parts, hasLength(2));
    expect(parts[0], hasLength(2));
    expect(parts[1], hasLength(2));
    expect(parts.expand((part) => part).toList(), samples);
  });

  test('7d: gap acima de 90 minutos separa', () {
    final start = DateTime.utc(2026, 11, 1);
    final parts = splitHistorySegments<DateTime>(
      [
        start,
        start.add(const Duration(minutes: 30)),
        start.add(const Duration(hours: 4)),
      ],
      timestampOf: (t) => t,
      bucketMinutes: 30,
    );
    expect(parts.map((p) => p.length).toList(), [2, 1]);
  });

  test('30d: gap de 7h separa mas de 4h não', () {
    final start = DateTime.utc(2026, 10, 1);
    final parts = splitHistorySegments<DateTime>(
      [
        start,
        start.add(const Duration(hours: 4)),
        start.add(const Duration(hours: 11)),
      ],
      timestampOf: (t) => t,
      bucketMinutes: 120,
    );
    expect(parts.map((p) => p.length).toList(), [2, 1]);
  });

  test('série vazia não gera linhas', () {
    final parts = splitHistorySegments<DateTime>(
      [],
      timestampOf: (t) => t,
      bucketMinutes: 5,
    );
    expect(parts, isEmpty);
  });
}
