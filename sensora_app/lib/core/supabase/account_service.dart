import 'package:supabase_flutter/supabase_flutter.dart';

class AccountService {
  AccountService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<void> deleteCurrentAccount() async {
    if (_client.auth.currentSession == null) {
      throw StateError('Nenhuma sessão autenticada para excluir.');
    }

    final response = await _client.functions.invoke(
      'delete-account',
      body: const <String, dynamic>{},
    );

    if (response.status < 200 || response.status >= 300) {
      throw StateError(
        'delete-account retornou HTTP ${response.status}: ${response.data}',
      );
    }
  }
}
