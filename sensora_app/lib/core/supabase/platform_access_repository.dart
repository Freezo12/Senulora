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

  Future<bool> isPlatformAdmin() async {
    try {
      final data = await _invoke({'action': 'status'});
      return data['is_platform_admin'] == true;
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
