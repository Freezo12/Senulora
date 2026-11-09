import 'package:flutter_test/flutter_test.dart';
import 'package:sensora/core/supabase/supabase_value_parser.dart';

void main() {
  group('Conversoes Supabase - inteiros', () {
    test('int permanece int e double e truncado como antes', () {
      expect(SupabaseValueParser.asInt(12), 12);
      expect(SupabaseValueParser.asInt(12.9), 12);
      expect(SupabaseValueParser.asInt(-2.9), -2);
    });

    test('strings validas e valores ausentes mantem comportamento', () {
      expect(SupabaseValueParser.asInt('10'), 10);
      expect(SupabaseValueParser.asInt('2.5'), isNull);
      expect(SupabaseValueParser.asInt(null), isNull);
      expect(SupabaseValueParser.asInt('indefinido'), isNull);
    });
  });

  group('Conversoes Supabase - reais', () {
    test('num e texto numerico sao aceitos', () {
      expect(SupabaseValueParser.asDouble(3), 3.0);
      expect(SupabaseValueParser.asDouble(12.75), 12.75);
      expect(SupabaseValueParser.asDouble('2.5'), 2.5);
    });

    test('ausente e texto nao numerico sao rejeitados', () {
      expect(SupabaseValueParser.asDouble(null), isNull);
      expect(SupabaseValueParser.asDouble('sem dados'), isNull);
    });
  });
}
