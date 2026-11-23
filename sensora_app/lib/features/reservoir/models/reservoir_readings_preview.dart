/// Metadados de até 10 últimas leituras, sem estimativa de volume.
class ReservoirReadingsPreview {
  const ReservoirReadingsPreview({
    required this.count,
    required this.oldestAt,
    required this.latestAt,
    required this.checkedAt,
  });

  final int count;
  final DateTime? oldestAt;
  final DateTime? latestAt;
  final DateTime checkedAt;

  factory ReservoirReadingsPreview.fromTimestamps(
    List<DateTime> timestamps, {
    required DateTime checkedAt,
  }) {
    final recent = timestamps.map((at) => at.toUtc()).toList()
      ..sort((a, b) => b.compareTo(a));
    final selected = recent.take(10).toList();
    return ReservoirReadingsPreview(
      count: selected.length,
      oldestAt: selected.isEmpty ? null : selected.last,
      latestAt: selected.isEmpty ? null : selected.first,
      checkedAt: checkedAt,
    );
  }

  /// Apenas verifica a quantidade e os horários: os valores ainda podem
  /// ser inválidos e serão validados quando o usuário calcular o nível.
  bool hasTenRecentReadings(DateTime now) {
    final oldest = oldestAt;
    final latest = latestAt;
    if (count != 10 || oldest == null || latest == null) return false;
    final current = now.toUtc();
    return !oldest.isBefore(current.subtract(const Duration(minutes: 30))) &&
        !latest.isAfter(current.add(const Duration(minutes: 5)));
  }
}
