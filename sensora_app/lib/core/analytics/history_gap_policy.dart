/// Define quando duas leituras NÃO podem ser ligadas no gráfico.
///
/// Os pontos vêm de buckets agregados do Supabase: 1, 5, 30 ou 120 min.
/// Se houver mais de 3 buckets sem sequência, há uma lacuna real.
bool hasHistoryGap(DateTime previous, DateTime next, int bucketMinutes) {
  if (bucketMinutes <= 0) {
    throw ArgumentError.value(bucketMinutes, 'bucketMinutes');
  }
  if (!next.isAfter(previous)) {
    return false;
  }
  return next.difference(previous) > Duration(minutes: bucketMinutes * 3);
}

/// Divide uma série já ordenada cronologicamente em trechos sem grandes gaps.
/// Cada trecho pode ser desenhado como uma linha independente no gráfico.
/// Nunca insere valores artificiais nem timestamps extras.
List<List<T>> splitHistorySegments<T>(
  List<T> readings, {
  required DateTime Function(T reading) timestampOf,
  required int bucketMinutes,
}) {
  if (bucketMinutes <= 0) {
    throw ArgumentError.value(bucketMinutes, 'bucketMinutes');
  }
  if (readings.isEmpty) {
    return <List<T>>[];
  }

  final segments = <List<T>>[];
  var current = <T>[readings.first];
  for (var i = 1; i < readings.length; i++) {
    final previous = timestampOf(readings[i - 1]);
    final next = timestampOf(readings[i]);
    if (hasHistoryGap(previous, next, bucketMinutes)) {
      segments.add(current);
      current = <T>[];
    }
    current.add(readings[i]);
  }
  segments.add(current);
  return segments;
}
