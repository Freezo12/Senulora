/// Conversoes de valores retornados pelo Supabase.
/// Mantem exatamente as regras anteriores dos repositorios.
abstract final class SupabaseValueParser {
  static int? asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  static double? asDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }
}
