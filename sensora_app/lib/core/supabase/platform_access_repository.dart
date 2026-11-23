import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AdminDevice {
  const AdminDevice({
    required this.id,
    required this.name,
    required this.prefix,
  });
  final String id;
  final String name;
  final String prefix;

  factory AdminDevice.fromMap(Map<String, dynamic> row) => AdminDevice(
    id: row['id']?.toString() ?? '',
    name: row['name']?.toString() ?? 'Dispositivo',
    prefix: row['mqtt_prefix']?.toString() ?? '',
  );
}

class AdminUser {
  const AdminUser({
    required this.id,
    required this.email,
    required this.mqttUsername,
  });
  final String id;
  final String email;
  final String mqttUsername;

  factory AdminUser.fromMap(Map<String, dynamic> row) => AdminUser(
    id: row['user_id']?.toString() ?? '',
    email: row['email']?.toString() ?? '',
    mqttUsername: row['mqtt_username']?.toString() ?? '',
  );
}

class AdminAccess {
  const AdminAccess({required this.user, required this.role});
  final AdminUser user;
  final String role;

  factory AdminAccess.fromMap(Map<String, dynamic> row) => AdminAccess(
    user: AdminUser.fromMap(row),
    role: row['role']?.toString() ?? 'viewer',
  );
}

class EmqxManualAction {
  const EmqxManualAction({
    required this.action,
    required this.username,
    required this.topics,
  });
  final String action;
  final String username;
  final List<String> topics;
}

class PlatformAccessRepository {
  PlatformAccessRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<Map<String, dynamic>> _invoke(Map<String, dynamic> body) async {
    final result = await _client.functions.invoke(
      'platform-access-admin',
      body: body,
    );
    if (result.status < 200 || result.status >= 300) {
      throw StateError('Admin: HTTP ${result.status}. ${result.data}');
    }
    if (result.data is! Map) {
      throw StateError('Resposta administrativa inválida.');
    }
    return Map<String, dynamic>.from(result.data as Map);
  }

  /// Diferencia autorização negada (false) de falha de rede (throw).
  /// A UI não pode tratar timeout como perda da permissão administrativa.
  Future<bool> verifyPlatformAdmin() async {
    final response = await _client.functions.invoke(
      'platform-access-admin',
      body: const {'action': 'status'},
    );
    if (response.status == 403) return false;
    if (response.status < 200 || response.status >= 300) {
      throw StateError('Status administrativo indisponível (HTTP ${response.status}).');
    }
    if (response.data is! Map) {
      throw StateError('Resposta de autorização administrativa inválida.');
    }
    final permitted = (response.data as Map)['is_platform_admin'];
    if (permitted is! bool) {
      throw StateError('Resposta de autorização administrativa inválida.');
    }
    return permitted;
  }

  // Compatibilidade com consumidores antigos que esperam bool.
  Future<bool> isPlatformAdmin() async {
    try {
      return await verifyPlatformAdmin();
    } catch (error) {
      debugPrint('[ADMIN] status indisponível: $error');
      return false;
    }
  }

  List<T> _parseList<T>(dynamic raw, T Function(Map<String, dynamic>) mapper) {
    if (raw is! List) {
      return <T>[];
    }
    return raw
        .whereType<Map>()
        .map((row) => mapper(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<List<AdminDevice>> devices() async {
    final result = await _invoke({'action': 'devices'});
    return _parseList(result['devices'], AdminDevice.fromMap);
  }

  Future<List<AdminAccess>> accessFor(String deviceId) async {
    final result = await _invoke({'action': 'access', 'device_id': deviceId});
    return _parseList(result['access'], AdminAccess.fromMap);
  }

  Future<List<AdminUser>> findCredentialedUsers(String query) async {
    final result = await _invoke({'action': 'search', 'query': query.trim()});
    return _parseList(result['users'], AdminUser.fromMap);
  }

  /// Altera o papel de um acesso EXISTENTE. Usa uma RPC com autorização
  /// própria no PostgreSQL. Não usa grant/revoke nem modifica o EMQX.
  Future<EmqxManualAction> changeExistingRole({
    required String deviceId,
    required AdminAccess access,
    required String newRole,
  }) async {
    if ((newRole != 'manager' && newRole != 'viewer') ||
        (access.role != 'manager' && access.role != 'viewer')) {
      throw ArgumentError('Papel do dispositivo inválido.');
    }
    if (access.role == newRole) {
      throw ArgumentError('O usuário já possui esse papel.');
    }

    final raw = await _client.rpc(
      'senulora_admin_change_device_role',
      params: {
        'p_device_id': deviceId,
        'p_user_id': access.user.id,
        'p_expected_role': access.role,
        'p_new_role': newRole,
      },
    );
    if (raw is! Map) {
      throw StateError('Resposta inválida da alteração de papel.');
    }
    final result = Map<String, dynamic>.from(raw);
    if (result['ok'] != true || result['role'] != newRole) {
      throw StateError('A alteração de papel não foi confirmada.');
    }
    final rawTopics = result['live_topics'];
    return EmqxManualAction(
      action: 'role_change',
      username: access.user.mqttUsername,
      topics: rawTopics is List
          ? rawTopics.map((topic) => topic.toString()).toList()
          : const [],
    );
  }

  /// Transferência ATÔMICA de cargo global. Não modifica device_access.
  /// A RPC verifica auth.uid(), conta confirmada e administrador único.
  Future<void> transferGlobalAdmin({
    required String targetEmail,
    required String confirmation,
  }) async {
    final raw = await _client.rpc(
      'senulora_transfer_platform_admin',
      params: {
        'p_target_email': targetEmail.trim(),
        'p_confirmation': confirmation.trim(),
      },
    );
    if (raw is! Map || raw['ok'] != true || raw['new_admin_user_id'] == null) {
      throw StateError('O servidor não confirmou a transferência.');
    }
  }

  Future<EmqxManualAction> changeAccess({
    required String action,
    required String deviceId,
    required String userId,
    String role = 'viewer',
  }) async {
    final result = await _invoke({
      'action': action,
      'device_id': deviceId,
      'user_id': userId,
      'role': role,
    });
    final topics = result['live_topics'];
    return EmqxManualAction(
      action: action,
      username: result['mqtt_username']?.toString() ?? '',
      topics: topics is List
          ? topics.map((topic) => topic.toString()).toList()
          : const [],
    );
  }
}
