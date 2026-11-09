import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/analytics/history_gap_policy.dart';

void main() {
  final first = DateTime.utc(2026, 11, 3, 12);

  test('5min: quebra a linha após 16 minutos sem leituras', () {
    expect(
      hasHistoryGap(first, first.add(const Duration(minutes: 16)), 5),
      isTrue,
    );
    expect(
      hasHistoryGap(first, first.add(const Duration(minutes: 10)), 5),
      isFalse,
    );
  });

  test('30min: separa períodos distantes para 7d', () {
    expect(
      hasHistoryGap(first, first.add(const Duration(hours: 4)), 30),
      isTrue,
    );
  });

  test('não marca lacuna com timestamps repetidos', () {
    expect(hasHistoryGap(first, first, 1), isFalse);
  });
}
